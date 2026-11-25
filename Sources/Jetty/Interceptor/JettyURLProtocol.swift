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
    private let stateLock = NSLock()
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
        let endpoint = JettyEndpoint.key(method: prepared.httpMethod ?? "GET", url: prepared.url)
        sourceEndpoint = endpoint

        guard !JettyGate.shared.isBlocked(endpoint) else {
            preparedRequest = prepared
            finish(
                response: nil,
                error: URLError(.notConnectedToInternet),
                blocked: true
            )
            return
        }

        var outbound = prepared
        if let override = JettyModifiers.shared.requestOverride(for: endpoint), override.enabled {
            outbound = JettyOverrideApplier.request(override, onto: prepared)
            requestWasModified = true
        }
        preparedRequest = outbound

        if let override = JettyModifiers.shared.responseOverride(for: endpoint),
           override.matches(url: prepared.url),
           let url = prepared.url ?? outbound.url,
           let mocked = JettyOverrideApplier.response(override, url: url) {
            responseWasModified = true
            let (http, data) = mocked
            client?.urlProtocol(self, didReceive: http, cacheStoragePolicy: .notAllowed)
            if !data.isEmpty {
                client?.urlProtocol(self, didLoad: data)
            }
            responsePreview = data.prefix(JettyLimits.maxCapturedBytes)
            responseTruncated = data.count > JettyLimits.maxCapturedBytes
            finish(response: http, error: nil, blocked: false)
            return
        }

        guard let mutable = (outbound as NSURLRequest).mutableCopy() as? NSMutableURLRequest else {
            finish(response: nil, error: URLError(.badURL), blocked: false)
            return
        }
        URLProtocol.setProperty(true, forKey: Self.handledKey, in: mutable)

        loader.owner = self
        let configuration = URLSessionConfiguration.ephemeral
        let timeout = prepared.timeoutInterval > 0 ? prepared.timeoutInterval : 60
        configuration.timeoutIntervalForRequest = timeout
        configuration.timeoutIntervalForResource = timeout
        configuration.allowsCellularAccess = prepared.allowsCellularAccess

        let session = URLSession(configuration: configuration, delegate: loader, delegateQueue: nil)
        self.session = session
        let task = session.dataTask(with: mutable as URLRequest)
        dataTask = task
        task.resume()
    }

    override func stopLoading() {
        dataTask?.cancel()
    }

    fileprivate func forward(response: URLResponse) {
        httpResponse = response as? HTTPURLResponse
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    }

    fileprivate func forward(data: Data) {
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

    private func finish(response: HTTPURLResponse?, error: Error?, blocked: Bool) {
        stateLock.lock()
        if didFinish {
            stateLock.unlock()
            return
        }
        didFinish = true
        stateLock.unlock()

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
            id: UUID(),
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
