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

    private let defaults: UserDefaults
    private let key = "jetty.records"
    private let limit: Int
    private let historyLimit: Int
    private let lock = NSLock()
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(
        defaults: UserDefaults = .standard,
        limit: Int = JettyLimits.maxRecords,
        historyLimit: Int = JettyLimits.maxHistoryPerEndpoint
    ) {
        self.defaults = defaults
        self.limit = limit
        self.historyLimit = historyLimit
        encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
    }

    /// One row per endpoint, newest call first.
    func records() -> [JettyRecord] {
        lock.lock()
        defer { lock.unlock() }
        return unique(load())
    }

    /// Every stored call, newest first.
    func calls() -> [JettyRecord] {
        lock.lock()
        defer { lock.unlock() }
        return load()
    }

    func history(for endpointKey: String) -> [JettyRecord] {
        calls().filter { $0.endpointKey == endpointKey }
    }

    func append(_ record: JettyRecord) {
        lock.lock()
        var items = load()
        items.insert(trimmed(record), at: 0)
        save(capped(items))
        lock.unlock()
        NotificationCenter.default.post(name: JettyNotification.recordsDidChange, object: nil)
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
        lock.lock()
        defaults.removeObject(forKey: key)
        lock.unlock()
        NotificationCenter.default.post(name: JettyNotification.recordsDidChange, object: nil)
    }

    private func mutate(_ change: (inout [JettyRecord]) -> Void) {
        lock.lock()
        var items = load()
        change(&items)
        save(items)
        lock.unlock()
        NotificationCenter.default.post(name: JettyNotification.recordsDidChange, object: nil)
    }

    private func unique(_ records: [JettyRecord]) -> [JettyRecord] {
        var seen: Set<String> = []
        return records.filter { seen.insert($0.endpointKey).inserted }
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
        guard let data = defaults.data(forKey: key) else { return [] }
        return (try? decoder.decode([JettyRecord].self, from: data)) ?? []
    }

    private func save(_ records: [JettyRecord]) {
        guard let data = try? encoder.encode(records) else { return }
        defaults.set(data, forKey: key)
    }

    private func trimmed(_ record: JettyRecord) -> JettyRecord {
        JettyRecord(
            id: record.id,
            date: record.date,
            method: record.method,
            url: record.url,
            requestHeaders: record.requestHeaders,
            requestBody: limited(record.requestBody),
            statusCode: record.statusCode,
            responseHeaders: record.responseHeaders,
            responseBody: limited(record.responseBody),
            errorDescription: record.errorDescription,
            duration: record.duration,
            blocked: record.blocked,
            sourceEndpointKey: record.sourceEndpointKey,
            requestModified: record.requestModified,
            responseModified: record.responseModified
        )
    }

    private func limited(_ text: String?) -> String? {
        guard let text else { return nil }
        guard text.count > JettyLimits.maxBodyCharacters else { return text }
        let end = text.index(text.startIndex, offsetBy: JettyLimits.maxBodyCharacters)
        return String(text[..<end]) + "…"
    }
}
