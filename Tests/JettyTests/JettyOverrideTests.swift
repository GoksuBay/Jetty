//
//  JettyOverrideTests.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation
import Testing
@testable import Jetty

extension JettyUnitTests {

    @Suite
    struct Override {
        @Test
        func editedRequestReplacesMethodURLHeadersAndBody() {
            // Arrange
            var request = URLRequest(url: URL(string: "https://example.com/a")!)
            request.httpMethod = "GET"
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            request.httpBody = Data("old".utf8)
            let override = JettyRequestOverride(
                enabled: true,
                method: "post",
                url: "https://example.com/b",
                headers: [
                    JettyHeaderField(id: UUID(), name: "X-Test", value: "1"),
                    JettyHeaderField(id: UUID(), name: " ", value: "skip")
                ],
                body: "{\"a\":1}"
            )

            // Act
            let edited = JettyOverrideApplier.request(override, onto: request)

            // Assert
            #expect(edited.httpMethod == "POST")
            #expect(edited.url?.absoluteString == "https://example.com/b")
            #expect(edited.value(forHTTPHeaderField: "X-Test") == "1")
            #expect(edited.value(forHTTPHeaderField: "Accept") == nil)
            #expect(edited.httpBody == Data("{\"a\":1}".utf8))
        }

        @Test
        func disabledRequestOverrideLeavesTheCallAlone() {
            // Arrange
            var request = URLRequest(url: URL(string: "https://example.com/a")!)
            request.httpMethod = "GET"
            let override = JettyRequestOverride(
                enabled: false,
                method: "POST",
                url: "https://example.com/b",
                headers: [],
                body: "x"
            )

            // Act
            let edited = JettyOverrideApplier.request(override, onto: request)

            // Assert
            #expect(edited.httpMethod == "GET")
            #expect(edited.url?.absoluteString == "https://example.com/a")
        }

        @Test
        func invalidURLKeepsTheOriginalAddress() {
            // Arrange
            var request = URLRequest(url: URL(string: "https://example.com/a")!)
            let override = JettyRequestOverride(enabled: true, method: "PUT", url: "not a url", headers: [], body: "")

            // Act
            let edited = JettyOverrideApplier.request(override, onto: request)

            // Assert
            #expect(edited.httpMethod == "PUT")
            #expect(edited.url?.absoluteString == "https://example.com/a")
            #expect(edited.httpBody == nil)
        }

        @Test
        func responseMockUsesStatusHeadersAndBody() {
            // Arrange
            let override = JettyResponseOverride(
                enabled: true,
                statusCode: 403,
                headers: [JettyHeaderField(id: UUID(), name: "X-Reason", value: "denied")],
                body: "{\"error\":\"no\"}"
            )
            let url = URL(string: "https://example.com/a")!

            // Act
            let mocked = JettyOverrideApplier.response(override, url: url)

            // Assert
            #expect(mocked?.0.statusCode == 403)
            #expect(mocked?.0.value(forHTTPHeaderField: "X-Reason") == "denied")
            #expect(mocked?.0.value(forHTTPHeaderField: "Content-Type") == "application/json")
            #expect(mocked?.1 == Data("{\"error\":\"no\"}".utf8))
        }

        @Test
        func responseMockAccepts404() {
            // Arrange
            let override = JettyResponseOverride(enabled: true, statusCode: 404, headers: [], body: "")
            let url = URL(string: "https://example.com/missing")!

            // Act
            let mocked = JettyOverrideApplier.response(override, url: url)

            // Assert
            #expect(mocked?.0.statusCode == 404)
            #expect(mocked?.1 == Data())
        }

        @Test
        func invalidStatusIsNotDelivered() {
            // Arrange
            let override = JettyResponseOverride(enabled: true, statusCode: 99, headers: [], body: "x")
            let url = URL(string: "https://example.com/a")!

            // Act
            let delivers = override.delivers
            let mocked = JettyOverrideApplier.response(override, url: url)

            // Assert
            #expect(delivers == false)
            #expect(mocked == nil)
        }

