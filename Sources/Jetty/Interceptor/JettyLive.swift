//
//  JettyLive.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

/// A call that has left the device and has not finished yet.

struct JettyLiveCall: Equatable, Identifiable {
    let id: UUID
    let record: JettyRecord
    var received: Int64
    var expected: Int64?

    /// Whole percent when the response advertised a size. `nil` when the total is unknown.
    var percent: Int? {
        guard let expected, expected > 0 else { return nil }
        let bounded = min(max(received, 0), expected)
        let ratio = Double(bounded) / Double(expected)
        return Int((ratio * 100).rounded(.down))
    }

    var statusText: String {
        if let percent {
            return JettyStrings.List.sendingPercent(percent)
        }
        return JettyStrings.List.sending
    }
}

/// In-memory calls. Finished calls move to `JettyStore` and leave this list.

final class JettyLive {
    static let shared = JettyLive()

    private let lock = JettyLock()
    private var calls: [UUID: JettyLiveCall] = [:]
    private var order: [UUID] = []
    private var publishedPercent: [UUID: Int] = [:]
    let changes = JettySignal()

    func begin(_ call: JettyLiveCall) {
        lock.withLock {
            calls[call.id] = call
            order.removeAll { $0 == call.id }
            order.insert(call.id, at: 0)
            publishedPercent[call.id] = nil
        }
        publish()
    }

    func setExpected(id: UUID, bytes: Int64) {
        guard bytes > 0 else { return }
        let changed = lock.withLock { () -> Bool in
            guard var call = calls[id] else { return false }
            call.expected = bytes
            calls[id] = call
            return notePercent(call)
        }
        if changed {
            publish()
        }
    }

    func addReceived(id: UUID, byteCount: Int) {
        guard byteCount > 0 else { return }
        let changed = lock.withLock { () -> Bool in
            guard var call = calls[id] else { return false }
            call.received += Int64(byteCount)
            calls[id] = call
            return notePercent(call)
        }
        if changed {
            publish()
        }
    }

    /// Drops the call without posting. The store refresh replaces the row.
    /// Drops the call without posting when a finished record is about to replace it.
    /// Passing `publish` refreshes the list immediately, used when the call is cancelled.
    func end(id: UUID, publish notify: Bool = false) {
        lock.withLock {
            calls[id] = nil
            order.removeAll { $0 == id }
            publishedPercent[id] = nil
        }
        if notify {
            publish()
        }
    }

    func current() -> [JettyLiveCall] {
        lock.withLock {
            order.compactMap { calls[$0] }
        }
    }

    // MARK: - Private
    private func notePercent(_ call: JettyLiveCall) -> Bool {
        guard let percent = call.percent else { return false }
        guard publishedPercent[call.id] != percent else { return false }
        publishedPercent[call.id] = percent
        return true
    }

    private func publish() {
        changes.send()
    }
}
