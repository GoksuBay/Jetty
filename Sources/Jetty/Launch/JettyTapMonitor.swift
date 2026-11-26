//
//  JettyTapMonitor.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import UIKit

final class JettyTapMonitor: NSObject, UIGestureRecognizerDelegate {
    static let shared = JettyTapMonitor()

    private var count = 3

    func apply(enabled: Bool, count: Int) {
        DispatchQueue.main.async {
            self.count = min(10, max(2, count))
            self.removeRecognizers()
            guard enabled, JettyRuntime.shared.isRunning else { return }
            for window in self.appWindows() {
                let tap = JettyTapRecognizer(target: self, action: #selector(self.tapped))
                tap.numberOfTapsRequired = self.count
                tap.cancelsTouchesInView = false
                tap.delaysTouchesBegan = false
                tap.delaysTouchesEnded = false
                tap.delegate = self
                window.addGestureRecognizer(tap)
            }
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
        for window in appWindows() + overlayWindows() {
            for recognizer in window.gestureRecognizers ?? [] where recognizer is JettyTapRecognizer {
                window.removeGestureRecognizer(recognizer)
            }
        }
    }

    private func appWindows() -> [UIWindow] {
        windows().filter { !($0 is JettyPassThroughWindow) }
    }

    private func overlayWindows() -> [UIWindow] {
        windows().filter { $0 is JettyPassThroughWindow }
    }

    private func windows() -> [UIWindow] {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
    }
}

private final class JettyTapRecognizer: UITapGestureRecognizer {}
