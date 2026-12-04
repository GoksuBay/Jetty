//
//  JettyGateTests.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation
import Testing
@testable import Jetty

extension JettyUnitTests {

    @Suite
    struct Gate {
        @Test
        func endpointsAreAllowedUntilBlocked() {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let gate = JettyGate(defaults: isolated.defaults)

            // Act
            let blocked = gate.isBlocked("GET example.com/cart")

            // Assert
            #expect(blocked == false)
        }

        @Test
        func blockedEndpointPersists() {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let gate = JettyGate(defaults: isolated.defaults)
            gate.setBlocked(true, endpoint: "GET example.com/cart")

            // Act
            let reloaded = JettyGate(defaults: isolated.defaults)

            // Assert
            #expect(reloaded.isBlocked("GET example.com/cart"))
            #expect(reloaded.isBlocked("POST example.com/cart") == false)
        }

        @Test
        func parameterLockStaysOutsideTheBlockList() {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let gate = JettyGate(defaults: isolated.defaults)
            let locks = JettyParameterLocks(defaults: isolated.defaults)
            let host = "shop-\(UUID().uuidString).example"
            let record = JettyTestSupport.record(
                method: "GET",
                url: "https://\(host)/catalog/products/product456"
            )
            let other = URL(string: "https://\(host)/catalog/products/product123")!

            // Act
            gate.setBlocked(true, endpoint: record.endpointKey)
            locks.setLocked(true, record: record)
            let stored = isolated.defaults.stringArray(forKey: "jetty.blockedEndpoints")
            let reloaded = JettyParameterLocks(defaults: isolated.defaults)

            // Assert
            #expect(stored == [record.endpointKey])
            #expect(reloaded.covers(endpoint: record.endpointKey, url: URL(string: record.url)))
            #expect(reloaded.covers(endpoint: record.endpointKey, url: other) == false)
        }

        @Test
        func typingAParameterLeavesTheSwitchOff() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let locks = JettyParameterLocks(defaults: isolated.defaults)
            let record = JettyTestSupport.record(
                method: "GET",
                url: "https://shop-\(UUID().uuidString).example/orders/product456"
            )

            // Act
            locks.setValue("linen", name: "productNumber", record: record)
            let stored = locks.lock(for: record.endpointKey)

            // Assert
            #expect(stored?.enabled == false)
            #expect(stored?.parameters.first { $0.name == "productNumber" }?.value == "linen")
        }

        @Test
        func blockedValuesAreStoredAsAStringArray() {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let gate = JettyGate(defaults: isolated.defaults)

            // Act
            gate.setBlocked(true, endpoint: "GET example.com/cart")
            let stored = isolated.defaults.stringArray(forKey: "jetty.blockedEndpoints")

            // Assert
            #expect(stored == ["GET example.com/cart"])
        }

        @Test
        func unblockingRemovesOnlyThatEndpoint() {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let gate = JettyGate(defaults: isolated.defaults)
            gate.setBlocked(true, endpoint: "GET example.com/a")
            gate.setBlocked(true, endpoint: "GET example.com/b")

            // Act
            gate.setBlocked(false, endpoint: "GET example.com/a")

            // Assert
            #expect(gate.isBlocked("GET example.com/a") == false)
            #expect(gate.isBlocked("GET example.com/b"))
        }

        @Test
        func clearRemovesBlocks() {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let gate = JettyGate(defaults: isolated.defaults)
            gate.setBlocked(true, endpoint: "GET example.com/a")

            // Act
            gate.clear()

            // Assert
            #expect(gate.isBlocked("GET example.com/a") == false)
        }

        @Test
        func endpointKeyDropsQueryValues() {
            // Arrange
            let url = URL(string: "https://example.com:443/cart?id=1")

            // Act
            let key = JettyEndpoint.key(method: "get", url: url)

            // Assert
            #expect(key == "GET example.com:443/cart?id")
        }

        @Test
        func missingURLKeepsOnlyTheMethod() {
            // Arrange
            let method = "post"

            // Act
            let key = JettyEndpoint.key(method: method, url: nil)

            // Assert
            #expect(key == "POST")
        }

        @Test
        func routeNamesPathParameter() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            JettyRoutes.shared.register(["catalog/products/{productNumber}"])
            let first = URL(string: "http://192.168.1.187:8443/api/shop/catalog/products/product123")
            let second = URL(string: "http://192.168.1.187:8443/api/shop/catalog/products/linen")

            // Act
            let path = JettyEndpoint.displayPath(for: first)
            let firstKey = JettyEndpoint.key(method: "POST", url: first)
            let secondKey = JettyEndpoint.key(method: "POST", url: second)

            // Assert
            #expect(path == "192.168.1.187:8443/api/shop/catalog/products/{productNumber}")
            #expect(firstKey == secondKey)
        }

        @Test
        func queryNamesStayUniqueAcrossValues() {
            // Arrange
            let first = URL(string: "https://example.com/orders/receipts?sku=1&color=red")
            let second = URL(string: "https://example.com/orders/receipts?color=blue&sku=2")

            // Act
            let firstKey = JettyEndpoint.key(method: "GET", url: first)
            let secondKey = JettyEndpoint.key(method: "GET", url: second)

            // Assert
            #expect(firstKey == secondKey)
            #expect(firstKey == "GET example.com/orders/receipts?color&sku")
        }

        @Test
        func heuristicNamesProductNumbersUUIDsAndDigits() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            let product = URL(string: "https://example.com/catalog/products/product123")
            let identifier = UUID().uuidString
            let digits = URL(string: "https://example.com/items/0042")
            let literal = URL(string: "https://example.com/items/ready")
            let unique = URL(string: "https://example.com/items/\(identifier)")

            // Act
            let productPath = JettyEndpoint.displayPath(for: product)
            let uniquePath = JettyEndpoint.displayPath(for: unique)
            let digitPath = JettyEndpoint.displayPath(for: digits)
            let literalPath = JettyEndpoint.displayPath(for: literal)

            // Assert
            #expect(productPath == "example.com/catalog/products/{productNumber}")
            #expect(uniquePath == "example.com/items/{id}")
            #expect(digitPath == "example.com/items/{id}")
            #expect(literalPath == "example.com/items/ready")
        }

        @Test
        func longerRouteWinsOverAShorterOne() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            JettyRoutes.shared.register([
                "{id}",
                "catalog/products/{productNumber}"
            ])
            let url = URL(string: "https://example.com/api/catalog/products/product123")

            // Act
            let path = JettyEndpoint.displayPath(for: url)

            // Assert
            #expect(path == "example.com/api/catalog/products/{productNumber}")
        }
    }
}
