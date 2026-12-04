//
//  JettyParameterLocks.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

/// Bir endpoint kuralını tek bir çağrının parametre değerlerine indirger.
struct JettyParameterLock: Codable, Equatable {
    var enabled: Bool
    var parameters: [JettyParameterRule]

    /// Kapalıyken bütün endpoint. Açıksa yalnız kayıtlı değerler.
    func covers(url: URL?) -> Bool {
        guard enabled else { return true }
        return parameters.matches(url: url)
    }

    var scopedValues: [String] {
        parameters.compactMap { rule in
            rule.isWildcard ? nil : rule.value.trimmed
        }
    }
}

/// Endpoint başına tek anahtar. Engel listesinden ayrı durur.
final class JettyParameterLocks {
    static let shared = JettyParameterLocks()

    let changes: JettySignal
    private let store: JettyEndpointStore<JettyParameterLock>

    // MARK: - Initialization
    init(defaults: UserDefaults = .standard) {
        let changes = JettySignal()
        self.changes = changes
        store = JettyEndpointStore(defaults: defaults, key: .parameterLocks, changes: changes)
    }

    func all() -> [String: JettyParameterLock] {
        store.all()
    }

    func lock(for endpoint: String) -> JettyParameterLock? {
        store.value(for: endpoint)
    }

    /// Anahtar açıkken dönen kurallar. Kapalıysa mock ve blok bütün değerlere uygulanır.
    func appliedRules(for endpoint: String) -> [JettyParameterRule]? {
        guard let lock = lock(for: endpoint), lock.enabled else { return nil }
        return lock.parameters
    }

    func covers(endpoint: String, url: URL?) -> Bool {
        guard let rules = appliedRules(for: endpoint) else { return true }
        return rules.matches(url: url)
    }

    func setLocked(_ locked: Bool, record: JettyRecord) {
        let endpoint = record.endpointKey
        let discovered = JettyEndpoint.parameters(in: record.url)
        let previous = lock(for: endpoint)?.parameters ?? []
        let parameters = discovered.map { found -> JettyParameterRule in
            if let saved = previous.first(where: { $0.name == found.name }) {
                return JettyParameterRule(id: saved.id, name: saved.name, value: saved.value)
            }
            return found
        }
        let updated = JettyParameterLock(enabled: locked, parameters: parameters)
        store.set(updated, for: endpoint)
        syncResponse(endpoint: endpoint, lock: updated)
    }

    /// Yazılan değer anahtarı açmaz. Kayıt yoksa anahtar kapalı kalır.
    func setValue(_ value: String, name: String, record: JettyRecord) {
        let endpoint = record.endpointKey
        let discovered = JettyEndpoint.parameters(in: record.url)
        let existing = lock(for: endpoint)
        var parameters = existing?.parameters ?? []
        if parameters.isEmpty {
            parameters = discovered
        } else {
            for found in discovered where !parameters.contains(where: { $0.name == found.name }) {
                parameters.append(found)
            }
        }
        guard let index = parameters.firstIndex(where: { $0.name == name }) else { return }
        parameters[index].value = value
        let updated = JettyParameterLock(enabled: existing?.enabled ?? false, parameters: parameters)
        store.set(updated, for: endpoint)
        syncResponse(endpoint: endpoint, lock: updated)
    }

    func remove(_ endpoint: String) {
        store.set(nil, for: endpoint)
    }

    func clear() {
        store.clear()
    }

    // MARK: - Private
    private func syncResponse(endpoint: String, lock: JettyParameterLock) {
        guard var response = JettyModifiers.shared.responseOverride(for: endpoint) else { return }
        response.parameters = lock.enabled
            ? lock.parameters
            : lock.parameters.map { rule in
                var copy = rule
                copy.value = ""
                return copy
            }
        JettyModifiers.shared.setResponse(response, for: endpoint)
    }
}
