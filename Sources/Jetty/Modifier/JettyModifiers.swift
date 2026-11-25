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

    private let defaults: UserDefaults
    private let requestKey = "jetty.requestOverrides"
    private let responseKey = "jetty.responseOverrides"
    private let lock = NSLock()
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func requests() -> [String: JettyRequestOverride] {
        lock.lock()
        defer { lock.unlock() }
        return load(JettyRequestOverride.self, key: requestKey)
    }

    func responses() -> [String: JettyResponseOverride] {
        lock.lock()
        defer { lock.unlock() }
        return load(JettyResponseOverride.self, key: responseKey)
    }

    func requestOverride(for endpoint: String) -> JettyRequestOverride? {
        lock.lock()
        defer { lock.unlock() }
        return load(JettyRequestOverride.self, key: requestKey)[endpoint]
    }

    func responseOverride(for endpoint: String) -> JettyResponseOverride? {
        lock.lock()
        defer { lock.unlock() }
        return load(JettyResponseOverride.self, key: responseKey)[endpoint]
    }

    func setRequest(_ override: JettyRequestOverride, for endpoint: String) {
        update(JettyRequestOverride.self, key: requestKey) { stored in
            stored[endpoint] = override
        }
    }

    func setResponse(_ override: JettyResponseOverride, for endpoint: String) {
        update(JettyResponseOverride.self, key: responseKey) { stored in
            stored[endpoint] = override
        }
    }

    func clear() {
        lock.lock()
        defaults.removeObject(forKey: requestKey)
        defaults.removeObject(forKey: responseKey)
        lock.unlock()
        NotificationCenter.default.post(name: JettyNotification.modifiersDidChange, object: nil)
    }

    private func update<Value: Codable>(
        _: Value.Type,
        key: String,
        change: (inout [String: Value]) -> Void
    ) {
        lock.lock()
        var stored = load(Value.self, key: key)
        change(&stored)
        if let data = try? encoder.encode(stored) {
            defaults.set(data, forKey: key)
        }
        lock.unlock()
        NotificationCenter.default.post(name: JettyNotification.modifiersDidChange, object: nil)
    }

    private func load<Value: Codable>(_: Value.Type, key: String) -> [String: Value] {
        guard let data = defaults.data(forKey: key) else { return [:] }
        return (try? decoder.decode([String: Value].self, from: data)) ?? [:]
    }
}
