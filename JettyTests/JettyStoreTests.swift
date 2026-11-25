//
//  JettyStoreTests.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Combine
import XCTest
@testable import Jetty

final class JettyStoreTests: XCTestCase {
    private var suiteName = ""
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "JettyStoreTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    func testAppendPublishesOnTheMainQueue() {
        let store = JettyStore(defaults: defaults, limit: 5)
        let finished = expectation(description: "changed")
        var calledOnMain = false
        let subscription = store.changes.sink { _ in
            calledOnMain = Thread.isMainThread
            finished.fulfill()
        }

        store.append(makeRecord(url: "https://example.com/a"))
        wait(for: [finished], timeout: 1)

        XCTAssertTrue(calledOnMain)
        subscription.cancel()
    }

    func testNewestRecordIsFirst() {
        let store = JettyStore(defaults: defaults, limit: 10)
        store.append(makeRecord(url: "https://example.com/a"))
        store.append(makeRecord(url: "https://example.com/b"))

        let records = store.records()
        XCTAssertEqual(records.map(\.url), ["https://example.com/b", "https://example.com/a"])
    }

    func testDropsRecordsBeyondTheLimit() {
        let store = JettyStore(defaults: defaults, limit: 2)
        store.append(makeRecord(url: "https://example.com/alpha"))
        store.append(makeRecord(url: "https://example.com/beta"))
        store.append(makeRecord(url: "https://example.com/gamma"))

        XCTAssertEqual(store.records().map(\.url), ["https://example.com/gamma", "https://example.com/beta"])
    }

    func testTrimsStoredBodies() {
        let store = JettyStore(defaults: defaults, limit: 5)
        let body = String(repeating: "a", count: JettyLimits.maxBodyCharacters + 25)
        store.append(makeRecord(url: "https://example.com", requestBody: body))

        let stored = store.records()[0].requestBody
        XCTAssertEqual(stored?.count, JettyLimits.maxBodyCharacters + 1)
        XCTAssertTrue(stored?.hasSuffix("…") == true)
    }

    func testClearRemovesRecords() {
        let store = JettyStore(defaults: defaults, limit: 5)
        store.append(makeRecord(url: "https://example.com"))
        store.clear()
        XCTAssertTrue(store.records().isEmpty)
    }

    func testSameEndpointIsListedOnceAndHistoryKeepsEachCall() {
        JettyRoutes.shared.reset()
        let store = JettyStore(defaults: defaults, limit: 5)
        store.append(makeRecord(url: "https://example.com/loadsheet/signed/flight123"))
        store.append(makeRecord(url: "https://example.com/loadsheet/signed/flight456", statusCode: 500))

        let records = store.records()
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records[0].statusCode, 500)
        XCTAssertEqual(records[0].pathText, "example.com/loadsheet/signed/{flightNumber}")
        XCTAssertEqual(store.history(for: records[0].endpointKey).map(\.url), [
            "https://example.com/loadsheet/signed/flight456",
            "https://example.com/loadsheet/signed/flight123"
        ])
    }

    func testHistoryDropsOldestCallsForOneEndpoint() {
        JettyRoutes.shared.reset()
        let store = JettyStore(defaults: defaults, limit: 10, historyLimit: 2)
        store.append(makeRecord(url: "https://example.com/loadsheet/signed/flight1"))
        store.append(makeRecord(url: "https://example.com/loadsheet/signed/flight2"))
        store.append(makeRecord(url: "https://example.com/loadsheet/signed/flight3"))

        let history = store.history(for: store.records()[0].endpointKey)
        XCTAssertEqual(history.map(\.url), [
            "https://example.com/loadsheet/signed/flight3",
            "https://example.com/loadsheet/signed/flight2"
        ])
    }

    func testOneEndpointCannotFillTheLog() {
        JettyRoutes.shared.reset()
        let store = JettyStore(defaults: defaults, limit: 3, historyLimit: 1)
        store.append(makeRecord(url: "https://example.com/alpha"))
        store.append(makeRecord(url: "https://example.com/beta"))
        store.append(makeRecord(url: "https://example.com/loadsheet/signed/flight1"))
        store.append(makeRecord(url: "https://example.com/loadsheet/signed/flight2"))

        XCTAssertEqual(store.calls().map(\.url), [
            "https://example.com/loadsheet/signed/flight2",
            "https://example.com/beta",
            "https://example.com/alpha"
        ])
    }

    func testDeleteRemovesOneCall() {
        JettyRoutes.shared.reset()
        let store = JettyStore(defaults: defaults, limit: 5)
        store.append(makeRecord(url: "https://example.com/loadsheet/signed/flight123"))
        store.append(makeRecord(url: "https://example.com/loadsheet/signed/flight456", statusCode: 500))

        let newest = store.calls()[0]
        store.delete(id: newest.id)

        let records = store.records()
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records[0].url, "https://example.com/loadsheet/signed/flight123")
        XCTAssertEqual(store.history(for: records[0].endpointKey).map(\.url), [
            "https://example.com/loadsheet/signed/flight123"
        ])
    }

    func testClearHistoryRemovesOnlyThatEndpoint() {
        JettyRoutes.shared.reset()
        let store = JettyStore(defaults: defaults, limit: 5)
        store.append(makeRecord(url: "https://example.com/alpha"))
        store.append(makeRecord(url: "https://example.com/loadsheet/signed/flight123"))
        store.append(makeRecord(url: "https://example.com/loadsheet/signed/flight456"))

        let endpoint = store.records()[0].endpointKey
        store.clearHistory(for: endpoint)

        XCTAssertTrue(store.history(for: endpoint).isEmpty)
        XCTAssertEqual(store.calls().map(\.url), ["https://example.com/alpha"])
    }

    func testBlockedFlagRoundTrips() {
        let store = JettyStore(defaults: defaults, limit: 5)
        store.append(makeRecord(url: "https://example.com", blocked: true, errorDescription: "offline"))

        let record = store.records()[0]
        XCTAssertTrue(record.blocked)
        XCTAssertEqual(record.errorDescription, "offline")
        XCTAssertEqual(record.statusText, "Blocked")
    }

    private func makeRecord(
        url: String,
        requestBody: String? = nil,
        statusCode: Int? = nil,
        blocked: Bool = false,
        errorDescription: String? = nil
    ) -> JettyRecord {
        JettyRecord(
            id: UUID(),
            date: Date(),
            method: "GET",
            url: url,
            requestHeaders: ["Accept": "application/json"],
            requestBody: requestBody,
            statusCode: blocked ? nil : (statusCode ?? 200),
            responseHeaders: [:],
            responseBody: nil,
            errorDescription: errorDescription,
            duration: 0.12,
            blocked: blocked
        )
    }
}
