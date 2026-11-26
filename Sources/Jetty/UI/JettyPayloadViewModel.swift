//
//  JettyPayloadViewModel.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI

final class JettyPayloadViewModel: ObservableObject {
    let record: JettyRecord
    let kind: JettyPayloadViewContracts.Kind

    @Published var search = JettyTextSearch()

    // MARK: - Initialization
    init(record: JettyRecord, kind: JettyPayloadViewContracts.Kind) {
        self.record = record
        self.kind = kind
    }

    var plainDocument: String {
        content.plain
    }

    private var content: JettyPayloadContent {
        kind.content(for: record)
    }

    var lines: [JettyJSONHighlight.Line] {
        JettyJSONHighlight.highlightedLines(attributedDocument, query: search.query, activeMatch: search.index)
    }

    var matchCount: Int {
        search.count(in: plainText)
    }

    var matchLabel: String {
        search.label(in: plainText)
    }

    var matchAnchor: String {
        "jetty-match-\(search.index)"
    }

    var queryText: Binding<String> {
        Binding(
            get: { self.search.query },
            set: { self.search.updateQuery($0) }
        )
    }

    func step(_ delta: Int) {
        search.step(delta, in: plainText)
    }

    func clearSearch() {
        search.clear()
    }

    private var plainText: String {
        String(attributedDocument.characters)
    }

    private var attributedDocument: AttributedString {
        var text = AttributedString(content.preface)
        text.font = .system(size: 13, design: .monospaced)
        text.foregroundColor = .primary
        text += JettyHeaderHighlight.attributed(content.headers)
        var bodyLabel = AttributedString("\n\nBody\n")
        bodyLabel.font = .system(size: 13, design: .monospaced)
        bodyLabel.foregroundColor = .primary
        text += bodyLabel
        text += JettyJSONHighlight.attributed(content.body)
        return text
    }
}
