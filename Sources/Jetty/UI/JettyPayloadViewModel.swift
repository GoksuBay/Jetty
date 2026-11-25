//
//  JettyPayloadViewModel.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI

final class JettyPayloadViewModel: ObservableObject {
    let record: JettyRecord
    let kind: JettyPayloadKind

    @Published var search = JettyTextSearch()

    init(record: JettyRecord, kind: JettyPayloadKind) {
        self.record = record
        self.kind = kind
    }

    var plainDocument: String {
        kind.document(for: record)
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

    private var intro: String {
        let marker = "\nHeaders\n"
        guard let range = plainDocument.range(of: marker) else { return plainDocument }
        return String(plainDocument[..<range.upperBound])
    }

    private var headers: [String: String] {
        kind == .request ? record.requestHeaders : record.responseHeaders
    }

    private var bodyText: String {
        let marker = "\nBody\n"
        guard let range = plainDocument.range(of: marker, options: .backwards) else { return "" }
        return String(plainDocument[range.upperBound...])
    }

    private var attributedDocument: AttributedString {
        var text = AttributedString(intro)
        text.font = .system(size: 13, design: .monospaced)
        text.foregroundColor = .primary
        text += JettyHeaderHighlight.attributed(headers)
        var bodyLabel = AttributedString("\nBody\n")
        bodyLabel.font = .system(size: 13, design: .monospaced)
        bodyLabel.foregroundColor = .primary
        text += bodyLabel
        text += JettyJSONHighlight.attributed(bodyText)
        return text
    }
}
