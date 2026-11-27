//
//  JettyTraffic.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

/// What should happen to one call before anything is sent.

struct JettyTrafficPlan {
    let endpoint: String
    let request: URLRequest
    let requestModified: Bool
    let responseModified: Bool
    let timing: JettyDelay?
    let step: Step

    enum Step {
        case blocked
        case mock(HTTPURLResponse, Data)
        case send(URLRequest)
    }
}

enum JettyTraffic {
    static func plan(for prepared: URLRequest) -> JettyTrafficPlan {
        let endpoint = JettyEndpoint.key(method: prepared.httpMethod ?? "GET", url: prepared.url)
        if JettyGate.shared.isBlocked(endpoint) {
            return JettyTrafficPlan(
                endpoint: endpoint,
                request: prepared,
                requestModified: false,
                responseModified: false,
                timing: nil,
                step: .blocked
            )
        }

        var outbound = prepared
        var requestModified = false
        if let override = JettyModifiers.shared.requestOverride(for: endpoint), override.enabled {
            outbound = JettyOverrideApplier.request(override, onto: prepared)
            requestModified = true
        }

        let timing = JettyDelays.shared.setting(for: endpoint).flatMap { $0.isActive ? $0 : nil }

        if let override = JettyModifiers.shared.responseOverride(for: endpoint),
           override.matches(url: prepared.url),
           let url = prepared.url ?? outbound.url,
           let mocked = JettyOverrideApplier.response(override, url: url) {
            return JettyTrafficPlan(
                endpoint: endpoint,
                request: outbound,
                requestModified: requestModified,
                responseModified: true,
                timing: timing,
                step: .mock(mocked.0, mocked.1)
            )
        }

        return JettyTrafficPlan(
            endpoint: endpoint,
            request: outbound,
            requestModified: requestModified,
            responseModified: false,
            timing: timing,
            step: .send(outbound)
        )
    }
}
