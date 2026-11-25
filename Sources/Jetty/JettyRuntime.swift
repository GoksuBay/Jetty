//
//  JettyRuntime.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Combine
import Foundation
import UIKit

final class JettyRuntime {
    static let shared = JettyRuntime()

    private let lock = NSLock()
    private var running = false
    private var indicator: JettyIndicator?
    private var sceneCancellable: AnyCancellable?
    private var launchCancellable: AnyCancellable?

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
            self.sceneCancellable = nil
            self.launchCancellable = nil
            JettyTapMonitor.shared.apply(enabled: false, count: 3)
            JettyPresenter.reset()
            self.indicator?.hide()
            self.indicator = nil
        }
    }

    private func observeLaunchIfNeeded() {
        guard launchCancellable == nil else { return }
        launchCancellable = JettyLaunchStore.shared.changes
            .sink { [weak self] _ in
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
        guard sceneCancellable == nil else { return }
        sceneCancellable = NotificationCenter.default
            .publisher(for: UIScene.didActivateNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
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
