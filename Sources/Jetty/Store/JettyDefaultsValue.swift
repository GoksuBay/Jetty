//
//  JettyDefaultsValue.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

/// One JSON value under one `UserDefaults` key. Callers handle locking.
struct JettyDefaultsValue<Value: Codable> {
    let defaults: UserDefaults
    let key: JettyDefaultsKey

    var exists: Bool {
        defaults.data(forKey: key.rawValue) != nil
    }

    func load() -> Value? {
        guard let data = defaults.data(forKey: key.rawValue) else { return nil }
        return JettyJSONCoding.value(Value.self, from: data)
    }

    func save(_ value: Value) {
        guard let data = JettyJSONCoding.data(from: value) else { return }
        defaults.set(data, forKey: key.rawValue)
    }

    func remove() {
        defaults.removeObject(forKey: key.rawValue)
    }
}
