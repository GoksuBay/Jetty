//
//  JettyCurlTests.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation
import SwiftUI
import Testing
@testable import Jetty

extension JettyUnitTests {

    @Suite
    struct Curl {
        @Test
        func buildsCurlWithHeadersAndBody() {
            // Arrange
            let record = JettyTestSupport.record(
                method: "POST",
                url: "https://example.com/catalog/products/product123",
                requestHeaders: ["Accept": "application/json", "Content-Type": "application/json"],
                requestBody: "{\"ok\":true}",
                statusCode: 200
            )

            // Act
            let curl = JettyCurl.command(for: record)

            // Assert
            #expect(curl.hasPrefix("curl -X POST 'https://example.com/catalog/products/product123'"))
            #expect(curl.contains("-H 'Accept: application/json'"))
            #expect(curl.contains("-H 'Content-Type: application/json'"))
            #expect(curl.contains("--data-raw '{\"ok\":true}'"))
        }

        @Test
        func omitsTheBodyWhenTheRequestHasNone() {
            // Arrange
            let record = JettyTestSupport.record(
                method: "GET",
                url: "https://example.com/file",
                statusCode: 200
            )

            // Act
            let curl = JettyCurl.command(for: record)

            // Assert
            #expect(curl == "curl -X GET 'https://example.com/file'")
            #expect(curl.contains("--data-raw") == false)
        }

        @Test
        func quotesApostrophes() {
            // Arrange
            let value = "it's"

            // Act
            let quoted = JettyCurl.shellQuoted(value)

            // Assert
            #expect(quoted == "'it'\\''s'")
        }

        @Test
        func prettyPrintsJSONBody() {
            // Arrange
            let body = "{\"b\":1,\"a\":2}"

            // Act
            let pretty = JettyText.displayBody(body)

            // Assert
            #expect(pretty == "{\n  \"a\" : 2,\n  \"b\" : 1\n}")
        }

        @Test
        func plainTextAndEmptyBodiesStayReadable() {
            // Arrange
            let plain = "not json"
            let truncated = "{\"b\":1}\n… truncated"

            // Act
            let plainDisplay = JettyText.displayBody(plain)
            let emptyDisplay = JettyText.displayBody(nil)
            let blankDisplay = JettyText.displayBody("")
            let truncatedDisplay = JettyText.formattedBody(truncated)

            // Assert
            #expect(plainDisplay == "not json")
            #expect(emptyDisplay == "—")
            #expect(blankDisplay == "—")
            #expect(truncatedDisplay.hasSuffix("\n… truncated"))
            #expect(truncatedDisplay.contains("\"b\" : 1"))
        }

        @Test
        func breaksAfterCommasWhenJSONIsIncomplete() {
            // Arrange
            let body = "{\"name\":\"a, b\",\"sku\":\"linen\""

            // Act
            let pretty = JettyText.prettyJSON(body)

            // Assert
            #expect(pretty.contains("\"a, b\",\n"))
            #expect(pretty.contains("\"sku\" : \"linen"))
            #expect(pretty.contains("\"a, b\"\n") == false)
        }

        @Test
        func highlightsJSONTokens() {
            // Arrange
            let text = "{\n  \"name\" : \"Ada\",\n  \"n\" : 2,\n  \"ok\" : true,\n  \"x\" : null\n}"

            // Act
            let tokens = JettyJSONHighlight.tokens(in: text)
            func kinds(_ word: String) -> [JettyJSONHighlight.Kind] {
                tokens.compactMap { text[$0.range] == word ? $0.kind : nil }
            }

            // Assert
            #expect(kinds("\"name\"") == [.key])
            #expect(kinds("\"Ada\"") == [.string])
            #expect(kinds("2") == [.number])
            #expect(kinds("true") == [.keyword])
            #expect(kinds("null") == [.keyword])
        }

        @Test
        func findsBodyMatchesWithoutCase() {
            // Arrange
            let text = "{\n  \"Product\" : \"product123\"\n}"

            // Act
            let ranges = JettyJSONHighlight.matchRanges(in: text, query: "product")
            let blank = JettyJSONHighlight.matchRanges(in: text, query: "  ")

            // Assert
            #expect(ranges.map { String(text[$0]) } == ["Product", "product"])
            #expect(blank.isEmpty)
        }

        @Test
        func searchLabelStepsAndClears() {
            // Arrange
            var search = JettyTextSearch()
            let text = "alpha alpha"
            search.updateQuery("alpha")

            // Act
            let first = search.label(in: text)
            search.step(1, in: text)
            let second = search.label(in: text)
            search.step(1, in: text)
            let wrapped = search.label(in: text)
            search.clear()

            // Assert
            #expect(first == "1/2")
            #expect(second == "2/2")
            #expect(wrapped == "1/2")
            #expect(search.isActive == false)
            #expect(search.label(in: text) == "0")
        }

        @Test
        func steppingBackwardWrapsToTheLastMatch() {
            // Arrange
            var search = JettyTextSearch()
            let text = "alpha alpha"
            search.updateQuery("alpha")

            // Act
            search.step(-1, in: text)
            let wrapped = search.label(in: text)

            // Assert
            #expect(wrapped == "2/2")
        }

        @Test
        func aNewQueryStartsAtTheFirstMatch() {
            // Arrange
            var search = JettyTextSearch()
            let text = "alpha alpha"
            search.updateQuery("alpha")
            search.step(1, in: text)

            // Act
            search.updateQuery("alpha")

            // Assert
            #expect(search.index == 0)
            #expect(search.label(in: text) == "1/2")
        }

        @Test
        func headerNameAndValueUseSeparateColors() {
            // Arrange
            let headers = ["Accept": "application/json"]

            // Act
            let text = JettyHeaderHighlight.attributed(headers)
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

            // Assert
            #expect(nameColor == .cyan)
            #expect(valueColor == .pink)
        }
    }
}
