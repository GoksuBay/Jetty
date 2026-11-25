//
//  JettyLock.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import os

/// Scoped lock for state that is not `Sendable`. The closure always releases the lock.
final class JettyLock {
    private let lock = OSAllocatedUnfairLock()

    func withLock<T>(_ body: () throws -> T) rethrows -> T {
        try lock.withLockUnchecked(body)
    }
}
