//
//  JettyLiveTests.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import XCTest
@testable import Jetty

final class JettyLiveTests: XCTestCase {
    func testPercentNeedsAKnownSize() {
        let unknown = JettyLiveCall(id: UUID(), record: makeRecord(url: "https://example.com/a"), received: 20, expected: nil)
        XCTAssertNil(unknown.percent)
        XCTAssertEqual(unknown.statusText, "Sending")

        let empty = JettyLiveCall(id: UUID(), record: unknown.record, received: 0, expected: 0)
        XCTAssertNil(empty.percent)
    }

    func testPercentUsesReceivedBytes() {
        let id = UUID()
        let record = makeRecord(url: "https://example.com/file")
        var call = JettyLiveCall(id: id, record: record, received: 0, expected: 100)
        XCTAssertEqual(call.percent, 0)
        XCTAssertEqual(call.statusText, "Sending 0%")

        call.received = 42
        XCTAssertEqual(call.percent, 42)
        XCTAssertEqual(call.statusText, "Sending 42%")

        call.received = 250
        XCTAssertEqual(call.percent, 100)
    }

    func testRegistryDropsTheCallWhenItEnds() {
        let live = JettyLive()
        let record = makeRecord(url: "https://example.com/file")
        live.begin(JettyLiveCall(id: record.id, record: record, received: 0, expected: nil))
        live.setExpected(id: record.id, bytes: 200)
        live.addReceived(id: record.id, byteCount: 50)

        XCTAssertEqual(live.current().first?.percent, 25)
        live.end(id: record.id)
        XCTAssertTrue(live.current().isEmpty)
        live.addReceived(id: record.id, byteCount: 10)
        XCTAssertTrue(live.current().isEmpty)
    }

    func testFilteredListPrefersTheLiveCall() {
        let viewModel = JettyListViewModel()
        let finished = makeRecord(url: "https://example.com/alpha", statusCode: 200)
        let liveRecord = makeRecord(url: "https://example.com/alpha")
        let live = JettyLiveCall(id: liveRecord.id, record: liveRecord, received: 40, expected: 100)

        let rows = viewModel.rows(in: [finished], live: [live])

        XCTAssertEqual(rows.map(\.id), [liveRecord.id])
        XCTAssertEqual(rows.first?.statusText, "Sending 40%")
    }

    func testAllListKeepsFinishedCallsUnderTheLiveOne() {
        let viewModel = JettyListViewModel()
        viewModel.mode = .all
        let finished = makeRecord(url: "https://example.com/alpha", statusCode: 200)
        let liveRecord = makeRecord(url: "https://example.com/beta")
        let live = JettyLiveCall(id: liveRecord.id, record: liveRecord, received: 1, expected: nil)

        let rows = viewModel.rows(in: [finished], live: [live])

        XCTAssertEqual(rows.map(\.id), [liveRecord.id, finished.id])
        XCTAssertEqual(rows.map(\.statusText), ["Sending", "200"])
    }

    func testSearchMatchesTheSendingLabel() {
        let viewModel = JettyListViewModel()
        viewModel.query = "sending"
        let finished = makeRecord(url: "https://example.com/alpha", statusCode: 200)
        let liveRecord = makeRecord(url: "https://example.com/beta")
        let live = JettyLiveCall(id: liveRecord.id, record: liveRecord, received: 0, expected: nil)

        let rows = viewModel.rows(in: [finished], live: [live])

        XCTAssertEqual(rows.map(\.id), [liveRecord.id])
    }

    private func makeRecord(url: String, statusCode: Int? = nil) -> JettyRecord {
        JettyRecord(
            id: UUID(),
            date: Date(),
            method: "GET",
            url: url,
            requestHeaders: [:],
            requestBody: nil,
            statusCode: statusCode,
            responseHeaders: [:],
            responseBody: nil,
            errorDescription: nil,
            duration: 0.2,
            blocked: false
        )
    }
}
