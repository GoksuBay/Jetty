//
//  JettyOverrideTests.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import XCTest
@testable import Jetty

final class JettyOverrideTests: XCTestCase {
    private var suiteName = ""
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "JettyOverrideTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    func testEditedRequestReplacesMethodURLHeadersAndBody() {
        var request = URLRequest(url: URL(string: "https://example.com/a")!)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = Data("old".utf8)

        let override = JettyRequestOverride(
            enabled: true,
            method: "post",
            url: "https://example.com/b",
            headers: [JettyHeaderField(id: UUID(), name: "X-Test", value: "1"), JettyHeaderField(id: UUID(), name: " ", value: "skip")],
            body: "{\"a\":1}"
        )
        let edited = JettyOverrideApplier.request(override, onto: request)

        XCTAssertEqual(edited.httpMethod, "POST")
        XCTAssertEqual(edited.url?.absoluteString, "https://example.com/b")
        XCTAssertEqual(edited.value(forHTTPHeaderField: "X-Test"), "1")
        XCTAssertNil(edited.value(forHTTPHeaderField: "Accept"))
        XCTAssertEqual(edited.httpBody, Data("{\"a\":1}".utf8))
    }

    func testDisabledRequestOverrideLeavesTheCallAlone() {
        var request = URLRequest(url: URL(string: "https://example.com/a")!)
        request.httpMethod = "GET"
        let override = JettyRequestOverride(enabled: false, method: "POST", url: "https://example.com/b", headers: [], body: "x")

        let edited = JettyOverrideApplier.request(override, onto: request)
        XCTAssertEqual(edited.httpMethod, "GET")
        XCTAssertEqual(edited.url?.absoluteString, "https://example.com/a")
    }

    func testInvalidURLKeepsTheOriginalAddress() {
        var request = URLRequest(url: URL(string: "https://example.com/a")!)
        let override = JettyRequestOverride(enabled: true, method: "PUT", url: "not a url", headers: [], body: "")

        let edited = JettyOverrideApplier.request(override, onto: request)
        XCTAssertEqual(edited.httpMethod, "PUT")
        XCTAssertEqual(edited.url?.absoluteString, "https://example.com/a")
        XCTAssertNil(edited.httpBody)
    }

    func testResponseMockUsesStatusHeadersAndBody() {
        let override = JettyResponseOverride(
            enabled: true,
            statusCode: 403,
            headers: [JettyHeaderField(id: UUID(), name: "X-Reason", value: "denied")],
            body: "{\"error\":\"no\"}"
        )
        let mocked = JettyOverrideApplier.response(override, url: URL(string: "https://example.com/a")!)

        XCTAssertEqual(mocked?.0.statusCode, 403)
        XCTAssertEqual(mocked?.0.value(forHTTPHeaderField: "X-Reason"), "denied")
        XCTAssertEqual(mocked?.0.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(mocked?.1, Data("{\"error\":\"no\"}".utf8))
    }

    func testResponseMockAccepts404() {
        let override = JettyResponseOverride(enabled: true, statusCode: 404, headers: [], body: "")
        let mocked = JettyOverrideApplier.response(override, url: URL(string: "https://example.com/missing")!)
        XCTAssertEqual(mocked?.0.statusCode, 404)
        XCTAssertEqual(mocked?.1, Data())
    }

    func testInvalidStatusIsNotDelivered() {
        let override = JettyResponseOverride(enabled: true, statusCode: 99, headers: [], body: "x")
        XCTAssertFalse(override.delivers)
        XCTAssertNil(JettyOverrideApplier.response(override, url: URL(string: "https://example.com/a")!))
    }

    func testModifiersRoundTripAndClear() {
        let modifiers = JettyModifiers(defaults: defaults)
        let endpoint = "GET example.com/loadsheet/signed/{flightNumber}"
        modifiers.setResponse(
            JettyResponseOverride(enabled: true, statusCode: 404, headers: [], body: "missing"),
            for: endpoint
        )
        modifiers.setRequest(
            JettyRequestOverride(enabled: true, method: "POST", url: "https://example.com/a", headers: [], body: "{}"),
            for: endpoint
        )

        XCTAssertEqual(modifiers.responseOverride(for: endpoint)?.statusCode, 404)
        XCTAssertEqual(modifiers.requestOverride(for: endpoint)?.method, "POST")
        modifiers.clear()
        XCTAssertNil(modifiers.responseOverride(for: endpoint))
        XCTAssertNil(modifiers.requestOverride(for: endpoint))
    }

    func testRewrittenCallStaysOnTheOriginalEndpoint() {
        let record = JettyRecord(
            id: UUID(),
            date: Date(),
            method: "POST",
            url: "https://other.example/changed",
            requestHeaders: [:],
            requestBody: nil,
            statusCode: 403,
            responseHeaders: [:],
            responseBody: nil,
            errorDescription: nil,
            duration: 0.01,
            blocked: false,
            sourceEndpointKey: "GET example.com/loadsheet/signed/{flightNumber}",
            requestModified: true,
            responseModified: true
        )

        XCTAssertEqual(record.endpointKey, "GET example.com/loadsheet/signed/{flightNumber}")
        XCTAssertEqual(record.pathText, "example.com/loadsheet/signed/{flightNumber}")
    }

    func testParametersKeepTheConcreteValue() {
        JettyRoutes.shared.reset()
        defer { JettyRoutes.shared.reset() }
        JettyRoutes.shared.register(["loadsheet/signed/{flightNumber}"])

        let url = URL(string: "http://192.168.1.187:8443/api/client/loadsheet/signed/flight123?date=today")!
        let parameters = JettyEndpoint.parameters(in: url)

        XCTAssertEqual(parameters.map(\.name), ["flightNumber", "date"])
        XCTAssertEqual(parameters.map(\.value), ["flight123", "today"])
    }

    func testResponseMatchesOnlyTheEditedParameter() {
        JettyRoutes.shared.reset()
        defer { JettyRoutes.shared.reset() }
        JettyRoutes.shared.register(["loadsheet/signed/{flightNumber}"])
        let override = JettyResponseOverride(
            enabled: true,
            statusCode: 403,
            headers: [],
            body: "no",
            parameters: [JettyParameterRule(id: UUID(), name: "flightNumber", value: "flight123")]
        )

        let match = URL(string: "https://example.com/api/loadsheet/signed/flight123")!
        let other = URL(string: "https://example.com/api/loadsheet/signed/flight456")!
        XCTAssertTrue(override.matches(url: match))
        XCTAssertFalse(override.matches(url: other))
    }

    func testResetResponseRestoresHeadersAndBody() {
        let record = JettyRecord(
            id: UUID(),
            date: Date(),
            method: "GET",
            url: "https://example.com/loadsheet/signed/flight123",
            requestHeaders: [:],
            requestBody: nil,
            statusCode: 200,
            responseHeaders: ["Content-Type": "application/json"],
            responseBody: "{\"ok\":true}",
            errorDescription: nil,
            duration: 0.1,
            blocked: false
        )
        let rule = JettyParameterRule(id: UUID(), name: "flightNumber", value: "flight123")
        let edited = JettyResponseOverride(
            enabled: true,
            statusCode: 403,
            headers: [JettyHeaderField(id: UUID(), name: "X-Test", value: "1")],
            body: "changed",
            parameters: [rule]
        )

        let restored = edited.restoringContent(from: record)

        XCTAssertTrue(restored.enabled)
        XCTAssertEqual(restored.statusCode, 403)
        XCTAssertEqual(restored.parameters, [rule])
        XCTAssertEqual(restored.body, "{\"ok\":true}")
        XCTAssertEqual(restored.headers.map(\.name), ["Content-Type"])
        XCTAssertEqual(restored.headers.map(\.value), ["application/json"])
    }

    func testEmptyParameterMatchesEveryCall() {
        JettyRoutes.shared.reset()
        defer { JettyRoutes.shared.reset() }
        JettyRoutes.shared.register(["loadsheet/signed/{flightNumber}"])
        let override = JettyResponseOverride(
            enabled: true,
            statusCode: 404,
            headers: [],
            body: "",
            parameters: [JettyParameterRule(id: UUID(), name: "flightNumber", value: "")]
        )

        let other = URL(string: "https://example.com/loadsheet/signed/flight456")!
        XCTAssertTrue(override.matches(url: other))
    }

    func testStoredResponseWithoutParametersStillDecodes() throws {
        let json = """
        {"enabled":true,"statusCode":403,"headers":[],"body":"no"}
        """
        let override = try JSONDecoder().decode(JettyResponseOverride.self, from: Data(json.utf8))
        XCTAssertTrue(override.delivers)
        XCTAssertTrue(override.parameters.isEmpty)
        XCTAssertTrue(override.matches(url: URL(string: "https://example.com/a")!))
    }

    func testOlderRecordsDecodeWithoutModifierFlags() throws {
        let id = UUID()
        let json = """
        {
          "id": "\(id.uuidString)",
          "date": "2026-10-21T08:00:00Z",
          "method": "GET",
          "url": "https://example.com/a",
          "requestHeaders": {},
          "statusCode": 200,
          "responseHeaders": {},
          "duration": 0.1,
          "blocked": false
        }
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let record = try decoder.decode(JettyRecord.self, from: Data(json.utf8))
        XCTAssertEqual(record.id, id)
        XCTAssertFalse(record.requestModified)
        XCTAssertFalse(record.responseModified)
        XCTAssertNil(record.sourceEndpointKey)
    }
}
