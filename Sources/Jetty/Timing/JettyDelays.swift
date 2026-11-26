//
//  JettyDelays.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

/// Saved delay settings, one per endpoint.

final class JettyDelays {
    static let shared = JettyDelays()

    private let defaults: UserDefaults
    private let key = "jetty.delays"
    private let lock = JettyLock()
    let changes = JettySignal()

    // MARK: - Initialization
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func all() -> [String: JettyDelay] {
        lock.withLock { load() }
    }

    func setting(for endpoint: String) -> JettyDelay? {
        lock.withLock { load()[endpoint] }
    }

    func set(_ delay: JettyDelay, for endpoint: String) {
        update { stored in
            stored[endpoint] = delay
        }
    }

    func clear() {
        lock.withLock {
            defaults.removeObject(forKey: key)
        }
        changes.send()
    }

    func remove(_ endpoint: String) {
        update { stored in
            stored[endpoint] = nil
        }
    }

    // MARK: - Private
    private func update(_ change: (inout [String: JettyDelay]) -> Void) {
        lock.withLock {
            var stored = load()
            change(&stored)
            if let data = JettyJSONCoding.data(from: stored) {
                defaults.set(data, forKey: key)
            }
        }
        changes.send()
    }

    private func load() -> [String: JettyDelay] {
        guard let data = defaults.data(forKey: key) else { return [:] }
        return JettyJSONCoding.value([String: JettyDelay].self, from: data) ?? [:]
    }
}
