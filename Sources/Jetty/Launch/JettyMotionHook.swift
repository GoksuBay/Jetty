//
//  JettyMotionHook.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import ObjectiveC
import UIKit

enum JettyMotionHook {
    private static let lock = JettyLock()
    private static var didInstall = false
    /// Calls the real `motionEnded` with that selector. Forwarding `_cmd` makes UIKit
    /// send `jetty_motionEnded` to the window scene, which does not implement it.
    private static var originalMotionEnded: MotionEnded?

    private typealias MotionEnded = @convention(c) (AnyObject, Selector, UIEvent.EventSubtype, UIEvent?) -> Void

    static func install() {
        lock.withLock {
            installLocked()
        }
    }

    private static func installLocked() {
        guard !didInstall else { return }

        let windowClass: AnyClass = UIWindow.self
        let original = #selector(UIResponder.motionEnded(_:with:))
        let swizzled = #selector(UIWindow.jetty_motionEnded(_:with:))
        guard
            let originalMethod = class_getInstanceMethod(windowClass, original),
            let swizzledMethod = class_getInstanceMethod(windowClass, swizzled)
        else {
            return
        }

        originalMotionEnded = unsafeBitCast(method_getImplementation(originalMethod), to: MotionEnded.self)
        let didAdd = class_addMethod(
            windowClass,
            original,
            method_getImplementation(swizzledMethod),
            method_getTypeEncoding(swizzledMethod)
        )
        if !didAdd {
            method_exchangeImplementations(originalMethod, swizzledMethod)
        }
        didInstall = true
    }

    static func forward(_ window: UIWindow, motion: UIEvent.EventSubtype, event: UIEvent?) {
        originalMotionEnded?(window, #selector(UIResponder.motionEnded(_:with:)), motion, event)
    }
}

extension UIWindow {
    @objc func jetty_motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        JettyMotionHook.forward(self, motion: motion, event: event)
        guard motion == .motionShake else { return }
        guard JettyRuntime.shared.isRunning else { return }
        guard JettyLaunchStore.shared.options.shakeEnabled else { return }
        JettyPresenter.open()
    }
}
