//
//  JettyTestSupport.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation
@testable import Jetty

enum JettyTestSupport {

    struct IsolatedDefaults {
        let defaults: UserDefaults
        let name: String

        func reset() {
            defaults.removePersistentDomain(forName: name)
        }
    }

    static func isolatedDefaults() -> IsolatedDefaults {
        let name = "JettyTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return IsolatedDefaults(defaults: defaults, name: name)
    }

    static func record(
        id: UUID = UUID(),
        date: Date = Date(),
        method: String = "GET",
        url: String = "https://example.com/file",
        requestHeaders: [String: String] = [:],
        requestBody: String? = nil,
        statusCode: Int? = nil,
        responseHeaders: [String: String] = [:],
        responseBody: String? = nil,
        errorDescription: String? = nil,
        duration: TimeInterval = 0.2,
        blocked: Bool = false,
        sourceEndpointKey: String? = nil,
        requestModified: Bool = false,
        responseModified: Bool = false,
        urlErrorCode: Int? = nil
    ) -> JettyRecord {
        JettyRecord(
            id: id,
            date: date,
            method: method,
            url: url,
            requestHeaders: requestHeaders,
            requestBody: requestBody,
            statusCode: statusCode,
            responseHeaders: responseHeaders,
            responseBody: responseBody,
            errorDescription: errorDescription,
            duration: duration,
            blocked: blocked,
            sourceEndpointKey: sourceEndpointKey,
            requestModified: requestModified,
            responseModified: responseModified,
            urlErrorCode: urlErrorCode
        )
    }
}