        @Test
        func modifiersRoundTripAndClear() {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let modifiers = JettyModifiers(defaults: isolated.defaults)
            let endpoint = "GET example.com/catalog/products/{productNumber}"
            modifiers.setResponse(
                JettyResponseOverride(enabled: true, statusCode: 404, headers: [], body: "missing"),
                for: endpoint
            )
            modifiers.setRequest(
                JettyRequestOverride(enabled: true, method: "POST", url: "https://example.com/a", headers: [], body: "{}"),
                for: endpoint
            )

            // Act
            let statusCode = modifiers.responseOverride(for: endpoint)?.statusCode
            let method = modifiers.requestOverride(for: endpoint)?.method
            modifiers.clear()

            // Assert
            #expect(statusCode == 404)
            #expect(method == "POST")
            #expect(modifiers.responseOverride(for: endpoint) == nil)
            #expect(modifiers.requestOverride(for: endpoint) == nil)
        }

        @Test
        func rewrittenCallStaysOnTheOriginalEndpoint() {
            // Arrange
            let record = JettyTestSupport.record(
                method: "POST",
                url: "https://other.example/changed",
                statusCode: 403,
                duration: 0.01,
                sourceEndpointKey: "GET example.com/catalog/products/{productNumber}",
                requestModified: true,
                responseModified: true
            )

            // Act
            let endpoint = record.endpointKey
            let path = record.pathText

            // Assert
            #expect(endpoint == "GET example.com/catalog/products/{productNumber}")
            #expect(path == "example.com/catalog/products/{productNumber}")
        }

        @Test
        func parametersKeepTheConcreteValue() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            JettyRoutes.shared.register(["catalog/products/{productNumber}"])
            let url = URL(string: "http://192.168.1.187:8443/api/shop/catalog/products/product123?color=red")!

            // Act
            let parameters = JettyEndpoint.parameters(in: url)

            // Assert
            #expect(parameters.map(\.name) == ["productNumber", "color"])
            #expect(parameters.map(\.value) == ["product123", "red"])
        }

        @Test
        func responseMatchesOnlyTheEditedParameter() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            JettyRoutes.shared.register(["catalog/products/{productNumber}"])
            let override = JettyResponseOverride(
                enabled: true,
                statusCode: 403,
                headers: [],
                body: "no",
                parameters: [JettyParameterRule(id: UUID(), name: "productNumber", value: "product123")]
            )
            let match = URL(string: "https://example.com/api/catalog/products/product123")!
            let other = URL(string: "https://example.com/api/catalog/products/product456")!

            // Act
            let matchesProduct = override.matches(url: match)
            let matchesOther = override.matches(url: other)

