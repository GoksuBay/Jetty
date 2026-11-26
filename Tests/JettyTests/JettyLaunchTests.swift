//
//  JettyLaunchTests.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation
import Testing
@testable import Jetty

extension JettyUnitTests {

    @Suite
    struct Launch {
        @Test
        func defaultOpensWithTheFloatingButton() {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let store = JettyLaunchStore(defaults: isolated.defaults)

            // Act
            let options = store.options

            // Assert
            #expect(options == .default)
            #expect(options.buttonEnabled)
            #expect(options.shakeEnabled == false)
            #expect(options.tapEnabled == false)
        }

        @Test
        func optionsRoundTrip() {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let store = JettyLaunchStore(defaults: isolated.defaults)
            let saved = JettyLaunchOptions(shakeEnabled: true, tapEnabled: true, tapCount: 4, buttonEnabled: false)

            // Act
            store.save(saved)
            let reloaded = JettyLaunchStore(defaults: isolated.defaults).options

            // Assert
            #expect(reloaded == saved)
        }

        @Test
        func turningEveryTriggerOffKeepsTheButton() {
            // Arrange
            var options = JettyLaunchOptions(shakeEnabled: false, tapEnabled: false, tapCount: 3, buttonEnabled: false)

            // Act
            options.normalize()

            // Assert
            #expect(options.buttonEnabled)
            #expect(options.hasTrigger)
        }

        @Test
        func shakeAloneStaysEnabled() {
            // Arrange
            var options = JettyLaunchOptions(shakeEnabled: true, tapEnabled: false, tapCount: 3, buttonEnabled: false)

            // Act
            options.normalize()

            // Assert
            #expect(options.shakeEnabled)
            #expect(options.buttonEnabled == false)
            #expect(options.hasTrigger)
        }

        @Test
        func startOptionsApplyWhenNothingIsSaved() {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let store = JettyLaunchStore(defaults: isolated.defaults)
            let initial = JettyLaunchOptions(shakeEnabled: true, tapEnabled: true, tapCount: 5, buttonEnabled: false)

            // Act
            store.applyInitial(initial)

            // Assert
            #expect(store.options == initial)
        }

        @Test
        func savedOptionsWinOverStart() {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let store = JettyLaunchStore(defaults: isolated.defaults)
            let saved = JettyLaunchOptions(shakeEnabled: true, tapEnabled: false, tapCount: 3, buttonEnabled: false)
            store.save(saved)

            // Act
            store.applyInitial(JettyLaunchOptions(shakeEnabled: false, tapEnabled: true, tapCount: 8, buttonEnabled: true))

            // Assert
            #expect(store.options == saved)
        }

        @Test
        func secondStartDoesNotReplaceTheFirstStart() {
            // Arrange
            let isolated = JettyTestSupport.isolatedDefaults()
            defer { isolated.reset() }
            let store = JettyLaunchStore(defaults: isolated.defaults)
            let first = JettyLaunchOptions(shakeEnabled: true, tapEnabled: false, tapCount: 3, buttonEnabled: false)
            store.applyInitial(first)

            // Act
            store.applyInitial(JettyLaunchOptions(shakeEnabled: false, tapEnabled: true, tapCount: 6, buttonEnabled: true))

            // Assert
            #expect(store.options == first)
        }

        @Test
        func tapCountStaysInRange() {
            // Arrange
            var options = JettyLaunchOptions(shakeEnabled: true, tapEnabled: true, tapCount: 99, buttonEnabled: false)

            // Act
            options.normalize()
            let high = options.tapCount
            options.tapCount = 1
            options.normalize()

            // Assert
            #expect(high == 10)
            #expect(options.tapCount == 2)
        }

        @Test
        func turningOffTheLastTriggerKeepsTheSavedChoice() {
            // Arrange
            let before = JettyLaunchStore.shared.options
            defer { JettyLaunchStore.shared.save(before) }
            let model = JettySetupViewModel(
                settings: JettyLaunchOptions(shakeEnabled: true, tapEnabled: false, tapCount: 3, buttonEnabled: false)
            )

            // Act
            let message = model.apply { options in
                options.shakeEnabled = false
            }

            // Assert
            #expect(message == "Keep at least one way to open Jetty.")
            #expect(model.settings.shakeEnabled)
            #expect(JettyLaunchStore.shared.options == before)
        }
    }
}
