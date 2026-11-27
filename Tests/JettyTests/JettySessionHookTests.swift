//
//  JettySessionHookTests.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation
import Testing
@testable import Jetty

extension JettyUnitTests {

    @Suite
    struct SessionHook {
        @Test
        func installsAndInjectsProtocol() {
            // Arrange
            JettySessionHook.install()

            // Act
            let installed = JettySessionHook.didInstall
            let ephemeral = URLSessionConfiguration.ephemeral.protocolClasses ?? []
            let background = URLSessionConfiguration.background(withIdentifier: "jetty.test.\(UUID().uuidString)").protocolClasses ?? []

            // Assert
            #expect(installed)
            #expect(ephemeral.contains { $0 == JettyURLProtocol.self })
            #expect(ephemeral.count > 1)
            #expect(background.contains { $0 == JettyURLProtocol.self } == false)
        }

        @Test
        func secondInstallLeavesTheHookInPlace() {
            // Arrange
            JettySessionHook.install()

            // Act
            JettySessionHook.install()

            // Assert
            #expect(JettySessionHook.didInstall)
        }
    }
}
