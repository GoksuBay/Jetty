//
//  JettyTapMonitor.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import UIKit

final class JettyTapMonitor: NSObject, UIGestureRecognizerDelegate {
    static let shared = JettyTapMonitor()

    func apply(enabled: Bool, count: Int) {
        DispatchQueue.main.async {
            self.removeRecognizers()
            guard enabled, JettyRuntime.shared.isRunning else { return }
            for window in self.windows() where !(window is JettyPassThroughWindow) {
                let tap = JettyTapRecognizer(target: self, action: #selector(self.tapped))
                tap.numberOfTapsRequired = count.clamped(to: JettyLimits.tapCount)
                tap.cancelsTouchesInView = false
                tap.delaysTouchesBegan = false
                tap.delaysTouchesEnded = false
                tap.delegate = self
                window.addGestureRecognizer(tap)
            }
        }
    }

    func disable() {
        DispatchQueue.main.async {
            self.removeRecognizers()
        }
    }

    func gestureRecognizer(
        _: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith _: UIGestureRecognizer
    ) -> Bool {
        true
    }

    func gestureRecognizer(_: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        var responder: UIResponder? = touch.view
        while let current = responder {
            if current is JettyHostController { return false }
            responder = current.next
        }
        return true
    }

    // MARK: - Private
    @objc private func tapped() {
        JettyPresenter.open()
    }

    private func removeRecognizers() {
        for window in windows() {
            for recognizer in window.gestureRecognizers ?? [] where recognizer is JettyTapRecognizer {
                window.removeGestureRecognizer(recognizer)
            }
        }
    }

    private func windows() -> [UIWindow] {
        UIApplication.shared.windowScenes.flatMap(\.windows)
    }
}

private final class JettyTapRecognizer: UITapGestureRecognizer {}
