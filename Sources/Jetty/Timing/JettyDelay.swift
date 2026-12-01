//
//  JettyDelay.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

/// How much a response is slowed. The percent is speed removed, so 80% slower is the strongest.

enum JettySlowdown: Int, Codable, CaseIterable, Equatable {
    case off = 0
    case twenty = 20
    case fifty = 50
    case eighty = 80

    var title: String {
        switch self {
        case .off:
            return JettyStrings.Common.off
        case .twenty, .fifty, .eighty:
            return JettyStrings.Delay.slower(rawValue)
        }
    }

    var chipTitle: String {
        self == .off ? JettyStrings.Common.off : JettyStrings.Delay.percent(rawValue)
    }

    /// Delivery rate. `nil` leaves the body at full speed.
    var bytesPerSecond: Double? {
        switch self {
        case .off:
            return nil
        case .twenty:
            return 40_000
        case .fifty:
            return 25_000
        case .eighty:
            return 10_000
        }
    }
}

/// Per-endpoint wait, timeout, and slowdown. An inactive value changes nothing.

struct JettyDelay: Codable, Equatable {
    var startEnabled = false
    var startSeconds = 2
    var timeoutEnabled = false
    var timeoutSeconds = 10
    var slowdown: JettySlowdown = .off

    var isActive: Bool {
        startEnabled || timeoutEnabled || slowdown != .off
    }

    var summary: String {
        guard isActive else { return JettyStrings.Common.off }
        var parts: [String] = []
        if startEnabled {
            parts.append(JettyStrings.Delay.late(startSeconds))
        }
        if timeoutEnabled {
            parts.append(JettyStrings.Delay.timesOut(timeoutSeconds))
        }
        if slowdown != .off {
            parts.append(slowdown.title)
        }
        return parts.joined(separator: JettyStrings.Common.shortSeparator)
    }

    mutating func clamp() {
        startSeconds = startSeconds.clamped(to: JettyLimits.startSeconds)
        timeoutSeconds = timeoutSeconds.clamped(to: JettyLimits.timeoutSeconds)
    }

    /// Seconds still left before the call should be sent. `0` means send now.
    func startRemaining(since start: Date, now: Date = Date()) -> TimeInterval {
        guard startEnabled else { return 0 }
        return max(0, TimeInterval(startSeconds) - now.timeIntervalSince(start))
    }

    /// Seconds still left before the call should fail. `nil` when timeout is off.
    func timeoutRemaining(since start: Date, now: Date = Date()) -> TimeInterval? {
        guard timeoutEnabled else { return nil }
        return TimeInterval(timeoutSeconds) - now.timeIntervalSince(start)
    }
}

/// Turns a body size into the pause before that piece is delivered.

struct JettyPacer {
    let bytesPerSecond: Double?

    func interval(for bytes: Int) -> TimeInterval {
        guard let bytesPerSecond, bytesPerSecond > 0, bytes > 0 else { return 0 }
        return Double(bytes) / bytesPerSecond
    }
}

enum JettyBodySlice {
    static func pieces(of data: Data) -> [Data] {
        guard !data.isEmpty else { return [] }
        var pieces: [Data] = []
        var offset = 0
        while offset < data.count {
            let end = min(offset + JettyLimits.chunkSize, data.count)
            pieces.append(data.subdata(in: offset ..< end))
            offset = end
        }
        return pieces
    }
}
