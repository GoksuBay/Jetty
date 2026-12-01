//
//  JettyRecordTests.swift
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
    struct Record {
        @Test
        func durationTextUsesMillisecondsUntilOneSecond() {
            // Arrange
            let fast = JettyTestSupport.record(duration: 0.42)
            let boundary = JettyTestSupport.record(duration: 1)

            // Act
            let fastText = fast.formattedDuration
            let boundaryText = boundary.formattedDuration

            // Assert
            #expect(fastText == "420 ms")
            #expect(boundaryText == "1.00 s")
        }

        @Test
        func durationColorFollowsTheLength() {
            // Arrange
            let short = 0.49
            let medium = 0.5
            let long = 2.0

            // Act
            let shortColor = JettyAppearance.durationColor(for: short)
            let mediumColor = JettyAppearance.durationColor(for: medium)
            let stillMedium = JettyAppearance.durationColor(for: 1.99)
            let longColor = JettyAppearance.durationColor(for: long)

            // Assert
            #expect(shortColor == .gray)
            #expect(mediumColor == .orange)
            #expect(stillMedium == .orange)
            #expect(longColor == .red)
        }

        @Test
        func statusTextPrefersBlockThenTransportThenHTTP() {
            // Arrange
            let blocked = JettyTestSupport.record(statusCode: 200, blocked: true, urlErrorCode: URLError.cancelled.rawValue)
            let succeeded = JettyTestSupport.record(statusCode: 204)
            let failed = JettyTestSupport.record(statusCode: nil, errorDescription: "offline")
            let unknown = JettyTestSupport.record(statusCode: nil)

            // Act
            let blockedText = blocked.statusText
            let succeededText = succeeded.statusText
            let failedText = failed.statusText
            let unknownText = unknown.statusText

            // Assert
            #expect(blockedText == "Blocked")
            #expect(succeededText == "204")
            #expect(failedText == "Failed")
            #expect(unknownText == "—")
        }

        @Test
        func mockMarkWinsOverAnEditedRequest() {
            // Arrange
            let mocked = JettyTestSupport.record(requestModified: true, responseModified: true)
            let edited = JettyTestSupport.record(requestModified: true)
            let plain = JettyTestSupport.record()

            // Act
            let mockTitle = mocked.modification.title
            let editedTitle = edited.modification.title
            let plainTitle = plain.modification.title

            // Assert
            #expect(mockTitle == "Mock")
            #expect(editedTitle == "Edited")
            #expect(plainTitle == nil)
        }

        @Test
        func jsonCodingRoundTripsADelay() {
            // Arrange
            var delay = JettyDelay()
            delay.startEnabled = true
            delay.startSeconds = 3
            delay.slowdown = .fifty

            // Act
            let decoded = JettyJSONCoding.data(from: delay).flatMap { JettyJSONCoding.value(JettyDelay.self, from: $0) }

            // Assert
            #expect(decoded == delay)
        }

        @Test
        func documentsDescribeEditedBlockedAndMockedCalls() {
            // Arrange
            let edited = JettyTestSupport.record(
                url: "https://example.com/edited",
                requestModified: true
            )
            let blocked = JettyTestSupport.record(
                url: "https://example.com/blocked",
                statusCode: nil,
                blocked: true
            )
            let mocked = JettyTestSupport.record(
                url: "https://example.com/mocked",
                statusCode: 403,
                responseModified: true
            )

            // Act
            let editedDocument = edited.document(for: .request)
            let blockedDocument = blocked.document(for: .response)
            let mockedDocument = mocked.document(for: .response)

            // Assert
            #expect(editedDocument.contains("Edited request"))
            #expect(blockedDocument.contains("The request was not sent."))
            #expect(blockedDocument.contains("Mocked response") == false)
            #expect(mockedDocument.contains("Mocked response. The request was not sent."))
        }
    }
}
