//
//  JettySetupView.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI

struct JettySetupView: View {
    @StateObject private var viewModel = JettySetupViewModel()
    @EnvironmentObject private var toast: JettyToastCenter

    // MARK: - Body

    var body: some View {
        List {
            Section {
                Toggle(JettyStrings.Setup.shake, isOn: binding(\.shakeEnabled))
                Toggle(JettyStrings.Setup.tap, isOn: binding(\.tapEnabled))
                if viewModel.settings.tapEnabled {
                    Stepper(value: binding(\.tapCount), in: JettyLimits.tapCount) {
                        Text(JettyStrings.Setup.taps(viewModel.settings.tapCount))
                    }
                }
                Toggle(JettyStrings.Setup.floatingButton, isOn: binding(\.buttonEnabled))
            } header: {
                Text(JettyStrings.Setup.section)
            } footer: {
                Text(JettyStrings.Setup.footer)
            }
        }
        .tint(.green)
        .jettyScreen()
        .jettyNavigationTitle(JettyStrings.Setup.title)
    }

    // MARK: - Private
    private func binding<Value>(_ keyPath: WritableKeyPath<JettyLaunchOptions, Value>) -> Binding<Value> {
        Binding(
            get: { viewModel.settings[keyPath: keyPath] },
            set: { value in
                if let message = viewModel.apply({ $0[keyPath: keyPath] = value }) {
                    toast.show(message, style: .warning)
                }
            }
        )
    }
}
