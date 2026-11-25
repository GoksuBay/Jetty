//
//  JettyCurlTests.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI
import XCTest
@testable import Jetty

final class JettyCurlTests: XCTestCase {
    func testBuildsCurlWithHeadersAndBody() {
        let record = makeRecord(
            method: "POST",
            url: "https://example.com/loadsheet/signed/flight123",
            headers: ["Accept": "application/json", "Content-Type": "application/json"],
            body: "{\"ok\":true}"
        )

        let curl = JettyCurl.command(for: record)
        XCTAssertTrue(curl.hasPrefix("curl -X POST 'https://example.com/loadsheet/signed/flight123'"))
        XCTAssertTrue(curl.contains("-H 'Accept: application/json'"))
        XCTAssertTrue(curl.contains("-H 'Content-Type: application/json'"))
        XCTAssertTrue(curl.contains("--data-raw '{\"ok\":true}'"))
    }

    func testQuotesApostrophes() {
        let quoted = JettyCurl.shellQuoted("it's")
        XCTAssertEqual(quoted, "'it'\\''s'")
    }

    func testPrettyPrintsJSONBody() {
        XCTAssertEqual(JettyText.displayBody("{\"b\":1,\"a\":2}"), "{\n  \"a\" : 2,\n  \"b\" : 1\n}")
    }

    func testHighlightsJSONTokens() {
        let text = "{\n  \"name\" : \"Ada\",\n  \"n\" : 2,\n  \"ok\" : true,\n  \"x\" : null\n}"
        let tokens = JettyJSONHighlight.tokens(in: text)
        func kinds(_ word: String) -> [JettyJSONHighlight.Kind] {
            tokens.compactMap { text[$0.range] == word ? $0.kind : nil }
        }
        XCTAssertEqual(kinds("\"name\""), [.key])
        XCTAssertEqual(kinds("\"Ada\""), [.string])
        XCTAssertEqual(kinds("2"), [.number])
        XCTAssertEqual(kinds("true"), [.keyword])
        XCTAssertEqual(kinds("null"), [.keyword])
    }

    func testFindsBodyMatchesWithoutCase() {
        let text = "{\n  \"Flight\" : \"flight123\"\n}"
        let ranges = JettyJSONHighlight.matchRanges(in: text, query: "flight")
        XCTAssertEqual(ranges.map { String(text[$0]) }, ["Flight", "flight"])
        XCTAssertTrue(JettyJSONHighlight.matchRanges(in: text, query: "  ").isEmpty)
    }

    func testHeaderNameAndValueUseSeparateColors() {
        let text = JettyHeaderHighlight.attributed(["Accept": "application/json"])
        var nameColor: Color?
        var valueColor: Color?
        for run in text.runs {
            let slice = String(text[run.range].characters)
            if slice == "Accept" {
                nameColor = run.foregroundColor
            }
            if slice == "application/json" {
                valueColor = run.foregroundColor
            }
        }
        XCTAssertEqual(nameColor, .cyan)
        XCTAssertEqual(valueColor, .pink)
    }

    private func makeRecord(method: String, url: String, headers: [String: String], body: String) -> JettyRecord {
        JettyRecord(
            id: UUID(),
            date: Date(),
            method: method,
            url: url,
            requestHeaders: headers,
            requestBody: body,
            statusCode: 200,
            responseHeaders: [:],
            responseBody: nil,
            errorDescription: nil,
            duration: 0.2,
            blocked: false
        )
    }
}
