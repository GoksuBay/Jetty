//
//  JettyPayloadView.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI

enum JettyPayloadKind: Hashable {
    case request
    case response

    var title: String {
        switch self {
        case .request: "Request"
        case .response: "Response"
        }
    }

    func document(for record: JettyRecord) -> String {
        switch self {
        case .request: record.requestDocument
        case .response: record.responseDocument
        }
    }
}

struct JettyPayloadRoute: Hashable {
    let record: JettyRecord
    let kind: JettyPayloadKind
}

struct JettyPayloadView: View {
    let record: JettyRecord
    let kind: JettyPayloadKind

    @EnvironmentObject private var toast: JettyToastCenter
    @State private var query = ""
    @State private var match = 0

    private var document: String {
        kind.document(for: record)
    }

    private var intro: String {
        let marker = "\nHeaders\n"
        guard let range = document.range(of: marker) else { return document }
        return String(document[..<range.upperBound])
    }

    private var headers: [String: String] {
        kind == .request ? record.requestHeaders : record.responseHeaders
    }

    private var bodyText: String {
        let marker = "\nBody\n"
        guard let range = document.range(of: marker, options: .backwards) else { return "" }
        return String(document[range.upperBound...])
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(lines) { line in
                        Text(line.text)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .id(line.containsActiveMatch ? matchAnchor : "line-\(line.id)")
                    }
                }
                .textSelection(.enabled)
                .padding(.horizontal, 20)
                .padding(.vertical, 20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .onChange(of: query) { _ in
                revealMatch(with: proxy)
            }
            .onChange(of: match) { _ in
                revealMatch(with: proxy)
            }
        }
        .background(Color(.systemBackground))
        .safeAreaInset(edge: .top, spacing: 0) {
            searchBar
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(.bar)
        }
        .navigationTitle(kind.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    JettyClipboard.copy(document)
                    toast.show("\(kind.title) copied")
                } label: {
                    Image(systemName: "doc.on.doc")
                }
                .accessibilityLabel("Copy \(kind.title)")
            }
        }
    }

    private var baseDocument: AttributedString {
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

    private var lines: [JettyJSONHighlight.Line] {
        JettyJSONHighlight.highlightedLines(baseDocument, query: query, activeMatch: match)
    }

    private var matchAnchor: String {
        "jetty-match-\(match)"
    }

    private var matchCount: Int {
        JettyJSONHighlight.matchRanges(in: String(baseDocument.characters), query: query).count
    }

    private func revealMatch(with proxy: ScrollViewProxy) {
        guard matchCount > 0 else { return }
        DispatchQueue.main.async {
            withAnimation(.easeInOut(duration: 0.35)) {
                proxy.scrollTo(matchAnchor, anchor: .center)
            }
        }
    }

    private var queryText: Binding<String> {
        Binding(
            get: { query },
            set: { newValue in
                query = newValue
                match = 0
            }
        )
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Find", text: queryText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(matchCount == 0 ? "0" : "\(min(match, matchCount - 1) + 1)/\(matchCount)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(matchCount == 0 ? Color.red : Color.secondary)
                Button(action: { stepMatch(-1) }) {
                    Image(systemName: "chevron.up")
                }
                .disabled(matchCount == 0)
                .accessibilityLabel("Previous match")
                Button(action: { stepMatch(1) }) {
                    Image(systemName: "chevron.down")
                }
                .disabled(matchCount == 0)
                .accessibilityLabel("Next match")
                Button(action: { query = "" }) {
                    Image(systemName: "xmark.circle.fill")
                }
                .foregroundStyle(.secondary)
                .accessibilityLabel("Clear search")
            }
        }
        .buttonStyle(.borderless)
    }

    private func stepMatch(_ delta: Int) {
        let count = matchCount
        guard count > 0 else { return }
        match = (match + delta % count + count) % count
    }
}
