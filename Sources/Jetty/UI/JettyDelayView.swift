//
//  JettyDelayView.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI

struct JettyDelayView: View {
    @ObservedObject var model: JettyInspectorModel
    @StateObject private var viewModel: JettyDelayViewModel

    // MARK: - Initialization
    init(route: JettyDelayViewContracts.Route, model: JettyInspectorModel) {
        self.model = model
        _viewModel = StateObject(wrappedValue: JettyDelayViewModel(route: route))
    }

    // MARK: - Body

    var body: some View {
        List {
            if !model.isAllowed(viewModel.record.endpointKey) {
                Section {
                    JettyBlockedNote(text: JettyStrings.Delay.blocked) {
                        model.setAllowed(true, endpoint: viewModel.record.endpointKey)
                    }
                }
            }
            Section {
                Toggle(JettyStrings.Delay.startLate, isOn: binding(\.startEnabled))
                if viewModel.delay.startEnabled {
                    Stepper(value: binding(\.startSeconds), in: JettyLimits.startSeconds) {
                        Text(JettyStrings.Delay.seconds(viewModel.delay.startSeconds))
                    }
                }
            } footer: {
                Text(JettyStrings.Delay.startNote)
            }
            Section {
                Toggle(JettyStrings.Delay.timeout, isOn: binding(\.timeoutEnabled))
                if viewModel.delay.timeoutEnabled {
                    Stepper(value: binding(\.timeoutSeconds), in: JettyLimits.timeoutSeconds) {
                        Text(JettyStrings.Delay.seconds(viewModel.delay.timeoutSeconds))
                    }
                }
            } footer: {
                Text(JettyStrings.Delay.timeoutNote)
            }
            Section {
                JettyChipRow(
                    titles: JettySlowdown.allCases.map(\.chipTitle),
                    selected: viewModel.delay.slowdown.chipTitle
                ) { title in
                    guard let choice = JettySlowdown.allCases.first(where: { $0.chipTitle == title }) else { return }
                    viewModel.update { $0.slowdown = choice }
                }
                .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
            } header: {
                Text(JettyStrings.Delay.slowDown)
            } footer: {
                Text(JettyStrings.Delay.slowNote)
            }
        }
        .tint(.green)
        .jettyScreen()
        .jettyNavigationTitle(JettyStrings.Delay.title)
    }

    // MARK: - Private
    private func binding<Value>(_ keyPath: WritableKeyPath<JettyDelay, Value>) -> Binding<Value> {
        Binding(
            get: { viewModel.delay[keyPath: keyPath] },
            set: { value in
                viewModel.update { $0[keyPath: keyPath] = value }
            }
        )
    }
}
