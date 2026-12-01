//
//  JettyTextSearch.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

struct JettyTextSearch: Equatable {
    var query = ""
    var index = 0

    var isActive: Bool {
        !query.trimmed.isEmpty
    }

    func count(in text: String) -> Int {
        Self.ranges(in: text, query: query).count
    }

    func label(in text: String) -> String {
        let total = count(in: text)
        guard total > 0 else { return "0" }
        return "\(min(index, total - 1) + 1)/\(total)"
    }

    mutating func updateQuery(_ text: String) {
        query = text
        index = 0
    }

    mutating func step(_ delta: Int, in text: String) {
        let total = count(in: text)
        guard total > 0 else { return }
        index = (index + delta % total + total) % total
    }

    mutating func clear() {
        query = ""
        index = 0
    }

    /// Case and accent insensitive matches. A blank query matches nothing.
    static func ranges(in text: String, query: String) -> [Range<String.Index>] {
        let needle = query.trimmed
        guard !needle.isEmpty else { return [] }
        var ranges: [Range<String.Index>] = []
        var start = text.startIndex
        while start < text.endIndex,
              let found = text.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive], range: start..<text.endIndex) {
            ranges.append(found)
            start = found.upperBound
        }
        return ranges
    }

    /// The match to focus, kept inside the matches that exist.
    static func activeIndex(_ index: Int, matchCount: Int) -> Int? {
        guard matchCount > 0 else { return nil }
        return index.clamped(to: 0 ... matchCount - 1)
    }
}
