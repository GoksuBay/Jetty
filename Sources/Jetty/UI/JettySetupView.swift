//
//  JettySetupView.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI

struct JettySetupRoute: Hashable {}

struct JettySetupView: View {
    @EnvironmentObject private var toast: JettyToastCenter
    @State private var settings: JettyLaunchOptions

    init() {
        _settings = State(initialValue: JettyLaunchStore.shared.options)
    }

    var body: some View {
        List {
            Section {
                Toggle("Shake", isOn: binding(\.shakeEnabled))
                Toggle("Tap the screen", isOn: binding(\.tapEnabled))
                if settings.tapEnabled {
                    Stepper(value: tapCount, in: 2 ... 10) {
                        Text("\(settings.tapCount) taps")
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
        .navigationTitle("Setup")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func binding(_ keyPath: WritableKeyPath<JettyLaunchOptions, Bool>) -> Binding<Bool> {
        Binding(
            get: { settings[keyPath: keyPath] },
            set: { isOn in
                var next = settings
                next[keyPath: keyPath] = isOn
                commit(next)
            }
        )
    }

    private var tapCount: Binding<Int> {
        Binding(
            get: { settings.tapCount },
            set: { count in
                var next = settings
                next.tapCount = count
                commit(next)
            }
        )
    }

    private func commit(_ next: JettyLaunchOptions) {
        var next = next
        next.clamp()
        guard next.hasTrigger else {
            toast.show("Keep at least one way to open Jetty.")
            return
        }
        settings = next
        JettyLaunchStore.shared.save(next)
    }
}
