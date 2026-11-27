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
        tapCount = min(10, max(2, tapCount))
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

    private let defaults: UserDefaults
    private let key = "jetty.launch"
    private let lock = JettyLock()
    let changes = JettySignal()

    // MARK: - Initialization
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var options: JettyLaunchOptions {
        lock.withLock {
            guard let data = defaults.data(forKey: key),
                  var decoded = JettyJSONCoding.value(JettyLaunchOptions.self, from: data) else {
                return .default
            }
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
            let hasSaved = defaults.data(forKey: key) != nil
            let shouldWrite = replacing || !hasSaved
            if shouldWrite, let data = JettyJSONCoding.data(from: options) {
                defaults.set(data, forKey: key)
            }
            return shouldWrite
        }
        if shouldWrite {
            changes.send()
        }
    }
}
