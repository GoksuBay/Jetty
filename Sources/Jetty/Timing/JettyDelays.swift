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

    let changes: JettySignal
    private let store: JettyEndpointStore<JettyDelay>

    // MARK: - Initialization
    init(defaults: UserDefaults = .standard) {
        let changes = JettySignal()
        self.changes = changes
        store = JettyEndpointStore(defaults: defaults, key: .delays, changes: changes)
    }

    func all() -> [String: JettyDelay] {
        store.all()
    }

    func setting(for endpoint: String) -> JettyDelay? {
        store.value(for: endpoint)
    }

    /// The saved setting when it changes anything. `nil` otherwise.
    func activeSetting(for endpoint: String) -> JettyDelay? {
        setting(for: endpoint).flatMap { $0.isActive ? $0 : nil }
    }

    func set(_ delay: JettyDelay, for endpoint: String) {
        store.set(delay, for: endpoint)
    }

    func remove(_ endpoint: String) {
        store.set(nil, for: endpoint)
    }

    func clear() {
        store.clear()
    }
}
