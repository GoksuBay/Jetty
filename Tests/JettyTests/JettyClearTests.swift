//
//  JettyClearTests.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation
import Testing
@testable import Jetty

extension JettyUnitTests {

    @Suite
    struct Clear {
        @Test
        func clearDropsRecordsBlocksModifiersAndDelays() {
            // Arrange
            let url = "https://clear-\(UUID().uuidString).test/file"
            let record = JettyTestSupport.record(url: url, statusCode: 200)
            let endpoint = record.endpointKey
            var delay = JettyDelay()
            delay.timeoutEnabled = true
            JettyStore.shared.append(record)
            JettyGate.shared.setBlocked(true, endpoint: endpoint)
            JettyModifiers.shared.setRequest(
                JettyRequestOverride(enabled: true, method: "POST", url: url, headers: [], body: "{}"),
                for: endpoint
            )
            JettyDelays.shared.set(delay, for: endpoint)

            // Act
            Jetty.clear()

            // Assert
            #expect(JettyStore.shared.calls().contains { $0.url == url } == false)
            #expect(JettyGate.shared.isBlocked(endpoint) == false)
            #expect(JettyModifiers.shared.requestOverride(for: endpoint) == nil)
            #expect(JettyDelays.shared.setting(for: endpoint) == nil)
        }
    }
}
