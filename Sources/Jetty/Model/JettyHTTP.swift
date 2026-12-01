//
//  JettyHTTP.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

enum JettyHTTPMethod: String, CaseIterable {
    case get = "GET"
    case post = "POST"
    case put = "PUT"
    case patch = "PATCH"
    case delete = "DELETE"
}

enum JettyHTTP {
    static let defaultMethod = JettyHTTPMethod.get.rawValue
    static let version = "HTTP/1.1"
    static let defaultStatusCode = 200
    static let validStatusCodes = 100 ... 599
    static let successStatusCodes = 200 ..< 300
    static let errorStatusCodes = 400...
    /// Used when the request does not set its own timeout.
    static let defaultTimeout: TimeInterval = 60
    /// Shortest timeout handed to the forwarding session.
    static let minimumTimeout: TimeInterval = 0.2

    enum Header {
        static let contentType = "Content-Type"
        static let contentLength = "Content-Length"
        static let json = "application/json"
    }

    private static let schemes: Set<String> = ["http", "https"]

    static func supports(_ url: URL?) -> Bool {
        guard let scheme = url?.scheme?.lowercased() else { return false }
        return schemes.contains(scheme)
    }

    /// `URLError` code of a failure. `nil` for any other error.
    static func urlErrorCode(_ error: Error?) -> Int? {
        guard let error else { return nil }
        if let urlError = error as? URLError {
            return urlError.code.rawValue
        }
        let bridged = error as NSError
        guard bridged.domain == NSURLErrorDomain else { return nil }
        return bridged.code
    }
}
