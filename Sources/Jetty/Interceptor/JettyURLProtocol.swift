//
//  JettyURLProtocol.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Combine
import Foundation

/// Forwards HTTP traffic while Jetty is running.
/// A blocked endpoint fails without being sent. An enabled response modifier
/// returns that response instead. An enabled request modifier is what gets sent.
/// Delay, timeout, and slowdown are read again while the call is still running.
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
    private let scheduler = DispatchQueue(label: "jetty.traffic")
    private var delayWatch: AnyCancellable?
    private var startAction: (() -> Void)?
    private var startWork: DispatchWorkItem?
    private var timeoutWork: DispatchWorkItem?
    private var pumpWork: DispatchWorkItem?
    private var chunks: [Data] = []
    private var held: Data?
    private var isWaiting = false
    private var serverDone = false
    private var serverError: Error?
    private var didTimeOut = false
    private var stopRequested = false
    private var didAnnounce = false
    private var didStartNetwork = false
    private var appliedSlowdown: JettySlowdown = .off
    private var allowsCellular = true
    private var requestTimeout: TimeInterval = 60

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

    // MARK: - Lifecycle
    override func startLoading() {
        let prepared = JettyRequestBuilder.prepared(request)
        let plan = JettyTraffic.plan(for: prepared)
        sourceEndpoint = plan.endpoint
        preparedRequest = plan.request
        requestWasModified = plan.requestModified
        responseWasModified = plan.responseModified

        switch plan.step {
        case .blocked:
            finish(response: nil, error: URLError(.notConnectedToInternet), blocked: true, notifyClient: true)
        case let .mock(response, data):
            startAction = { [weak self] in
                self?.deliver(response, body: data)
            }
            track()
        case let .send(outbound):
            allowsCellular = prepared.allowsCellularAccess
            requestTimeout = prepared.timeoutInterval
            startAction = { [weak self] in
                self?.send(outbound)
            }
            track()
        }
    }

    override func stopLoading() {
        stateLock.withLock { stopRequested = true }
        scheduler.async { [self] in
            self.fail(URLError(.cancelled), notifyClient: false)
        }
    }

    deinit {
        let shouldRecord = stateLock.withLock { () -> Bool in
            if didFinish { return false }
            didFinish = true
            return true
        }
        guard shouldRecord else { return }
        delayWatch?.cancel()
        startWork?.cancel()
        timeoutWork?.cancel()
        pumpWork?.cancel()
        dataTask?.cancel()
        session?.invalidateAndCancel()
        session = nil
        dataTask = nil
        JettyLive.shared.end(id: recordID, publish: true)
        JettyStore.shared.append(makeRecord(response: httpResponse, error: URLError(.cancelled), blocked: false))
    }

    // MARK: - Forwarding

    fileprivate func forward(response: URLResponse) {
        scheduler.async { [weak self] in
            guard let self, !self.hasFinished() else { return }
            self.httpResponse = response as? HTTPURLResponse
            if response.expectedContentLength > 0 {
                JettyLive.shared.setExpected(id: self.recordID, bytes: response.expectedContentLength)
            }
            self.client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        }
    }

    fileprivate func forward(data: Data) {
        scheduler.async { [weak self] in
            guard let self, !self.hasFinished() else { return }
            self.capture(data)
            guard self.slowsNow() else {
                self.deliverChunk(data)
                return
            }
            self.chunks.append(contentsOf: JettyBodySlice.pieces(of: data))
            self.pump()
        }
    }

    fileprivate func complete(error: Error?) {
        scheduler.async { [weak self] in
            guard let self, !self.hasFinished() else { return }
            if self.isStopped() {
                self.fail(URLError(.cancelled), notifyClient: false)
                return
            }
            if self.isTimedOut() || Self.urlErrorCode(error) == URLError.Code.timedOut.rawValue {
                self.fail(URLError(.timedOut), notifyClient: true)
                return
            }
            if Self.urlErrorCode(error) == URLError.Code.cancelled.rawValue {
                self.fail(URLError(.cancelled), notifyClient: true)
                return
            }
            guard self.slowsNow() else {
                self.finish(response: self.httpResponse, error: error, blocked: false, notifyClient: true)
                return
            }
            self.serverDone = true
            self.serverError = error
            self.pump()
        }
    }

    // MARK: - Timing

    private func track() {
        delayWatch = JettyDelays.shared.changes.sink { [weak self] _ in
            self?.scheduler.async { self?.applyLiveTiming() }
        }
        scheduler.async { [weak self] in
            self?.applyLiveTiming()
        }
    }

    private func applyLiveTiming() {
        guard !hasFinished() else { return }
        if !didAnnounce, liveTiming() != nil {
            beginLive()
            didAnnounce = true
        }
        let slowdown = liveTiming()?.slowdown ?? .off
        let slowdownChanged = slowdown != appliedSlowdown
        appliedSlowdown = slowdown
        rearmTimeout()
        guard !hasFinished() else { return }
        scheduleStart()
        guard slowdownChanged, isWaiting || held != nil || !chunks.isEmpty else { return }
        pumpWork?.cancel()
        isWaiting = false
        pump()
    }

    private func scheduleStart() {
        startWork?.cancel()
        guard !didStartNetwork, !hasFinished(), let startAction else { return }
        let wait = liveTiming()?.startRemaining(since: startedAt) ?? 0
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.hasFinished(), !self.isStopped() else { return }
            self.didStartNetwork = true
            startAction()
        }
        startWork = work
        scheduler.asyncAfter(deadline: .now() + wait, execute: work)
    }

    private func rearmTimeout() {
        timeoutWork?.cancel()
        timeoutWork = nil
        guard !hasFinished(), let remaining = liveTiming()?.timeoutRemaining(since: startedAt) else { return }
        if remaining <= 0 {
            fail(URLError(.timedOut), notifyClient: !isStopped())
            return
        }
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.isStopped() else { return }
            self.fail(URLError(.timedOut), notifyClient: true)
        }
        timeoutWork = work
        scheduler.asyncAfter(deadline: .now() + remaining, execute: work)
    }

    // MARK: - Delivery

    private func pump() {
        if hasFinished() { return }
        if !slowsNow() {
            pumpWork?.cancel()
            isWaiting = false
            if let held {
                deliverChunk(held)
                self.held = nil
            }
            while let chunk = chunks.first {
                chunks.removeFirst()
                deliverChunk(chunk)
            }
            if serverDone {
                finish(response: httpResponse, error: serverError, blocked: false, notifyClient: true)
            }
            return
        }
        if isWaiting { return }
        if held == nil {
            guard let chunk = chunks.first else {
                guard serverDone else { return }
                finish(response: httpResponse, error: serverError, blocked: false, notifyClient: true)
                return
            }
            chunks.removeFirst()
            held = chunk
        }
        guard let chunk = held else { return }
        let wait = JettyPacer(bytesPerSecond: liveTiming()?.slowdown.bytesPerSecond).interval(for: chunk.count)
        isWaiting = true
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.hasFinished() else { return }
            self.isWaiting = false
            self.deliverChunk(chunk)
            self.held = nil
            self.pump()
        }
        pumpWork = work
        scheduler.asyncAfter(deadline: .now() + wait, execute: work)
    }

    private func deliver(_ response: HTTPURLResponse, body: Data) {
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        capture(body)
        httpResponse = response
        if body.count > 0 {
            JettyLive.shared.setExpected(id: recordID, bytes: Int64(body.count))
        }
        guard slowsNow(), !body.isEmpty else {
            if !body.isEmpty {
                deliverChunk(body)
            }
            finish(response: response, error: nil, blocked: false, notifyClient: true)
            return
        }
        chunks = JettyBodySlice.pieces(of: body)
        serverDone = true
        serverError = nil
        pump()
    }

    private func deliverChunk(_ data: Data) {
        client?.urlProtocol(self, didLoad: data)
        JettyLive.shared.addReceived(id: recordID, byteCount: data.count)
    }

    private func send(_ outbound: URLRequest) {
        guard !hasFinished(), !isStopped() else { return }
        guard let mutable = (outbound as NSURLRequest).mutableCopy() as? NSMutableURLRequest else {
            finish(response: nil, error: URLError(.badURL), blocked: false, notifyClient: true)
            return
        }
        URLProtocol.setProperty(true, forKey: Self.handledKey, in: mutable)
        loader.owner = self
        let configuration = URLSessionConfiguration.ephemeral
        var limit = requestTimeout > 0 ? requestTimeout : 60
        if let remaining = liveTiming()?.timeoutRemaining(since: startedAt) {
            limit = max(0.2, remaining)
        }
        configuration.timeoutIntervalForRequest = limit
        configuration.timeoutIntervalForResource = limit
        configuration.allowsCellularAccess = allowsCellular
        let session = URLSession(configuration: configuration, delegate: loader, delegateQueue: nil)
        self.session = session
        let task = session.dataTask(with: mutable as URLRequest)
        dataTask = task
        if !didAnnounce {
            beginLive()
            didAnnounce = true
        }
        task.resume()
    }

    private func beginLive() {
        guard !hasFinished(), !isStopped() else { return }
        JettyLive.shared.begin(
            JettyLiveCall(id: recordID, record: makeRecord(response: nil, error: nil, blocked: false), received: 0, expected: nil)
        )
    }

    private func capture(_ data: Data) {
        let remaining = JettyLimits.maxCapturedBytes - responsePreview.count
        if remaining > 0 {
            responsePreview.append(data.prefix(remaining))
        }
        if data.count > remaining {
            responseTruncated = true
        }
    }

    private func liveTiming() -> JettyDelay? {
        JettyDelays.shared.setting(for: sourceEndpoint).flatMap { $0.isActive ? $0 : nil }
    }

    private func slowsNow() -> Bool {
        guard let slowdown = liveTiming()?.slowdown else { return false }
        return slowdown != .off
    }

    // MARK: - Recording

    private func fail(_ error: URLError, notifyClient: Bool) {
        guard !hasFinished() else { return }
        if error.code == .timedOut {
            stateLock.withLock { didTimeOut = true }
        }
        startWork?.cancel()
        timeoutWork?.cancel()
        pumpWork?.cancel()
        isWaiting = false
        chunks.removeAll()
        held = nil
        dataTask?.cancel()
        finish(response: httpResponse, error: error, blocked: false, notifyClient: notifyClient)
    }

    private func hasFinished() -> Bool {
        stateLock.withLock { didFinish }
    }

    private func isTimedOut() -> Bool {
        stateLock.withLock { didTimeOut }
    }

    private func isStopped() -> Bool {
        stateLock.withLock { stopRequested }
    }

    private func finish(response: HTTPURLResponse?, error: Error?, blocked: Bool, notifyClient: Bool) {
        let firstFinish = stateLock.withLock { () -> Bool in
            if didFinish { return false }
            didFinish = true
            return true
        }
        guard firstFinish else { return }

        delayWatch?.cancel()
        delayWatch = nil
        timeoutWork?.cancel()
        startWork?.cancel()
        pumpWork?.cancel()
        JettyLive.shared.end(id: recordID, publish: Self.urlErrorCode(error) == URLError.Code.cancelled.rawValue)
        JettyStore.shared.append(makeRecord(response: response, error: error, blocked: blocked))
        if notifyClient {
            if let error {
                client?.urlProtocol(self, didFailWithError: error)
            } else {
                client?.urlProtocolDidFinishLoading(self)
            }
        }
        session?.finishTasksAndInvalidate()
        session = nil
        dataTask = nil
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
            responseModified: responseWasModified,
            urlErrorCode: Self.urlErrorCode(error)
        )
    }

    private static func urlErrorCode(_ error: Error?) -> Int? {
        guard let error else { return nil }
        if let urlError = error as? URLError {
            return urlError.code.rawValue
        }
        let bridged = error as NSError
        guard bridged.domain == NSURLErrorDomain else { return nil }
        return bridged.code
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
