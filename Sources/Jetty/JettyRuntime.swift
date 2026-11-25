//
//  JettyRuntime.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation
import UIKit

final class JettyRuntime {
    static let shared = JettyRuntime()

    private let lock = NSLock()
    private var running = false
    private var indicator: JettyIndicator?
    private var sceneObserver: NSObjectProtocol?
    private var launchObserver: NSObjectProtocol?

    private init() {}

    var isRunning: Bool {
        lock.lock()
        defer { lock.unlock() }
        return running
    }

    func start() {
        lock.lock()
        running = true
        lock.unlock()

        DispatchQueue.main.async { [weak self] in
            self?.observeScenesIfNeeded()
            self?.observeLaunchIfNeeded()
            self?.applyLaunch()
        }
    }

    func stop() {
        lock.lock()
        running = false
        lock.unlock()

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if let sceneObserver = self.sceneObserver {
                NotificationCenter.default.removeObserver(sceneObserver)
                self.sceneObserver = nil
            }
            if let launchObserver = self.launchObserver {
                NotificationCenter.default.removeObserver(launchObserver)
                self.launchObserver = nil
            }
            JettyTapMonitor.shared.apply(enabled: false, count: 3)
            JettyPresenter.reset()
            self.indicator?.hide()
            self.indicator = nil
        }
    }

    private func observeLaunchIfNeeded() {
        guard launchObserver == nil else { return }
        launchObserver = NotificationCenter.default.addObserver(
            forName: JettyNotification.launchDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.applyLaunch()
        }
    }

    private func applyLaunch() {
        guard isRunning else { return }
        let options = JettyLaunchStore.shared.options
        if options.buttonEnabled {
            attachIndicator()
        } else {
            indicator?.hide()
            indicator = nil
        }
        JettyMotionHook.install()
        JettyTapMonitor.shared.apply(enabled: options.tapEnabled, count: options.tapCount)
    }

    private func observeScenesIfNeeded() {
        guard sceneObserver == nil else { return }
        sceneObserver = NotificationCenter.default.addObserver(
            forName: UIScene.didActivateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.applyLaunch()
        }
    }

    private func attachIndicator() {
        guard isRunning else { return }
        if indicator?.isVisible == true { return }
        guard let scene = foregroundScene() else { return }
        let indicator = JettyIndicator(scene: scene)
        indicator.show()
        self.indicator = indicator
    }

    private func foregroundScene() -> UIWindowScene? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
    }
}
