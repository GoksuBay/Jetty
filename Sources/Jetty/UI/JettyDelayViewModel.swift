//
//  JettyDelayViewModel.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Combine
import Foundation

final class JettyDelayViewModel: ObservableObject {
    let record: JettyRecord
    @Published private(set) var delay: JettyDelay

    // MARK: - Initialization
    init(route: JettyDelayViewContracts.Route) {
        record = route.record
        delay = JettyDelays.shared.setting(for: route.record.endpointKey) ?? JettyDelay()
    }

    func update(_ change: (inout JettyDelay) -> Void) {
        var next = delay
        change(&next)
        next.clamp()
        delay = next
        JettyDelays.shared.set(next, for: record.endpointKey)
    }
}
