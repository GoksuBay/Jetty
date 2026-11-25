//
//  JettySessionHook.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation
import ObjectiveC

enum JettySessionHook {
    private static let lock = JettyLock()
    private(set) static var didInstall = false
    private static var originalGetter: (@convention(c) (AnyObject, Selector) -> NSArray?)?

    /// Injects `JettyURLProtocol` into every non-background session created after this call.
    static func install() {
        lock.withLock {
            installLocked()
        }
    }

    private static func installLocked() {
        guard !didInstall else { return }

        let configurationClass: AnyClass = URLSessionConfiguration.self
        let original = #selector(getter: URLSessionConfiguration.protocolClasses)
        let swizzled = #selector(getter: URLSessionConfiguration.jetty_protocolClasses)
        guard
            let originalMethod = class_getInstanceMethod(configurationClass, original),
            let swizzledMethod = class_getInstanceMethod(configurationClass, swizzled)
        else {
            return
        }

        let implementation = method_getImplementation(originalMethod)
        originalGetter = unsafeBitCast(
            implementation,
            to: (@convention(c) (AnyObject, Selector) -> NSArray?).self
        )
        method_exchangeImplementations(originalMethod, swizzledMethod)
        didInstall = true
    }

    static func originalProtocolClasses(of configuration: URLSessionConfiguration) -> [AnyClass] {
        guard let originalGetter else { return [] }
        let raw = originalGetter(
            configuration,
            #selector(getter: URLSessionConfiguration.protocolClasses)
        )
        guard let raw else { return [] }
        return raw.compactMap { $0 as? AnyClass }
    }
}

extension URLSessionConfiguration {
    @objc var jetty_protocolClasses: [AnyClass]? {
        let existing = JettySessionHook.originalProtocolClasses(of: self)
        // Background sessions do not support custom protocols.
        guard identifier == nil else { return existing }

        let protocolType: AnyClass = JettyURLProtocol.self
        guard !existing.contains(where: { $0 == protocolType }) else { return existing }
        return [protocolType] + existing
    }
}
