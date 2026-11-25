//
//  Jetty.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

public enum JettyNotification {
    public static let recordsDidChange = Notification.Name("jetty.recordsDidChange")
    public static let liveDidChange = Notification.Name("jetty.liveDidChange")
    public static let gateDidChange = Notification.Name("jetty.gateDidChange")
    public static let modifiersDidChange = Notification.Name("jetty.modifiersDidChange")
    public static let launchDidChange = Notification.Name("jetty.launchDidChange")
}

/// Captures URLSession traffic, stores it in UserDefaults, and shows a floating control.
///
/// Call `start()` once, before the first `URLSession` or Moya provider is created.
/// Each recorded request has its own switch, on by default. Turning one off skips
/// later calls to that URL and fails them with `URLError.notConnectedToInternet`.
/// A request modifier replaces the next call. A response modifier returns the saved
/// status, headers, and body instead of contacting the server.
public enum Jetty {
    /// Installs request capture and shows the floating control.
    /// Path patterns such as `loadsheet/signed/{flightId}`. A `{name}` piece matches any one segment.
    public static func registerRoutes(_ templates: [String]) {
        JettyRoutes.shared.register(templates)
    }

    /// Starts capture. `launch` is used only when Setup has not saved a choice yet.
    /// A value already in UserDefaults stays in effect.
    public static func start(launch: JettyLaunchOptions = .default) {
        JettyLaunchStore.shared.applyInitial(launch)
        JettySessionHook.install()
        JettyRuntime.shared.start()
    }

    /// Hides the control and lets traffic pass through without recording or blocking.
    public static func stop() {
        JettyRuntime.shared.stop()
    }

    public static var isRunning: Bool {
        JettyRuntime.shared.isRunning
    }

    public static func clear() {
        JettyStore.shared.clear()
        JettyGate.shared.clear()
        JettyModifiers.shared.clear()
    }
}
