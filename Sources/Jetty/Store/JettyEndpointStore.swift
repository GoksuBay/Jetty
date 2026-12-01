//
//  JettyEndpointStore.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

/// Saved values, one per endpoint, kept as a single JSON dictionary.
final class JettyEndpointStore<Value: Codable> {
    private let storage: JettyDefaultsValue<[String: Value]>
    private let lock = JettyLock()
    private let changes: JettySignal

    // MARK: - Initialization
    init(defaults: UserDefaults, key: JettyDefaultsKey, changes: JettySignal) {
        storage = JettyDefaultsValue(defaults: defaults, key: key)
        self.changes = changes
    }

    func all() -> [String: Value] {
        lock.withLock { storage.load() ?? [:] }
    }

    func value(for endpoint: String) -> Value? {
        all()[endpoint]
    }

    /// `nil` removes the endpoint.
    func set(_ value: Value?, for endpoint: String) {
        lock.withLock {
            var stored = storage.load() ?? [:]
            stored[endpoint] = value
            storage.save(stored)
        }
        changes.send()
    }

    func clear() {
        lock.withLock { storage.remove() }
        changes.send()
    }
}
