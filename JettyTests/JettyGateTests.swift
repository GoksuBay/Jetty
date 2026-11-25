//
//  JettyGateTests.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import XCTest
@testable import Jetty

final class JettyGateTests: XCTestCase {
    private var suiteName = ""
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "JettyGateTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    func testEndpointsAreAllowedUntilBlocked() {
        let gate = JettyGate(defaults: defaults)
        XCTAssertFalse(gate.isBlocked("GET example.com/flights"))
    }

    func testBlockedEndpointPersists() {
        let gate = JettyGate(defaults: defaults)
        gate.setBlocked(true, endpoint: "GET example.com/flights")

        let reloaded = JettyGate(defaults: defaults)
        XCTAssertTrue(reloaded.isBlocked("GET example.com/flights"))
        XCTAssertFalse(reloaded.isBlocked("POST example.com/flights"))
    }

    func testUnblockingRemovesOnlyThatEndpoint() {
        let gate = JettyGate(defaults: defaults)
        gate.setBlocked(true, endpoint: "GET example.com/a")
        gate.setBlocked(true, endpoint: "GET example.com/b")
        gate.setBlocked(false, endpoint: "GET example.com/a")

        XCTAssertFalse(gate.isBlocked("GET example.com/a"))
        XCTAssertTrue(gate.isBlocked("GET example.com/b"))
    }

    func testClearRemovesBlocks() {
        let gate = JettyGate(defaults: defaults)
        gate.setBlocked(true, endpoint: "GET example.com/a")
        gate.clear()
        XCTAssertFalse(gate.isBlocked("GET example.com/a"))
    }

    func testEndpointKeyDropsQueryValues() {
        let url = URL(string: "https://example.com:443/flights?id=1")
        XCTAssertEqual(JettyEndpoint.key(method: "get", url: url), "GET example.com:443/flights?id")
    }

    func testRouteNamesPathParameter() {
        JettyRoutes.shared.reset()
        defer { JettyRoutes.shared.reset() }
        JettyRoutes.shared.register(["loadsheet/signed/{flightNumber}"])

        let first = URL(string: "http://192.168.1.187:8443/api/client/loadsheet/signed/flight123")
        let second = URL(string: "http://192.168.1.187:8443/api/client/loadsheet/signed/9f3a")
        XCTAssertEqual(
            JettyEndpoint.displayPath(for: first),
            "192.168.1.187:8443/api/client/loadsheet/signed/{flightNumber}"
        )
        XCTAssertEqual(JettyEndpoint.key(method: "POST", url: first), JettyEndpoint.key(method: "POST", url: second))
    }

    func testQueryNamesStayUniqueAcrossValues() {
        let first = URL(string: "https://example.com/documents/coc-records?flightId=1&date=a")
        let second = URL(string: "https://example.com/documents/coc-records?date=b&flightId=2")
        XCTAssertEqual(JettyEndpoint.key(method: "GET", url: first), JettyEndpoint.key(method: "GET", url: second))
        XCTAssertEqual(
            JettyEndpoint.key(method: "GET", url: first),
            "GET example.com/documents/coc-records?date&flightId"
        )
    }
}
