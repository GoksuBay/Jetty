//
//  JettyListTests.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation
import Testing
@testable import Jetty

extension JettyUnitTests {

    @Suite
    struct List {
        @Test
        func filteredListKeepsOneRowPerEndpoint() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            let viewModel = JettyListViewModel()
            let alpha = JettyTestSupport.record(url: "https://example.com/alpha", statusCode: 200)
            let newerProduct = JettyTestSupport.record(url: "https://example.com/catalog/products/product456", statusCode: 500)
            let olderProduct = JettyTestSupport.record(url: "https://example.com/catalog/products/product123", statusCode: 200)

            // Act
            let rows = viewModel.rows(in: [newerProduct, olderProduct, alpha], live: [])

            // Assert
            #expect(rows.map(\.id) == [newerProduct.id, alpha.id])
        }

        @Test
        func blankSearchReturnsEveryRow() {
            // Arrange
            let viewModel = JettyListViewModel()
            viewModel.query = "   "
            let first = JettyTestSupport.record(url: "https://example.com/alpha", statusCode: 200)
            let second = JettyTestSupport.record(url: "https://example.com/beta", statusCode: 404)

            // Act
            let rows = viewModel.rows(in: [first, second], live: [])

            // Assert
            #expect(rows.map(\.id) == [first.id, second.id])
        }

        @Test
        func searchMatchesTheMethodAndAnEmptyResultChangesTheTitle() {
            // Arrange
            let viewModel = JettyListViewModel()
            let get = JettyTestSupport.record(method: "GET", url: "https://example.com/alpha", statusCode: 200)
            let post = JettyTestSupport.record(method: "POST", url: "https://example.com/beta", statusCode: 201)
            viewModel.query = "post"

            // Act
            let matches = viewModel.rows(in: [get, post], live: [])
            viewModel.query = "missing"
            let none = viewModel.rows(in: [get, post], live: [])
            let emptyTitle = viewModel.emptyTitle
            viewModel.query = "  "
            let idleTitle = viewModel.emptyTitle

            // Assert
            #expect(matches.map(\.id) == [post.id])
            #expect(none.isEmpty)
            #expect(emptyTitle == "No matching requests")
            #expect(idleTitle == "No requests yet")
        }

        @Test
        func sectionTitleFollowsTheListMode() {
            // Arrange
            let viewModel = JettyListViewModel()

            // Act
            let filtered = viewModel.sectionTitle(for: 2)
            viewModel.mode = .all
            let all = viewModel.sectionTitle(for: 2)
            viewModel.mode = .modified
            let modified = viewModel.sectionTitle(for: 2)
            let emptyTitle = viewModel.emptyTitle

            // Assert
            #expect(filtered == "2 endpoints")
            #expect(all == "2 requests")
            #expect(modified == "2 modified")
            #expect(emptyTitle == "No modified responses")
        }

        @Test
        func modifiedModeKeepsBlockedAndMockedOrders() {
            // Arrange
            let viewModel = JettyListViewModel()
            viewModel.mode = .modified
            let shipped = JettyTestSupport.record(url: "https://shop.example/orders/order123", statusCode: 200)
            let blocked = JettyTestSupport.record(
                url: "https://shop.example/orders/order456",
                statusCode: nil,
                blocked: true
            )
            let mocked = JettyTestSupport.record(
                url: "https://shop.example/catalog/products/product456",
                statusCode: 200,
                responseModified: true
            )
            let edited = JettyTestSupport.record(
                url: "https://shop.example/catalog/products/product123",
                statusCode: 200,
                requestModified: true
            )

            // Act
            let rows = viewModel.rows(in: [mocked, blocked, shipped, edited], live: [])

            // Assert
            #expect(rows.map(\.id) == [mocked.id, blocked.id])
        }

        @Test
        func allModeKeepsEveryCallForOneEndpoint() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            let viewModel = JettyListViewModel()
            viewModel.mode = .all
            let newer = JettyTestSupport.record(url: "https://example.com/catalog/products/product456", statusCode: 500)
            let older = JettyTestSupport.record(url: "https://example.com/catalog/products/product123", statusCode: 200)

            // Act
            let rows = viewModel.rows(in: [newer, older], live: [])

            // Assert
            #expect(rows.map(\.id) == [newer.id, older.id])
        }

        @Test
        func searchMatchesThePathAndTheStatusCode() {
            // Arrange
            JettyRoutes.shared.reset()
            defer { JettyRoutes.shared.reset() }
            let viewModel = JettyListViewModel()
            let catalog = JettyTestSupport.record(url: "https://example.com/catalog/products/product123", statusCode: 200)
            let missing = JettyTestSupport.record(url: "https://example.com/alpha", statusCode: 404)

            // Act
            viewModel.query = "catalog"
            let byPath = viewModel.rows(in: [catalog, missing], live: [])
            viewModel.query = "404"
            let byStatus = viewModel.rows(in: [catalog, missing], live: [])

            // Assert
            #expect(byPath.map(\.id) == [catalog.id])
            #expect(byStatus.map(\.id) == [missing.id])
        }
    }
}
