//
//  JettyStore.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

/// JSON records in UserDefaults. Writes are serialized and capped.
/// Every call is kept. `records()` collapses them to one row per endpoint.

final class JettyStore {
    static let shared = JettyStore()

    private let storage: JettyDefaultsValue<[JettyRecord]>
    private let limit: Int
    private let historyLimit: Int
    private let lock = JettyLock()
    let changes = JettySignal()

    // MARK: - Initialization
    init(
        defaults: UserDefaults = .standard,
        limit: Int = JettyLimits.maxRecords,
        historyLimit: Int = JettyLimits.maxHistoryPerEndpoint
    ) {
        storage = JettyDefaultsValue(defaults: defaults, key: .records)
        self.limit = limit
        self.historyLimit = historyLimit
    }

    /// One row per endpoint, newest call first.
    func records() -> [JettyRecord] {
        lock.withLock { load().uniqueByEndpoint() }
    }

    /// Every stored call, newest first.
    func calls() -> [JettyRecord] {
        lock.withLock { load() }
    }

    func history(for endpointKey: String) -> [JettyRecord] {
        calls().filter { $0.endpointKey == endpointKey }
    }

    func append(_ record: JettyRecord) {
        mutate { items in
            items.insert(record, at: 0)
            items = capped(items)
        }
    }

    func delete(id: UUID) {
        mutate { items in
            items.removeAll { $0.id == id }
        }
    }

    func clearHistory(for endpointKey: String) {
        mutate { items in
            items.removeAll { $0.endpointKey == endpointKey }
        }
    }

    func clear() {
        lock.withLock { storage.remove() }
        changes.send()
    }

    // MARK: - Private
    private func mutate(_ change: (inout [JettyRecord]) -> Void) {
        lock.withLock {
            var items = load()
            change(&items)
            storage.save(items)
        }
        changes.send()
    }

    /// Newest calls stay. One endpoint cannot fill the whole log.
    private func capped(_ records: [JettyRecord]) -> [JettyRecord] {
        var perKey: [String: Int] = [:]
        var kept: [JettyRecord] = []
        kept.reserveCapacity(min(records.count, limit))
        for record in records {
            let count = perKey[record.endpointKey, default: 0]
            if count >= historyLimit {
                continue
            }
            if kept.count >= limit {
                break
            }
            perKey[record.endpointKey] = count + 1
            kept.append(record)
        }
        return kept
    }

    private func load() -> [JettyRecord] {
        storage.load() ?? []
    }
}
