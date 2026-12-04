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
        let endpoint = JettyEndpoint.key(method: prepared.httpMethod ?? JettyHTTP.defaultMethod, url: prepared.url)
        // Engel, kilitli parametreye uymayan çağrıyı geçirir.
        let blocked = JettyGate.shared.isBlocked(endpoint)
            && JettyParameterLocks.shared.covers(endpoint: endpoint, url: prepared.url)
        guard !blocked else {
            return JettyTrafficPlan(
                endpoint: endpoint,
                request: prepared,
                requestModified: false,
                responseModified: false,
                timing: nil,
                step: .blocked
            )
        }

        let requestOverride = JettyModifiers.shared.requestOverride(for: endpoint).flatMap { $0.enabled ? $0 : nil }
        let outbound = requestOverride.map { JettyOverrideApplier.request($0, onto: prepared) } ?? prepared
        let mock = mockedResponse(for: endpoint, prepared: prepared, outbound: outbound)
        return JettyTrafficPlan(
            endpoint: endpoint,
            request: outbound,
            requestModified: requestOverride != nil,
            responseModified: mock != nil,
            timing: JettyDelays.shared.activeSetting(for: endpoint),
            step: mock.map { .mock($0.0, $0.1) } ?? .send(outbound)
        )
    }

    // MARK: - Private
    private static func mockedResponse(
        for endpoint: String,
        prepared: URLRequest,
        outbound: URLRequest
    ) -> (HTTPURLResponse, Data)? {
        guard let override = JettyModifiers.shared.responseOverride(for: endpoint),
              override.delivers,
              JettyParameterLocks.shared.covers(endpoint: endpoint, url: prepared.url),
              let url = prepared.url ?? outbound.url else {
            return nil
        }
        return JettyOverrideApplier.response(override, url: url)
    }
}
