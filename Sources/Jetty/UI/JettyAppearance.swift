//
//  JettyAppearance.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI

enum JettyAppearance {
    private static let codeFontSize: CGFloat = 13
    private static let slowDuration: TimeInterval = 0.5
    private static let verySlowDuration: TimeInterval = 2

    static let codeFont = Font.system(size: codeFontSize, design: .monospaced)
    static let codeUIFont = UIFont.monospacedSystemFont(ofSize: codeFontSize, weight: .regular)
    /// Status color of a call that has not finished.
    static let liveColor = Color.blue

    static func methodColor(for method: String) -> Color {
        switch JettyHTTPMethod(rawValue: method.uppercased()) {
        case .get: .green
        case .post: .blue
        case .put: .orange
        case .patch: .purple
        case .delete: .red
        case nil: .gray
        }
    }

    static func statusColor(for record: JettyRecord) -> Color {
        switch record.outcome {
        case .cancelled, .pending:
            .secondary
        case .blocked, .timedOut:
            .orange
        case .failed:
            .red
        case let .status(code):
            if JettyHTTP.successStatusCodes.contains(code) {
                .green
            } else if JettyHTTP.errorStatusCodes.contains(code) {
                .red
            } else {
                .blue
            }
        }
    }

    static func markColor(for mark: JettyModification) -> Color {
        switch mark {
        case .none: .secondary
        case .edited: .orange
        case .mock: .purple
        }
    }

    /// Under 500 ms is gray, under 2 s is orange, and anything longer is red.
    static func durationColor(for duration: TimeInterval) -> Color {
        if duration < slowDuration {
            return .gray
        }
        if duration < verySlowDuration {
            return .orange
        }
        return .red
    }
}

struct JettyToast: Equatable {
    enum Style {
        case success
        case warning
    }

    let text: String
    let style: Style
}

final class JettyToastCenter: ObservableObject {
    @Published var message: JettyToast?

    private let visibleDuration: TimeInterval = 1.25
    private let warningDuration: TimeInterval = 2.5
    private var hideWork: DispatchWorkItem?

    func show(_ text: String, style: JettyToast.Style = .success) {
        message = JettyToast(text: text, style: style)
        hideWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.message = nil
        }
        hideWork = work
        let duration = style == .warning ? warningDuration : visibleDuration
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
    }
}
