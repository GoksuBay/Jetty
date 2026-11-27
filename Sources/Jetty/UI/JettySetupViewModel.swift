//
//  JettySetupViewModel.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Combine
import Foundation

final class JettySetupViewModel: ObservableObject {
    @Published private(set) var settings: JettyLaunchOptions

    // MARK: - Initialization
    init(settings: JettyLaunchOptions = JettyLaunchStore.shared.options) {
        self.settings = settings
    }

    /// Applies a launch change. Returns a message when every trigger would be off.
    func apply(_ change: (inout JettyLaunchOptions) -> Void) -> String? {
        var next = settings
        change(&next)
        next.clamp()
        guard next.hasTrigger else {
            return JettyStrings.Setup.keepOne
        }
        settings = next
        JettyLaunchStore.shared.save(next)
        return nil
    }
}
