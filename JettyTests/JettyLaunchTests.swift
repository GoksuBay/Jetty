//
//  JettyLaunchTests.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import XCTest
@testable import Jetty

final class JettyLaunchTests: XCTestCase {
    private var suiteName = ""
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "JettyLaunchTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    func testDefaultOpensWithTheFloatingButton() {
        let store = JettyLaunchStore(defaults: defaults)
        XCTAssertEqual(store.options, .default)
        XCTAssertTrue(store.options.buttonEnabled)
        XCTAssertFalse(store.options.shakeEnabled)
        XCTAssertFalse(store.options.tapEnabled)
    }

    func testOptionsRoundTrip() {
        let store = JettyLaunchStore(defaults: defaults)
        store.save(JettyLaunchOptions(shakeEnabled: true, tapEnabled: true, tapCount: 4, buttonEnabled: false))

        let reloaded = JettyLaunchStore(defaults: defaults)
        XCTAssertEqual(
            reloaded.options,
            JettyLaunchOptions(shakeEnabled: true, tapEnabled: true, tapCount: 4, buttonEnabled: false)
        )
    }

    func testTurningEveryTriggerOffKeepsTheButton() {
        var options = JettyLaunchOptions(shakeEnabled: false, tapEnabled: false, tapCount: 3, buttonEnabled: false)
        options.normalize()
        XCTAssertTrue(options.buttonEnabled)
        XCTAssertTrue(options.hasTrigger)
    }

    func testStartOptionsApplyWhenNothingIsSaved() {
        let store = JettyLaunchStore(defaults: defaults)
        store.applyInitial(JettyLaunchOptions(shakeEnabled: true, tapEnabled: true, tapCount: 5, buttonEnabled: false))

        XCTAssertEqual(
            store.options,
            JettyLaunchOptions(shakeEnabled: true, tapEnabled: true, tapCount: 5, buttonEnabled: false)
        )
    }

    func testSavedOptionsWinOverStart() {
        let store = JettyLaunchStore(defaults: defaults)
        store.save(JettyLaunchOptions(shakeEnabled: true, tapEnabled: false, tapCount: 3, buttonEnabled: false))
        store.applyInitial(JettyLaunchOptions(shakeEnabled: false, tapEnabled: true, tapCount: 8, buttonEnabled: true))

        XCTAssertEqual(
            store.options,
            JettyLaunchOptions(shakeEnabled: true, tapEnabled: false, tapCount: 3, buttonEnabled: false)
        )
    }

    func testTapCountStaysInRange() {
        var options = JettyLaunchOptions(shakeEnabled: true, tapEnabled: true, tapCount: 99, buttonEnabled: false)
        options.normalize()
        XCTAssertEqual(options.tapCount, 10)

        options.tapCount = 1
        options.normalize()
        XCTAssertEqual(options.tapCount, 2)
    }
}
