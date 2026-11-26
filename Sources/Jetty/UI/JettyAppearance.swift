//
//  JettyAppearance.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI

enum JettyAppearance {
    static func methodColor(for method: String) -> Color {
        switch method.uppercased() {
        case "GET":
            .green
        case "POST":
            .blue
        case "PUT":
            .orange
        case "PATCH":
            .purple
        case "DELETE":
            .red
        default:
            .gray
        }
    }

    static func statusColor(for record: JettyRecord) -> Color {
        if record.urlErrorCode == URLError.Code.cancelled.rawValue {
            return .secondary
        }
        if record.blocked || record.urlErrorCode == URLError.Code.timedOut.rawValue {
            return .orange
        }
        if let code = record.statusCode {
            if (200 ..< 300).contains(code) {
                return .green
            }
            if code >= 400 {
                return .red
            }
            return .blue
        }
        if record.errorDescription != nil {
            return .red
        }
        return .secondary
    }

    /// Under 500 ms is gray, under 2 s is orange, and anything longer is red.
    static func durationColor(for duration: TimeInterval) -> Color {
        if duration < 0.5 {
            return .gray
        }
        if duration < 2 {
            return .orange
        }
        return .red
    }
}

final class JettyToastCenter: ObservableObject {
    @Published var message: String?

    private var hideWork: DispatchWorkItem?

    func show(_ text: String) {
        message = text
        hideWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.message = nil
        }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.25, execute: work)
    }
}
