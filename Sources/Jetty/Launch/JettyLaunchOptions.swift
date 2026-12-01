//
//  JettyLaunchOptions.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

public struct JettyLaunchOptions: Codable, Equatable {
    public var shakeEnabled: Bool
    public var tapEnabled: Bool
    public var tapCount: Int
    public var buttonEnabled: Bool

    public static let `default` = JettyLaunchOptions(
        shakeEnabled: false,
        tapEnabled: false,
        tapCount: 3,
        buttonEnabled: true
    )

    // MARK: - Initialization
    public init(
        shakeEnabled: Bool = false,
        tapEnabled: Bool = false,
        tapCount: Int = 3,
        buttonEnabled: Bool = true
    ) {
        self.shakeEnabled = shakeEnabled
        self.tapEnabled = tapEnabled
        self.tapCount = tapCount
        self.buttonEnabled = buttonEnabled
    }

    var hasTrigger: Bool {
        shakeEnabled || tapEnabled || buttonEnabled
    }

    mutating func clamp() {
        tapCount = tapCount.clamped(to: JettyLimits.tapCount)
    }

    mutating func normalize() {
        clamp()
        if !hasTrigger {
            buttonEnabled = true
        }
    }
}

final class JettyLaunchStore {
    static let shared = JettyLaunchStore()

    private let storage: JettyDefaultsValue<JettyLaunchOptions>
    private let lock = JettyLock()
    let changes = JettySignal()

    // MARK: - Initialization
    init(defaults: UserDefaults = .standard) {
        storage = JettyDefaultsValue(defaults: defaults, key: .launch)
    }

    var options: JettyLaunchOptions {
        lock.withLock {
            guard var decoded = storage.load() else { return .default }
            decoded.normalize()
            return decoded
        }
    }

    func save(_ options: JettyLaunchOptions) {
        write(options, replacing: true)
    }

    /// Stores these options only when Setup has not saved any yet.
    func applyInitial(_ options: JettyLaunchOptions) {
        write(options, replacing: false)
    }

    // MARK: - Private
    private func write(_ options: JettyLaunchOptions, replacing: Bool) {
        var options = options
        options.normalize()
        let shouldWrite = lock.withLock { () -> Bool in
            let shouldWrite = replacing || !storage.exists
            if shouldWrite {
                storage.save(options)
            }
            return shouldWrite
        }
        if shouldWrite {
            changes.send()
        }
    }
}
