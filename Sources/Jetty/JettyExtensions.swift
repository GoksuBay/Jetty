//
//  JettyExtensions.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import UIKit

extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// `id` for a `{id}` path piece. `nil` for anything else.
    var placeholderName: String? {
        guard hasPrefix("{"), hasSuffix("}"), count > 2 else { return nil }
        return String(dropFirst().dropLast())
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}

extension UIApplication {
    var windowScenes: [UIWindowScene] {
        connectedScenes.compactMap { $0 as? UIWindowScene }
    }

    var foregroundScene: UIWindowScene? {
        windowScenes.first { $0.activationState == .foregroundActive } ?? windowScenes.first
    }
}
