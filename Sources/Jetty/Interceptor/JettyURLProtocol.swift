//
//  JettyURLProtocol.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

/// Forwards HTTP traffic while Jetty is running.
/// A blocked endpoint fails without being sent. An enabled response modifier
/// returns that response instead. An enabled request modifier is what gets sent.
@objc(JettyURLProtocol)
final class JettyURLProtocol: URLProtocol {
    fileprivate static let handledKey = "com.jetty.handled"

    private let loader = Loader()
    private let stateLock = JettyLock()
    private var session: URLSession?
    private var dataTask: URLSessionDataTask?
    private var didFinish = false
    private var preparedRequest: URLRequest?
    private var httpResponse: HTTPURLResponse?
    private var responsePreview = Data()
    private var responseTruncated = false
    private var sourceEndpoint = ""
    private var requestWasModified = false
    private var responseWasModified = false
    private let startedAt = Date()
    private let recordID = UUID()

    override class func canInit(with request: URLRequest) -> Bool {
        guard JettyRuntime.shared.isRunning else { return false }
        guard let scheme = request.url?.scheme?.lowercased(), scheme == "http" || scheme == "https" else {
            return false
        }
        if URLProtocol.property(forKey: handledKey, in: request) as? Bool == true {
            return false
        }
        return true
    }

    override class func canInit(with task: URLSessionTask) -> Bool {
        guard let request = task.currentRequest ?? task.originalRequest else { return false }
        return canInit(with: request)
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        let prepared = JettyRequestBuilder.prepared(request)
        let plan = JettyTraffic.plan(for: prepared)
        sourceEndpoint = plan.endpoint
        preparedRequest = plan.request
        requestWasModified = plan.requestModified
        responseWasModified = plan.responseModified

        switch plan.step {
        case .blocked:
            finish(response: nil, error: URLError(.notConnectedToInternet), blocked: true)
        case let .mock(response, data):
            deliver(response, body: data)
            finish(response: response, error: nil, blocked: false)
        case let .send(outbound):
            send(outbound, timeout: prepared.timeoutInterval, allowsCellularAccess: prepared.allowsCellularAccess)
        }
    }

    override func stopLoading() {
        dataTask?.cancel()
    }

    fileprivate func forward(response: URLResponse) {
        httpResponse = response as? HTTPURLResponse
        if response.expectedContentLength > 0 {
            JettyLive.shared.setExpected(id: recordID, bytes: response.expectedContentLength)
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    }

    fileprivate func forward(data: Data) {
        JettyLive.shared.addReceived(id: recordID, byteCount: data.count)
        client?.urlProtocol(self, didLoad: data)
        let remaining = JettyLimits.maxCapturedBytes - responsePreview.count
        if remaining > 0 {
            responsePreview.append(data.prefix(remaining))
        }
        if data.count > remaining {
            responseTruncated = true
        }
    }

    fileprivate func complete(error: Error?) {
        finish(response: httpResponse, error: error, blocked: false)
        session?.finishTasksAndInvalidate()
        session = nil
        dataTask = nil
    }

    private func deliver(_ response: HTTPURLResponse, body: Data) {
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        if !body.isEmpty {
            client?.urlProtocol(self, didLoad: body)
        }
        responsePreview = body.prefix(JettyLimits.maxCapturedBytes)
        responseTruncated = body.count > JettyLimits.maxCapturedBytes
    }

    private func send(_ outbound: URLRequest, timeout: TimeInterval, allowsCellularAccess: Bool) {
        guard let mutable = (outbound as NSURLRequest).mutableCopy() as? NSMutableURLRequest else {
            finish(response: nil, error: URLError(.badURL), blocked: false)
            return
        }
        URLProtocol.setProperty(true, forKey: Self.handledKey, in: mutable)
        loader.owner = self
        let configuration = URLSessionConfiguration.ephemeral
        let limit = timeout > 0 ? timeout : 60
        configuration.timeoutIntervalForRequest = limit
        configuration.timeoutIntervalForResource = limit
        configuration.allowsCellularAccess = allowsCellularAccess
        let session = URLSession(configuration: configuration, delegate: loader, delegateQueue: nil)
        self.session = session
        let task = session.dataTask(with: mutable as URLRequest)
        dataTask = task
        JettyLive.shared.begin(
            JettyLiveCall(id: recordID, record: makeRecord(response: nil, error: nil, blocked: false), received: 0, expected: nil)
        )
        task.resume()
    }

    private func finish(response: HTTPURLResponse?, error: Error?, blocked: Bool) {
        let firstFinish = stateLock.withLock { () -> Bool in
            if didFinish { return false }
            didFinish = true
            return true
        }
        guard firstFinish else { return }

        JettyLive.shared.end(id: recordID)
        JettyStore.shared.append(makeRecord(response: response, error: error, blocked: blocked))
        if let error {
            client?.urlProtocol(self, didFailWithError: error)
        } else {
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    private func makeRecord(response: HTTPURLResponse?, error: Error?, blocked: Bool) -> JettyRecord {
        let source = preparedRequest ?? request
        return JettyRecord(
            id: recordID,
            date: startedAt,
            method: (source.httpMethod ?? "GET").uppercased(),
            url: source.url?.absoluteString ?? "",
            requestHeaders: source.allHTTPHeaderFields ?? [:],
            requestBody: JettyBodyPreview.string(from: source.httpBody),
            statusCode: response?.statusCode,
            responseHeaders: response.map(Self.headers(from:)) ?? [:],
            responseBody: JettyBodyPreview.string(from: responsePreview, truncated: responseTruncated),
            errorDescription: error?.localizedDescription,
            duration: Date().timeIntervalSince(startedAt),
            blocked: blocked,
            sourceEndpointKey: sourceEndpoint,
            requestModified: requestWasModified,
            responseModified: responseWasModified
        )
    }

    private static func headers(from response: HTTPURLResponse) -> [String: String] {
        response.allHeaderFields.reduce(into: [String: String]()) { result, item in
            guard let key = item.key as? String else { return }
            result[key] = String(describing: item.value)
        }
    }
}

private final class Loader: NSObject, URLSessionDataDelegate {
    weak var owner: JettyURLProtocol?

    func urlSession(
        _: URLSession,
        dataTask _: URLSessionDataTask,
        didReceive response: URLResponse,
        completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
    ) {
        owner?.forward(response: response)
        completionHandler(.allow)
    }

    func urlSession(_: URLSession, dataTask _: URLSessionDataTask, didReceive data: Data) {
        owner?.forward(data: data)
    }

    func urlSession(_: URLSession, task _: URLSessionTask, didCompleteWithError error: Error?) {
        owner?.complete(error: error)
    }

    func urlSession(
        _: URLSession,
        task _: URLSessionTask,
        willPerformHTTPRedirection _: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        guard let mutable = (request as NSURLRequest).mutableCopy() as? NSMutableURLRequest else {
            completionHandler(request)
            return
        }
        URLProtocol.setProperty(true, forKey: JettyURLProtocol.handledKey, in: mutable)
        completionHandler(mutable as URLRequest)
    }
}
