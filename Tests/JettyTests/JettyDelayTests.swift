//
//  JettyDelayTests.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import XCTest
@testable import Jetty

final class JettyDelayTests: XCTestCase {
    private var suiteName = ""
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "JettyDelayTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    func testInactiveDelayChangesNothing() {
        XCTAssertFalse(JettyDelay().isActive)
        XCTAssertEqual(JettyDelay().summary, "Off")
    }

    func testSummaryListsTheActivePieces() {
        var delay = JettyDelay()
        delay.startEnabled = true
        delay.startSeconds = 2
        delay.timeoutEnabled = true
        delay.timeoutSeconds = 10
        delay.slowdown = .fifty

        XCTAssertEqual(delay.summary, "2s late · 10s timeout · 50% slower")
    }

    func testSlowdownRates() {
        XCTAssertNil(JettySlowdown.off.bytesPerSecond)
        XCTAssertEqual(JettySlowdown.twenty.bytesPerSecond, 40_000)
        XCTAssertEqual(JettySlowdown.fifty.bytesPerSecond, 25_000)
        XCTAssertEqual(JettySlowdown.eighty.bytesPerSecond, 10_000)
    }

    func testPacerTurnsBytesIntoAPause() {
        let paced = JettyPacer(bytesPerSecond: 10_000)
        XCTAssertEqual(paced.interval(for: 1_000), 0.1, accuracy: 0.0001)
        XCTAssertEqual(JettyPacer(bytesPerSecond: nil).interval(for: 1_000), 0)
    }

    func testSlicesKeepTheWholeBody() {
        let data = Data(repeating: 1, count: 20_000)
        let pieces = JettyBodySlice.pieces(of: data)
        XCTAssertEqual(pieces.map(\.count), [8_192, 8_192, 3_616])
        XCTAssertEqual(pieces.reduce(Data(), +), data)
    }

    func testSettingPersistsPerEndpoint() {
        let store = JettyDelays(defaults: defaults)
        var delay = JettyDelay()
        delay.startEnabled = true
        delay.startSeconds = 4
        store.set(delay, for: "GET example.com/file")

        let reloaded = JettyDelays(defaults: defaults)
        XCTAssertEqual(reloaded.setting(for: "GET example.com/file")?.startSeconds, 4)
        XCTAssertNil(reloaded.setting(for: "GET example.com/other"))
    }

    func testBlockedCallIgnoresDelay() {
        let url = URL(string: "https://delay-\(UUID().uuidString).test/file")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        let endpoint = JettyEndpoint.key(method: "GET", url: url)
        var delay = JettyDelay()
        delay.timeoutEnabled = true
        JettyDelays.shared.set(delay, for: endpoint)
        JettyGate.shared.setBlocked(true, endpoint: endpoint)
        defer {
            JettyGate.shared.setBlocked(false, endpoint: endpoint)
            JettyDelays.shared.remove(endpoint)
        }

        let plan = JettyTraffic.plan(for: request)

        guard case .blocked = plan.step else {
            return XCTFail("Expected the call to stay blocked")
        }
        XCTAssertNil(plan.timing)
    }

    func testPlanCarriesAnActiveDelay() {
        let url = URL(string: "https://delay-\(UUID().uuidString).test/file")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        let endpoint = JettyEndpoint.key(method: "GET", url: url)
        var delay = JettyDelay()
        delay.slowdown = .eighty
        JettyDelays.shared.set(delay, for: endpoint)
        defer { JettyDelays.shared.remove(endpoint) }

        let plan = JettyTraffic.plan(for: request)

        guard case .send = plan.step else {
            return XCTFail("Expected the call to be sent")
        }
        XCTAssertEqual(plan.timing?.slowdown, .eighty)
    }

    func testTimeoutRemainingCountsFromTheStart() {
        var delay = JettyDelay()
        delay.timeoutEnabled = true
        delay.timeoutSeconds = 5
        let start = Date(timeIntervalSince1970: 1_000)
        let later = Date(timeIntervalSince1970: 1_004)

        XCTAssertEqual(delay.timeoutRemaining(since: start, now: later) ?? -1, 1, accuracy: 0.001)
        XCTAssertNil(JettyDelay().timeoutRemaining(since: start, now: later))
    }

    func testFailureStatusWinsOverTheHTTPCode() {
        let timedOut = makeRecord(statusCode: 200, urlErrorCode: URLError.timedOut.rawValue)
        let cancelled = makeRecord(statusCode: 200, urlErrorCode: URLError.cancelled.rawValue)

        XCTAssertEqual(timedOut.statusText, "Timeout")
        XCTAssertEqual(cancelled.statusText, "Cancelled")
    }

    func testStoredCancelReplacesTheSendingRow() {
        let viewModel = JettyListViewModel()
        let id = UUID()
        let liveRecord = JettyRecord(
            id: id,
            date: Date(),
            method: "GET",
            url: "https://example.com/file",
            requestHeaders: [:],
            requestBody: nil,
            statusCode: nil,
            responseHeaders: [:],
            responseBody: nil,
            errorDescription: nil,
            duration: 0,
            blocked: false
        )
        let cancelled = JettyRecord(
            id: id,
            date: liveRecord.date,
            method: "GET",
            url: liveRecord.url,
            requestHeaders: [:],
            requestBody: nil,
            statusCode: nil,
            responseHeaders: [:],
            responseBody: nil,
            errorDescription: "cancelled",
            duration: 1,
            blocked: false,
            urlErrorCode: URLError.cancelled.rawValue
        )
        let live = JettyLiveCall(id: id, record: liveRecord, received: 0, expected: nil)

        let rows = viewModel.rows(in: [cancelled], live: [live])

        XCTAssertEqual(rows.map(\.statusText), ["Cancelled"])
    }

    private func makeRecord(statusCode: Int?, urlErrorCode: Int?) -> JettyRecord {
        JettyRecord(
            id: UUID(),
            date: Date(),
            method: "GET",
            url: "https://example.com/file",
            requestHeaders: [:],
            requestBody: nil,
            statusCode: statusCode,
            responseHeaders: [:],
            responseBody: nil,
            errorDescription: "failed",
            duration: 1,
            blocked: false,
            urlErrorCode: urlErrorCode
        )
    }
}
