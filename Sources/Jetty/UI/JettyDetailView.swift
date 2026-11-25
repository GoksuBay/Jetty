//
//  JettyDetailView.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI

struct JettyDetailView: View {
    @StateObject private var viewModel: JettyDetailViewModel
    @Binding var path: NavigationPath
    @EnvironmentObject private var toast: JettyToastCenter

    init(record: JettyRecord, model: JettyInspectorModel, path: Binding<NavigationPath>) {
        _viewModel = StateObject(wrappedValue: JettyDetailViewModel(record: record, model: model))
        _path = path
    }

    private var record: JettyRecord { viewModel.record }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                summaryCard
                Text("ACTIONS")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 10)
                NavigationLink(value: JettyModifierRoute(record: record, kind: .request)) {
                    actionLabel(
                        "Modify Request",
                        symbol: "square.and.pencil",
                        detail: viewModel.requestDetail
                    )
                }
                .buttonStyle(.plain)
                NavigationLink(value: JettyModifierRoute(record: record, kind: .response)) {
                    actionLabel(
                        "Modify Response",
                        symbol: "arrow.down.doc",
                        detail: viewModel.responseDetail
                    )
                }
                .buttonStyle(.plain)
                NavigationLink(value: JettyHistoryRoute(endpointKey: record.endpointKey, title: record.pathText)) {
                    actionLabel(
                        "Request history",
                        symbol: "clock.arrow.circlepath",
                        detail: "\(viewModel.historyCount)"
                    )
                }
                .buttonStyle(.plain)
                actionButton("Copy cURL", symbol: "terminal") {
                    JettyClipboard.copy(JettyCurl.command(for: record))
                    toast.show("cURL copied")
                }
                actionButton("Copy URL", symbol: "link") {
                    JettyClipboard.copy(record.url)
                    toast.show("URL copied")
                }
                NavigationLink(value: JettyPayloadRoute(record: record, kind: .request)) {
                    actionLabel("See Request", symbol: "arrow.up.document")
                }
                .buttonStyle(.plain)
                NavigationLink(value: JettyPayloadRoute(record: record, kind: .response)) {
                    actionLabel("See Response", symbol: "arrow.down.document")
                }
                .buttonStyle(.plain)
                actionButton("Copy Request", symbol: "doc.on.doc") {
                    JettyClipboard.copy(record.requestDocument)
                    toast.show("Request copied")
                }
                actionButton("Copy Response", symbol: "doc.on.doc.fill") {
                    JettyClipboard.copy(record.responseDocument)
                    toast.show("Response copied")
                }
                ShareLink(item: JettyCurl.command(for: record)) {
                    actionLabel("Share", symbol: "square.and.arrow.up")
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 28)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .jettyScreen()
        .navigationTitle("Details")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    path = NavigationPath()
                } label: {
                    Image(systemName: "chevron.backward")
                        .fontWeight(.semibold)
                }
                .accessibilityLabel("Back")
            }
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                JettyBadge(title: record.method, color: JettyAppearance.methodColor(for: record.method))
                JettyBadge(title: record.statusText, color: JettyAppearance.statusColor(for: record))
                JettyBadge(title: record.formattedDuration, color: .secondary)
                if viewModel.showsEdited {
                    JettyBadge(title: "Edited", color: .orange)
                }
                if viewModel.showsMock {
                    JettyBadge(title: "Mock", color: .purple)
                }
                Spacer(minLength: 0)
            }
            Text(record.pathText)
                .font(.headline)
            Text(record.url)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            Divider()
                .padding(.top, 4)
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Allow request")
                    Text("Off skips the next call and fails it as a network error.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Toggle("Allow request", isOn: viewModel.allowed)
                    .labelsHidden()
                    .tint(.green)
            }
        }
        .jettyCard()
    }

    private func actionButton(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            JettyIconRow(title: title, symbol: symbol)
        }
        .buttonStyle(.plain)
    }

    private func actionLabel(_ title: String, symbol: String, detail: String? = nil) -> some View {
        JettyIconRow(title: title, symbol: symbol, detail: detail)
    }
}
