//
//  JettyModifiers.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

/// Saved request and response edits, one pair per endpoint.

final class JettyModifiers {
    static let shared = JettyModifiers()

    let changes: JettySignal
    private let requestStore: JettyEndpointStore<JettyRequestOverride>
    private let responseStore: JettyEndpointStore<JettyResponseOverride>

    // MARK: - Initialization
    init(defaults: UserDefaults = .standard) {
        let changes = JettySignal()
        self.changes = changes
        requestStore = JettyEndpointStore(defaults: defaults, key: .requestOverrides, changes: changes)
        responseStore = JettyEndpointStore(defaults: defaults, key: .responseOverrides, changes: changes)
    }

    func requests() -> [String: JettyRequestOverride] {
        requestStore.all()
    }

    func responses() -> [String: JettyResponseOverride] {
        responseStore.all()
    }

    func requestOverride(for endpoint: String) -> JettyRequestOverride? {
        requestStore.value(for: endpoint)
    }

    func responseOverride(for endpoint: String) -> JettyResponseOverride? {
        responseStore.value(for: endpoint)
    }

    func setRequest(_ override: JettyRequestOverride, for endpoint: String) {
        requestStore.set(override, for: endpoint)
    }

    func setResponse(_ override: JettyResponseOverride, for endpoint: String) {
        responseStore.set(override, for: endpoint)
    }

    func clear() {
        requestStore.clear()
        responseStore.clear()
    }
}
