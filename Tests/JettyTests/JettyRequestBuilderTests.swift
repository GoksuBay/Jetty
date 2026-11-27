//
//  JettyRequestBuilderTests.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation
import Testing
@testable import Jetty

extension JettyUnitTests {

    @Suite
    struct RequestBuilder {
        @Test
        func keepsExistingBody() {
            // Arrange
            var request = URLRequest(url: URL(string: "https://example.com/cart")!)
            request.httpMethod = "POST"
            request.httpBody = Data("{\"a\":1}".utf8)

            // Act
            let prepared = JettyRequestBuilder.prepared(request)

            // Assert
            #expect(prepared.httpBody == Data("{\"a\":1}".utf8))
            #expect(prepared.httpBodyStream == nil)
            #expect(prepared.httpMethod == "POST")
        }

        @Test
        func readsStreamIntoBody() {
            // Arrange
            var request = URLRequest(url: URL(string: "https://example.com/cart")!)
            request.httpBodyStream = InputStream(data: Data("payload".utf8))

            // Act
            let prepared = JettyRequestBuilder.prepared(request)

            // Assert
            #expect(prepared.httpBody == Data("payload".utf8))
            #expect(prepared.httpBodyStream == nil)
        }

        @Test
        func emptyStreamBecomesAnEmptyBody() {
            // Arrange
            var request = URLRequest(url: URL(string: "https://example.com/cart")!)
            request.httpBodyStream = InputStream(data: Data())

            // Act
            let prepared = JettyRequestBuilder.prepared(request)

            // Assert
            #expect(prepared.httpBody == Data())
            #expect(prepared.httpBodyStream == nil)
        }

        @Test
        func previewMarksTruncatedText() {
            // Arrange
            let data = Data(repeating: 65, count: JettyLimits.maxCapturedBytes + 10)

            // Act
            let preview = JettyBodyPreview.string(from: data)

            // Assert
            #expect(preview?.hasSuffix("\n… truncated") == true)
            #expect(preview?.hasPrefix("A") == true)
        }

        @Test
        func previewReturnsNilForEmptyBody() {
            // Arrange
            let missing: Data? = nil
            let empty = Data()

            // Act
            let missingPreview = JettyBodyPreview.string(from: missing)
            let emptyPreview = JettyBodyPreview.string(from: empty)

            // Assert
            #expect(missingPreview == nil)
            #expect(emptyPreview == nil)
        }

        @Test
        func previewNamesABinaryBody() {
            // Arrange
            let data = Data([0xFF, 0xFE])

            // Act
            let preview = JettyBodyPreview.string(from: data)

            // Assert
            #expect(preview == "<binary 2 bytes>")
        }
    }
}
