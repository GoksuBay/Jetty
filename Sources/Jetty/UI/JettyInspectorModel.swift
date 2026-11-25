//
//  JettyInspectorModel.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

final class JettyInspectorModel: ObservableObject {
    @Published private(set) var calls: [JettyRecord] = []
    @Published private(set) var gateTick = 0
    @Published private(set) var modifierTick = 0

    private var observers: [NSObjectProtocol] = []

    var records: [JettyRecord] {
        var seen: Set<String> = []
        return calls.filter { seen.insert($0.endpointKey).inserted }
    }

    init() {
        calls = JettyStore.shared.calls()
        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: JettyNotification.recordsDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.calls = JettyStore.shared.calls()
        })
        observers.append(center.addObserver(
            forName: JettyNotification.gateDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.gateTick += 1
        })
        observers.append(center.addObserver(
            forName: JettyNotification.modifiersDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.modifierTick += 1
        })
    }

    deinit {
        let center = NotificationCenter.default
        observers.forEach(center.removeObserver)
    }

    func history(for endpointKey: String) -> [JettyRecord] {
        calls.filter { $0.endpointKey == endpointKey }
    }

    func deleteCall(id: UUID) {
        JettyStore.shared.delete(id: id)
    }

    func clearHistory(for endpointKey: String) {
        JettyStore.shared.clearHistory(for: endpointKey)
    }

    func isAllowed(_ endpoint: String) -> Bool {
        !JettyGate.shared.isBlocked(endpoint)
    }

    func setAllowed(_ allowed: Bool, endpoint: String) {
        JettyGate.shared.setBlocked(!allowed, endpoint: endpoint)
    }

    func requestOverrideEnabled(_ endpoint: String) -> Bool {
        JettyModifiers.shared.requestOverride(for: endpoint)?.enabled == true
    }

    func responseOverrideEnabled(_ endpoint: String) -> Bool {
        JettyModifiers.shared.responseOverride(for: endpoint)?.delivers == true
    }

    func responseModifierDetail(_ endpoint: String) -> String {
        guard let override = JettyModifiers.shared.responseOverride(for: endpoint), override.delivers else {
            return "Off"
        }
        let values = override.scopedValues
        guard !values.isEmpty else { return "On" }
        return "On · " + values.joined(separator: ", ")
    }

    func activeModifierLabel(_ endpoint: String) -> String? {
        if responseOverrideEnabled(endpoint) {
            return "Mock"
        }
        if requestOverrideEnabled(endpoint) {
            return "Edited"
        }
        return nil
    }
}
