//
//  JettySessionHookTests.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import XCTest
@testable import Jetty

final class JettySessionHookTests: XCTestCase {
    func testInstallsAndInjectsProtocol() {
        JettySessionHook.install()
        XCTAssertTrue(JettySessionHook.didInstall)

        let ephemeral = URLSessionConfiguration.ephemeral
        let classes = ephemeral.protocolClasses ?? []
        XCTAssertTrue(classes.contains { $0 == JettyURLProtocol.self })
        XCTAssertGreaterThan(classes.count, 1)

        let background = URLSessionConfiguration.background(withIdentifier: "jetty.test.\(UUID().uuidString)")
        let backgroundClasses = background.protocolClasses ?? []
        XCTAssertFalse(backgroundClasses.contains { $0 == JettyURLProtocol.self })
    }
}
