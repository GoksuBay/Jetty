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
                    Stepper(value: tapCount, in: 2 ... 10) {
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

    private func binding(_ keyPath: WritableKeyPath<JettyLaunchOptions, Bool>) -> Binding<Bool> {
        Binding(
            get: { viewModel.settings[keyPath: keyPath] },
            set: { isOn in
                commit { $0[keyPath: keyPath] = isOn }
            }
        )
    }

    private var tapCount: Binding<Int> {
        Binding(
            get: { viewModel.settings.tapCount },
            set: { count in
                commit { $0.tapCount = count }
            }
        )
    }

    private func commit(_ change: (inout JettyLaunchOptions) -> Void) {
        if let message = viewModel.apply(change) {
            toast.show(message)
        }
    }
}
