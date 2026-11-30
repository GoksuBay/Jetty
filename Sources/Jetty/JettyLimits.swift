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
}
