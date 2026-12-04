//
//  JettyDefaultsKey.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

/// Every `UserDefaults` key Jetty writes. Changing a raw value drops what users already saved.
enum JettyDefaultsKey: String {
    case records = "jetty.records"
    case blockedEndpoints = "jetty.blockedEndpoints"
    case parameterLocks = "jetty.parameterLocks"
    case requestOverrides = "jetty.requestOverrides"
    case responseOverrides = "jetty.responseOverrides"
    case delays = "jetty.delays"
    case launch = "jetty.launch"
    case indicatorX = "jetty.indicator.x"
    case indicatorY = "jetty.indicator.y"
}
