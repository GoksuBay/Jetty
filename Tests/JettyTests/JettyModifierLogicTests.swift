//
//  JettyModifierLogicTests.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation
import Testing
@testable import Jetty

extension JettyUnitTests {

    @Suite
    struct ModifierLogic {
        @Test
        func draftWaitsBeforeItIsSaved() async {
            // Arrange
            let record = JettyTestSupport.record(url: "https://modifier-\(UUID().uuidString).test/file")
            let endpoint = record.endpointKey
            defer { Self.forget(endpoint) }
            let model = JettyModifierViewModel(route: JettyModifierViewContracts.Route(record: record, kind: .request))

            // Act
            model.bodyText.wrappedValue = "edited-body"
            let immediate = JettyModifiers.shared.requestOverride(for: endpoint)?.body
            await Self.wait(0.15)
            let duringTheWait = JettyModifiers.shared.requestOverride(for: endpoint)?.body
            await Self.wait(0.45)
            let saved = JettyModifiers.shared.requestOverride(for: endpoint)?.body

            // Assert
            #expect(immediate == nil)
            #expect(duringTheWait == nil)
            #expect(saved == "edited-body")
        }

        @Test
        func flushWritesTheDraftImmediately() {
            // Arrange
            let record = JettyTestSupport.record(url: "https://modifier-\(UUID().uuidString).test/file")
            let endpoint = record.endpointKey
            defer { Self.forget(endpoint) }
            let model = JettyModifierViewModel(route: JettyModifierViewContracts.Route(record: record, kind: .request))
            model.bodyText.wrappedValue = "now"

            // Act
            model.flush()
            let saved = JettyModifiers.shared.requestOverride(for: endpoint)?.body

            // Assert
            #expect(saved == "now")
        }

        @Test
        func leavingTheScreenWritesTheDraft() {
            // Arrange
            let record = JettyTestSupport.record(url: "https://modifier-\(UUID().uuidString).test/file")
            let endpoint = record.endpointKey
            defer { Self.forget(endpoint) }

            // Act
            func abandon() {
                let model = JettyModifierViewModel(route: JettyModifierViewContracts.Route(record: record, kind: .request))
                model.bodyText.wrappedValue = "from-deinit"
            }
            abandon()
            let saved = JettyModifiers.shared.requestOverride(for: endpoint)?.body

            // Assert
            #expect(saved == "from-deinit")
        }

        @Test
        func invalidStatusIsFlaggedOnlyWhileTheMockIsOn() {
            // Arrange
            let record = JettyTestSupport.record(url: "https://modifier-\(UUID().uuidString).test/file", statusCode: 200)
            defer { Self.forget(record.endpointKey) }
            let model = JettyModifierViewModel(route: JettyModifierViewContracts.Route(record: record, kind: .response))
            model.responseDraft.enabled = true
            model.responseDraft.statusCode = 99

            // Act
            let invalid = model.responseStatusInvalid
            model.responseDraft.statusCode = 404
            let valid = model.responseStatusInvalid
            model.responseDraft.enabled = false
            model.responseDraft.statusCode = 99
            let disabled = model.responseStatusInvalid

            // Assert
            #expect(invalid)
            #expect(valid == false)
            #expect(disabled == false)
        }

        @Test
        func anEnabledMockBlocksRequestEditing() {
            // Arrange
            let record = JettyTestSupport.record(url: "https://modifier-\(UUID().uuidString).test/file")
            defer { Self.forget(record.endpointKey) }
            let requestModel = JettyModifierViewModel(route: JettyModifierViewContracts.Route(record: record, kind: .request))
            let responseModel = JettyModifierViewModel(route: JettyModifierViewContracts.Route(record: record, kind: .response))

            // Act
            requestModel.responseDraft.enabled = true
            responseModel.responseDraft.enabled = true

            // Assert
            #expect(requestModel.requestBlockedByMock)
            #expect(responseModel.requestBlockedByMock == false)
        }

        private static func wait(_ seconds: TimeInterval) async {
            await withCheckedContinuation { continuation in
                DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
                    continuation.resume()
                }
            }
        }

        private static func forget(_ endpoint: String) {
            JettyModifiers.shared.setRequest(
                JettyRequestOverride(enabled: false, method: "GET", url: "", headers: [], body: ""),
                for: endpoint
            )
            JettyModifiers.shared.setResponse(
                JettyResponseOverride(enabled: false, statusCode: 200, headers: [], body: ""),
                for: endpoint
            )
        }
    }
}
