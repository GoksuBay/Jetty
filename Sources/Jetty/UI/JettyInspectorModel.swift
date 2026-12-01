//
//  JettyInspectorModel.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Combine
import Foundation
import SwiftUI

struct JettyModifierState: Equatable {
    var requestEnabled = false
    var responseDelivers = false
    var scopedValues: [String] = []

    var mark: JettyModification {
        JettyModification(requestEdited: requestEnabled, responseMocked: responseDelivers)
    }

    var responseDetail: String {
        guard responseDelivers else { return JettyStrings.Common.off }
        guard !scopedValues.isEmpty else { return JettyStrings.Common.on }
        return JettyStrings.Common.onScoped(scopedValues)
    }
}

final class JettyInspectorModel: ObservableObject {
    @Published private(set) var calls: [JettyRecord] = []
    @Published private(set) var live: [JettyLiveCall] = []
    @Published private(set) var blockedEndpoints: Set<String> = []
    @Published private(set) var modifiers: [String: JettyModifierState] = [:]
    @Published private(set) var delays: [String: JettyDelay] = [:]

    private var cancellables = Set<AnyCancellable>()

    var records: [JettyRecord] {
        calls.uniqueByEndpoint()
    }

    // MARK: - Initialization
    init() {
        calls = JettyStore.shared.calls()
        live = JettyLive.shared.current()
        blockedEndpoints = JettyGate.shared.endpoints()
        modifiers = Self.currentModifiers()
        delays = JettyDelays.shared.all()
        observe()
    }

    // MARK: - Observation

    private func observe() {
        refresh(on: JettyStore.shared.changes) { model in
            model.calls = JettyStore.shared.calls()
            model.live = JettyLive.shared.current()
        }
        refresh(on: JettyLive.shared.changes) { $0.live = JettyLive.shared.current() }
        refresh(on: JettyGate.shared.changes) { $0.blockedEndpoints = JettyGate.shared.endpoints() }
        refresh(on: JettyModifiers.shared.changes) { $0.modifiers = Self.currentModifiers() }
        refresh(on: JettyDelays.shared.changes) { $0.delays = JettyDelays.shared.all() }
    }

    private func refresh(on signal: JettySignal, _ update: @escaping (JettyInspectorModel) -> Void) {
        signal
            .sink { [weak self] _ in
                guard let self else { return }
                update(self)
            }
            .store(in: &cancellables)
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
        !blockedEndpoints.contains(endpoint)
    }

    func setAllowed(_ allowed: Bool, endpoint: String) {
        JettyGate.shared.setBlocked(!allowed, endpoint: endpoint)
    }

    func modifierState(for endpoint: String) -> JettyModifierState {
        modifiers[endpoint] ?? JettyModifierState()
    }

    func delay(for endpoint: String) -> JettyDelay {
        delays[endpoint] ?? JettyDelay()
    }

    func allowedBinding(for endpoint: String) -> Binding<Bool> {
        Binding(
            get: { self.isAllowed(endpoint) },
            set: { self.setAllowed($0, endpoint: endpoint) }
        )
    }

    // MARK: - Private
    private static func currentModifiers() -> [String: JettyModifierState] {
        let requests = JettyModifiers.shared.requests()
        let responses = JettyModifiers.shared.responses()
        var states: [String: JettyModifierState] = [:]
        for endpoint in Set(requests.keys).union(responses.keys) {
            states[endpoint] = JettyModifierState(
                requestEnabled: requests[endpoint]?.enabled == true,
                responseDelivers: responses[endpoint]?.delivers == true,
                scopedValues: responses[endpoint]?.scopedValues ?? []
            )
        }
        return states
    }
}
