//
//  JettyPayloadView.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI

struct JettyPayloadView: View {
    @StateObject private var viewModel: JettyPayloadViewModel
    @EnvironmentObject private var toast: JettyToastCenter

    // MARK: - Initialization
    init(record: JettyRecord, kind: JettyPayloadViewContracts.Kind) {
        _viewModel = StateObject(wrappedValue: JettyPayloadViewModel(record: record, kind: kind))
    }

    private var kind: JettyPayloadViewContracts.Kind { viewModel.kind }

    // MARK: - Body

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(viewModel.lines) { line in
                        HStack(alignment: .firstTextBaseline, spacing: 0) {
                            Text(line.text)
                                .textSelection(.enabled)
                            Spacer(minLength: 0)
                        }
                        .id(line.containsActiveMatch ? viewModel.matchAnchor : "line-\(line.id)")
                    }
                }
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
        .jettyNavigationTitle(kind.title)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    JettyClipboard.copy(viewModel.plainDocument)
                    toast.show(JettyStrings.Payload.copied(kind.title))
                } label: {
                    Image(systemName: JettyImages.Common.copy)
                }
                .accessibilityLabel(JettyStrings.Payload.copy(kind.title))
            }
        }
    }

    // MARK: - Private
    private func revealMatch(with proxy: ScrollViewProxy) {
        guard viewModel.matchCount > 0 else { return }
        DispatchQueue.main.async {
            withAnimation(.easeInOut(duration: 0.35)) {
                proxy.scrollTo(viewModel.matchAnchor, anchor: .center)
            }
        }
    }

    // MARK: - Subviews

    private var searchBar: some View {
        JettySearchField(prompt: JettyStrings.Payload.find, text: viewModel.queryText) {
            JettyMatchControls(
                isActive: viewModel.search.isActive,
                count: viewModel.matchCount,
                label: viewModel.matchLabel,
                step: viewModel.step,
                clear: viewModel.clearSearch
            )
        }
        .buttonStyle(.borderless)
    }
}
