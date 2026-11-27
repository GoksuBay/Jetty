//
//  JettyStoreTests.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Combine
import Foundation
import Testing
@testable import Jetty

extension JettyUnitTests {

    @Suite
    struct Store {
        @Test
        func appendPublishesOnTheMainQueue() async {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let store = JettyStore(defaults: isolated.defaults, limit: 5)
            let flag = MainFlag()

            // Act
            await confirmation { confirm in
                let subscription = store.changes.sink { _ in
                    flag.onMain = Thread.isMainThread
                    confirm()
                }
                store.append(JettyTestSupport.record(url: "https://example.com/a", statusCode: 200))
                try? await Task.sleep(for: .seconds(1))
                withExtendedLifetime(subscription) {}
            }

            // Assert
            #expect(flag.onMain)
        }

        @Test
        func newestRecordIsFirst() {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let store = JettyStore(defaults: isolated.defaults, limit: 10)
            store.append(JettyTestSupport.record(url: "https://example.com/a", statusCode: 200))

            // Act
            store.append(JettyTestSupport.record(url: "https://example.com/b", statusCode: 200))
            let records = store.records()

            // Assert
            #expect(records.map(\.url) == ["https://example.com/b", "https://example.com/a"])
        }

        @Test
        func dropsRecordsBeyondTheLimit() {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let store = JettyStore(defaults: isolated.defaults, limit: 2)

            // Act
            store.append(JettyTestSupport.record(url: "https://example.com/alpha", statusCode: 200))
            store.append(JettyTestSupport.record(url: "https://example.com/beta", statusCode: 200))
            store.append(JettyTestSupport.record(url: "https://example.com/gamma", statusCode: 200))

            // Assert
            #expect(store.records().map(\.url) == ["https://example.com/gamma", "https://example.com/beta"])
        }

        @Test
        func trimsStoredBodies() {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let store = JettyStore(defaults: isolated.defaults, limit: 5)
            let body = String(repeating: "a", count: JettyLimits.maxBodyCharacters + 25)

            // Act
            store.append(JettyTestSupport.record(url: "https://example.com", requestBody: body, statusCode: 200))
            let stored = store.records()[0].requestBody

            // Assert
            #expect(stored?.count == JettyLimits.maxBodyCharacters + 1)
            #expect(stored?.hasSuffix("…") == true)
        }

        @Test
        func clearRemovesRecords() {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let store = JettyStore(defaults: isolated.defaults, limit: 5)
            store.append(JettyTestSupport.record(url: "https://example.com", statusCode: 200))

            // Act
            store.clear()

            // Assert
            #expect(store.records().isEmpty)
            #expect(store.calls().isEmpty)
        }

        @Test
        func sameEndpointIsListedOnceAndHistoryKeepsEachCall() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let store = JettyStore(defaults: isolated.defaults, limit: 5)
            store.append(JettyTestSupport.record(url: "https://example.com/catalog/products/product123", statusCode: 200))

            // Act
            store.append(JettyTestSupport.record(url: "https://example.com/catalog/products/product456", statusCode: 500))
            let records = store.records()

