//
//  JettyLimits.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

enum JettyLimits {
    /// Newest calls kept in UserDefaults. Older ones are dropped.
    static let maxRecords = 50

    /// Calls kept for one endpoint. The list still shows that endpoint once.
    static let maxHistoryPerEndpoint = 20

    /// Taps needed to open Jetty.
    static let tapCount = 2 ... 10

    static let startSeconds = 1 ... 30

    static let timeoutSeconds = 1 ... 60

    /// Bytes read from a body stream, or delivered while slowed, at a time.
    static let chunkSize = 8_192
}
