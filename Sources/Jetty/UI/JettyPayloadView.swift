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
    @StateObject private var viewModel: JettyPayloadViewModel
    @EnvironmentObject private var toast: JettyToastCenter

    init(record: JettyRecord, kind: JettyPayloadKind) {
        _viewModel = StateObject(wrappedValue: JettyPayloadViewModel(record: record, kind: kind))
    }

    private var kind: JettyPayloadKind { viewModel.kind }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(viewModel.lines) { line in
                        Text(line.text)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .id(line.containsActiveMatch ? viewModel.matchAnchor : "line-\(line.id)")
                    }
                }
                .textSelection(.enabled)
                .jettyCard()
                .padding(16)
            }
            .onChange(of: viewModel.search.query) { _ in
                revealMatch(with: proxy)
            }
            .onChange(of: viewModel.search.index) { _ in
                revealMatch(with: proxy)
            }
        }
        .jettyScreen()
        .safeAreaInset(edge: .top, spacing: 0) {
            searchBar.jettyBar()
        }
        .navigationTitle(kind.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    JettyClipboard.copy(viewModel.plainDocument)
                    toast.show("\(kind.title) copied")
                } label: {
                    Image(systemName: "doc.on.doc")
                }
                .accessibilityLabel("Copy \(kind.title)")
            }
        }
    }

    private func revealMatch(with proxy: ScrollViewProxy) {
        guard viewModel.matchCount > 0 else { return }
        DispatchQueue.main.async {
            withAnimation(.easeInOut(duration: 0.35)) {
                proxy.scrollTo(viewModel.matchAnchor, anchor: .center)
            }
        }
    }

    private var searchBar: some View {
        JettySearchField(prompt: "Find", text: viewModel.queryText) {
            if viewModel.search.isActive {
                Text(viewModel.matchLabel)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(viewModel.matchCount == 0 ? Color.red : Color.secondary)
                Button(action: { viewModel.step(-1) }) {
                    Image(systemName: "chevron.up")
                }
                .disabled(viewModel.matchCount == 0)
                .accessibilityLabel("Previous match")
                Button(action: { viewModel.step(1) }) {
                    Image(systemName: "chevron.down")
                }
                .disabled(viewModel.matchCount == 0)
                .accessibilityLabel("Next match")
                Button(action: viewModel.clearSearch) {
                    Image(systemName: "xmark.circle.fill")
                }
                .foregroundStyle(.secondary)
                .accessibilityLabel("Clear search")
            }
        }
        .buttonStyle(.borderless)
    }
}