            // Assert
            #expect(records.count == 1)
            #expect(records[0].statusCode == 500)
            #expect(records[0].pathText == "example.com/catalog/products/{productNumber}")
            #expect(store.history(for: records[0].endpointKey).map(\.url) == [
                "https://example.com/catalog/products/product456",
                "https://example.com/catalog/products/product123"
            ])
        }

        @Test
        func historyDropsOldestCallsForOneEndpoint() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let store = JettyStore(defaults: isolated.defaults, limit: 10, historyLimit: 2)

            // Act
            store.append(JettyTestSupport.record(url: "https://example.com/catalog/products/product1", statusCode: 200))
            store.append(JettyTestSupport.record(url: "https://example.com/catalog/products/product2", statusCode: 200))
            store.append(JettyTestSupport.record(url: "https://example.com/catalog/products/product3", statusCode: 200))
            let history = store.history(for: store.records()[0].endpointKey)

            // Assert
            #expect(history.map(\.url) == [
                "https://example.com/catalog/products/product3",
                "https://example.com/catalog/products/product2"
            ])
        }

        @Test
        func oneEndpointCannotFillTheLog() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let store = JettyStore(defaults: isolated.defaults, limit: 3, historyLimit: 1)

            // Act
            store.append(JettyTestSupport.record(url: "https://example.com/alpha", statusCode: 200))
            store.append(JettyTestSupport.record(url: "https://example.com/beta", statusCode: 200))
            store.append(JettyTestSupport.record(url: "https://example.com/catalog/products/product1", statusCode: 200))
            store.append(JettyTestSupport.record(url: "https://example.com/catalog/products/product2", statusCode: 200))

            // Assert
            #expect(store.calls().map(\.url) == [
                "https://example.com/catalog/products/product2",
                "https://example.com/beta",
                "https://example.com/alpha"
            ])
        }

        @Test
        func deleteRemovesOneCall() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let store = JettyStore(defaults: isolated.defaults, limit: 5)
            store.append(JettyTestSupport.record(url: "https://example.com/catalog/products/product123", statusCode: 200))
            store.append(JettyTestSupport.record(url: "https://example.com/catalog/products/product456", statusCode: 500))
            let newest = store.calls()[0]

            // Act
            store.delete(id: newest.id)
            let records = store.records()

            // Assert
            #expect(records.count == 1)
            #expect(records[0].url == "https://example.com/catalog/products/product123")
            #expect(store.history(for: records[0].endpointKey).map(\.url) == [
                "https://example.com/catalog/products/product123"
            ])
        }

        @Test
        func clearHistoryRemovesOnlyThatEndpoint() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let store = JettyStore(defaults: isolated.defaults, limit: 5)
            store.append(JettyTestSupport.record(url: "https://example.com/alpha", statusCode: 200))
            store.append(JettyTestSupport.record(url: "https://example.com/catalog/products/product123", statusCode: 200))
            store.append(JettyTestSupport.record(url: "https://example.com/catalog/products/product456", statusCode: 200))
            let endpoint = store.records()[0].endpointKey

            // Act
            store.clearHistory(for: endpoint)

            // Assert
            #expect(store.history(for: endpoint).isEmpty)
            #expect(store.calls().map(\.url) == ["https://example.com/alpha"])
        }

        @Test
        func blockedFlagRoundTrips() {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let store = JettyStore(defaults: isolated.defaults, limit: 5)

            // Act
            store.append(JettyTestSupport.record(
                url: "https://example.com",
                statusCode: nil,
                errorDescription: "offline",
                blocked: true
            ))
            let record = store.records()[0]

            // Assert
            #expect(record.blocked)
            #expect(record.errorDescription == "offline")
            #expect(record.statusText == "Blocked")
        }

        @Test
        func urlErrorCodeRoundTrips() {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let store = JettyStore(defaults: isolated.defaults, limit: 5)

            // Act
            store.append(JettyTestSupport.record(
                url: "https://example.com",
                statusCode: 200,
                urlErrorCode: URLError.cancelled.rawValue
            ))
            let record = store.records()[0]

            // Assert
            #expect(record.urlErrorCode == URLError.cancelled.rawValue)
            #expect(record.statusText == "Cancelled")
        }

        @Test
        func uniqueByEndpointKeepsTheNewestCall() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            let newest = JettyTestSupport.record(url: "https://example.com/catalog/products/product456", statusCode: 500)
            let older = JettyTestSupport.record(url: "https://example.com/catalog/products/product123", statusCode: 200)

            // Act
            let rows = [newest, older].uniqueByEndpoint()

            // Assert
            #expect(rows.map(\.url) == [newest.url])
        }

        @Test
        func deletingAnUnknownCallLeavesTheLog() {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let store = JettyStore(defaults: isolated.defaults, limit: 5)
            let kept = JettyTestSupport.record(url: "https://example.com/alpha", statusCode: 200)
            store.append(kept)

            // Act
            store.delete(id: UUID())

            // Assert
            #expect(store.calls().map(\.id) == [kept.id])
        }

        @Test
        func clearingUnknownHistoryLeavesOtherCalls() {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let store = JettyStore(defaults: isolated.defaults, limit: 5)
            store.append(JettyTestSupport.record(url: "https://example.com/alpha", statusCode: 200))

            // Act
            store.clearHistory(for: "GET example.com/missing")

            // Assert
            #expect(store.calls().map(\.url) == ["https://example.com/alpha"])
        }
    }
}

private final class MainFlag: @unchecked Sendable {
    var onMain = false
}
