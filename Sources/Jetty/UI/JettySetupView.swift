//
//  JettySetupView.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI

struct JettySetupRoute: Hashable {}

struct JettySetupView: View {
    @StateObject private var viewModel = JettySetupViewModel()
    @EnvironmentObject private var toast: JettyToastCenter

    var body: some View {
        List {
            Section {
                Toggle("Shake", isOn: binding(\.shakeEnabled))
                Toggle("Tap the screen", isOn: binding(\.tapEnabled))
                if viewModel.settings.tapEnabled {
                    Stepper(value: tapCount, in: 2 ... 10) {
                        Text("\(viewModel.settings.tapCount) taps")
                    }
                }
                Toggle("Floating button", isOn: binding(\.buttonEnabled))
            } header: {
                Text("Open Jetty")
            } footer: {
                Text("Use one or more. At least one stays on, so the screen can still be opened.")
            }
        }
        .tint(.green)
        .jettyScreen()
        .navigationTitle("Setup")
        .navigationBarTitleDisplayMode(.inline)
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
