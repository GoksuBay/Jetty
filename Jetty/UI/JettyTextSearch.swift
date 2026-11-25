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
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func count(in text: String) -> Int {
        JettyJSONHighlight.matchRanges(in: text, query: query).count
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
}