            // Assert
            #expect(matchesProduct)
            #expect(matchesOther == false)
        }

        @Test
        func resetResponseRestoresHeadersAndBody() {
            // Arrange
            let record = JettyTestSupport.record(
                url: "https://example.com/catalog/products/product123",
                statusCode: 200,
                responseHeaders: ["Content-Type": "application/json"],
                responseBody: "{\"ok\":true}",
                duration: 0.1
            )
            let rule = JettyParameterRule(id: UUID(), name: "productNumber", value: "product123")
            let edited = JettyResponseOverride(
                enabled: true,
                statusCode: 403,
                headers: [JettyHeaderField(id: UUID(), name: "X-Test", value: "1")],
                body: "changed",
                parameters: [rule]
            )

            // Act
            let restored = edited.restoringContent(from: record)

            // Assert
            #expect(restored.enabled)
            #expect(restored.statusCode == 403)
            #expect(restored.parameters == [rule])
            #expect(restored.body == "{\"ok\":true}")
            #expect(restored.headers.map(\.name) == ["Content-Type"])
            #expect(restored.headers.map(\.value) == ["application/json"])
        }

        @Test
        func emptyParameterMatchesEveryCall() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            JettyRoutes.shared.register(["catalog/products/{productNumber}"])
            let override = JettyResponseOverride(
                enabled: true,
                statusCode: 404,
                headers: [],
                body: "",
                parameters: [JettyParameterRule(id: UUID(), name: "productNumber", value: "")]
            )
            let other = URL(string: "https://example.com/catalog/products/product456")!

            // Act
            let matches = override.matches(url: other)

            // Assert
            #expect(matches)
        }

        @Test
        func bracedOrBlankParameterMatchesEveryCall() {
            // Arrange
            let braced = JettyResponseOverride(
                enabled: true,
                statusCode: 403,
                headers: [],
                body: "no",
                parameters: [JettyParameterRule(id: UUID(), name: "productNumber", value: "{productNumber}")]
            )
            let blank = JettyResponseOverride(
                enabled: true,
                statusCode: 403,
                headers: [],
                body: "no",
                parameters: [JettyParameterRule(id: UUID(), name: "productNumber", value: "   ")]
            )
            let url = URL(string: "https://example.com/other")!

            // Act
            let bracedMatches = braced.matches(url: url)
            let blankMatches = blank.matches(url: url)

            // Assert
            #expect(bracedMatches)
            #expect(blankMatches)
        }

        @Test
        func alignedParametersKeepTheSavedValueAndAddTheNewName() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            JettyRoutes.shared.register(["catalog/products/{productNumber}"])
            let savedID = UUID()
            let saved = [JettyParameterRule(id: savedID, name: "productNumber", value: "product123")]
            let url = "https://example.com/catalog/products/product456?color=red"

            // Act
            let aligned = JettyResponseOverride.aligned(saved: saved, with: url)

            // Assert
            #expect(aligned.map(\.name) == ["productNumber", "color"])
            #expect(aligned[0].id == savedID)
            #expect(aligned[0].value == "product123")
            #expect(aligned[1].value == "")
        }

        @Test
        func storedResponseWithoutParametersStillDecodes() throws {
            // Arrange
            let json = """
            {"enabled":true,"statusCode":403,"headers":[],"body":"no"}
            """

            // Act
            let override = try JSONDecoder().decode(JettyResponseOverride.self, from: Data(json.utf8))

            // Assert
            #expect(override.delivers)
            #expect(override.parameters.isEmpty)
            #expect(override.matches(url: URL(string: "https://example.com/a")!))
        }

        @Test
        func olderRecordsDecodeWithoutModifierFlags() throws {
            // Arrange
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

            // Act
            let record = try decoder.decode(JettyRecord.self, from: Data(json.utf8))

            // Assert
            #expect(record.id == id)
            #expect(record.requestModified == false)
            #expect(record.responseModified == false)
            #expect(record.sourceEndpointKey == nil)
            #expect(record.urlErrorCode == nil)
        }

        @Test
        func blockWinsOverMockAndDelay() {
            // Arrange
            let prepared = trafficRequest()
            let endpoint = JettyEndpoint.key(method: "GET", url: prepared.url)
            var delay = JettyDelay()
            delay.timeoutEnabled = true
            JettyDelays.shared.set(delay, for: endpoint)
            JettyGate.shared.setBlocked(true, endpoint: endpoint)
            JettyModifiers.shared.setResponse(
                JettyResponseOverride(enabled: true, statusCode: 403, headers: [], body: "no"),
                for: endpoint
            )
            defer { cleanTraffic(endpoint) }

            // Act
            let plan = JettyTraffic.plan(for: prepared)

            // Assert
            guard case .blocked = plan.step else {
                Issue.record("Expected the blocked call to skip modifiers")
                return
            }
            #expect(plan.timing == nil)
            #expect(plan.responseModified == false)
        }

        @Test
        func matchingMockIsNotSent() {
            // Arrange
            let prepared = trafficRequest()
            let endpoint = JettyEndpoint.key(method: "GET", url: prepared.url)
            var delay = JettyDelay()
            delay.slowdown = .twenty
            JettyDelays.shared.set(delay, for: endpoint)
            JettyModifiers.shared.setResponse(
                JettyResponseOverride(enabled: true, statusCode: 403, headers: [], body: "no"),
                for: endpoint
            )
            defer { cleanTraffic(endpoint) }

            // Act
            let plan = JettyTraffic.plan(for: prepared)

            // Assert
            guard case let .mock(response, body) = plan.step else {
                Issue.record("Expected the mock to replace the network call")
                return
            }
            #expect(response.statusCode == 403)
            #expect(body == Data("no".utf8))
            #expect(plan.responseModified)
            #expect(plan.timing?.slowdown == .twenty)
        }

        @Test
        func parameterLockBlocksOnlyTheMatchingProduct() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            JettyRoutes.shared.register(["catalog/products/{productNumber}"])
            let sample = catalogPair()
            let matched = sample.matched
            let other = sample.other
            let record = sample.record
            let endpoint = sample.endpoint
            JettyParameterLocks.shared.setLocked(true, record: record)
            JettyGate.shared.setBlocked(true, endpoint: endpoint)
            defer { cleanTraffic(endpoint) }

            // Act
            let matchedPlan = JettyTraffic.plan(for: request(matched))
            let otherPlan = JettyTraffic.plan(for: request(other))

            // Assert
            guard case .blocked = matchedPlan.step else {
                Issue.record("Expected product456 to be blocked")
                return
            }
            guard case .send = otherPlan.step else {
                Issue.record("Expected product123 to be sent")
                return
            }
        }

        @Test
        func unlockingTheParameterBlocksEveryProduct() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            JettyRoutes.shared.register(["catalog/products/{productNumber}"])
            let sample = catalogPair()
            let matched = sample.matched
            let other = sample.other
            let record = sample.record
            let endpoint = sample.endpoint
            JettyParameterLocks.shared.setLocked(true, record: record)
            JettyGate.shared.setBlocked(true, endpoint: endpoint)
            JettyParameterLocks.shared.setLocked(false, record: record)
            defer { cleanTraffic(endpoint) }

            // Act
            let matchedPlan = JettyTraffic.plan(for: request(matched))
            let otherPlan = JettyTraffic.plan(for: request(other))

            // Assert
            guard case .blocked = matchedPlan.step, case .blocked = otherPlan.step else {
                Issue.record("Expected both products to be blocked")
                return
            }
        }

        @Test
        func parameterLockMocksOnlyTheMatchingProduct() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            JettyRoutes.shared.register(["catalog/products/{productNumber}"])
            let sample = catalogPair()
            let matched = sample.matched
            let other = sample.other
            let record = sample.record
            let endpoint = sample.endpoint
            JettyModifiers.shared.setResponse(
                JettyResponseOverride(enabled: true, statusCode: 200, headers: [], body: "{\"sku\":\"linen\"}"),
                for: endpoint
            )
            JettyParameterLocks.shared.setLocked(true, record: record)
            defer { cleanTraffic(endpoint) }

            // Act
            let matchedPlan = JettyTraffic.plan(for: request(matched))
            let otherPlan = JettyTraffic.plan(for: request(other))

            // Assert
            guard case let .mock(response, body) = matchedPlan.step else {
                Issue.record("Expected product456 to be mocked")
                return
            }
            #expect(response.statusCode == 200)
            #expect(body == Data("{\"sku\":\"linen\"}".utf8))
            guard case .send = otherPlan.step else {
                Issue.record("Expected product123 to be sent")
                return
            }
        }

        @Test
        func savedParameterDoesNotLimitTheBlockWhileTheSwitchIsOff() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            JettyRoutes.shared.register(["catalog/products/{productNumber}"])
            let sample = catalogPair()
            let matched = sample.matched
            let other = sample.other
            let endpoint = sample.endpoint
            JettyModifiers.shared.setResponse(
                JettyResponseOverride(
                    enabled: true,
                    statusCode: 200,
                    headers: [],
                    body: "{\"sku\":\"linen\"}",
                    parameters: [JettyParameterRule(id: UUID(), name: "productNumber", value: "product456")]
                ),
                for: endpoint
            )
            JettyGate.shared.setBlocked(true, endpoint: endpoint)
            defer { cleanTraffic(endpoint) }

            // Act
            let matchedPlan = JettyTraffic.plan(for: request(matched))
            let otherPlan = JettyTraffic.plan(for: request(other))

            // Assert
            guard case .blocked = matchedPlan.step, case .blocked = otherPlan.step else {
                Issue.record("Expected both products to be blocked while the switch is off")
                return
            }
        }

        @Test
        func typedParameterReplacesTheCapturedProduct() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            JettyRoutes.shared.register(["catalog/products/{productNumber}"])
            let sample = catalogPair()
            JettyParameterLocks.shared.setLocked(true, record: sample.record)
            JettyParameterLocks.shared.setValue("product123", name: "productNumber", record: sample.record)
            JettyGate.shared.setBlocked(true, endpoint: sample.endpoint)
            defer { cleanTraffic(sample.endpoint) }

            // Act
            let typedPlan = JettyTraffic.plan(for: request(sample.other))
            let capturedPlan = JettyTraffic.plan(for: request(sample.matched))

            // Assert
            guard case .blocked = typedPlan.step else {
                Issue.record("Expected the typed product123 to be blocked")
                return
            }
            guard case .send = capturedPlan.step else {
                Issue.record("Expected product456 to be sent")
                return
            }
        }

        @Test
        func parameterMismatchSendsTheCall() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            JettyRoutes.shared.register(["catalog/products/{productNumber}"])
            let url = URL(string: "https://traffic-\(UUID().uuidString).test/catalog/products/product456")!
            var prepared = URLRequest(url: url)
            prepared.httpMethod = "GET"
            let endpoint = JettyEndpoint.key(method: "GET", url: url)
            let record = JettyTestSupport.record(method: "GET", url: url.absoluteString)
            JettyModifiers.shared.setResponse(
                JettyResponseOverride(enabled: true, statusCode: 403, headers: [], body: "no"),
                for: endpoint
            )
            JettyParameterLocks.shared.setLocked(true, record: record)
            JettyParameterLocks.shared.setValue("product123", name: "productNumber", record: record)
            defer { cleanTraffic(endpoint) }

            // Act
            let plan = JettyTraffic.plan(for: prepared)

            // Assert
            guard case .send = plan.step else {
                Issue.record("Expected a parameter mismatch to send the call")
                return
            }
            #expect(plan.responseModified == false)
        }

        @Test
        func rewrittenRequestIsWhatWouldBeSent() {
            // Arrange
            let prepared = trafficRequest()
            let endpoint = JettyEndpoint.key(method: "GET", url: prepared.url)
            JettyModifiers.shared.setRequest(
                JettyRequestOverride(
                    enabled: true,
                    method: "POST",
                    url: "https://example.com/b",
                    headers: [],
                    body: "{}"
                ),
                for: endpoint
            )
            defer { cleanTraffic(endpoint) }

            // Act
            let plan = JettyTraffic.plan(for: prepared)

            // Assert
            guard case let .send(outbound) = plan.step else {
                Issue.record("Expected the rewritten call to be sent")
                return
            }
            #expect(plan.requestModified)
            #expect(outbound.httpMethod == "POST")
            #expect(outbound.url?.absoluteString == "https://example.com/b")
            #expect(outbound.httpBody == Data("{}".utf8))
        }

        private func catalogPair() -> (matched: String, other: URL, record: JettyRecord, endpoint: String) {
            let host = "shop-\(UUID().uuidString).example"
            let matched = "https://\(host)/catalog/products/product456"
            let other = URL(string: "https://\(host)/catalog/products/product123")!
            let record = JettyTestSupport.record(method: "GET", url: matched)
            return (matched, other, record, record.endpointKey)
        }

        private func request(_ url: URL) -> URLRequest {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            return request
        }

        private func request(_ url: String) -> URLRequest {
            request(URL(string: url)!)
        }

        private func trafficRequest() -> URLRequest {
            let url = URL(string: "https://traffic-\(UUID().uuidString).test/file")!
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            return request
        }

        private func cleanTraffic(_ endpoint: String) {
            JettyGate.shared.setBlocked(false, endpoint: endpoint)
            JettyDelays.shared.remove(endpoint)
            JettyModifiers.shared.setRequest(
                JettyRequestOverride(enabled: false, method: "GET", url: "", headers: [], body: ""),
                for: endpoint
            )
            JettyModifiers.shared.setResponse(
                JettyResponseOverride(enabled: false, statusCode: 200, headers: [], body: ""),
                for: endpoint
            )
            JettyParameterLocks.shared.remove(endpoint)
        }
    }
}
