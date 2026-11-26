//
//  JettyHistoryView.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI

struct JettyHistoryView: View {
    let route: JettyHistoryViewContracts.Route

    @ObservedObject var model: JettyInspectorModel
    @Binding var path: NavigationPath
    @Environment(\.dismiss) private var dismiss
    @State private var confirmClear = false

    private var calls: [JettyRecord] {
        model.history(for: route.endpointKey)
    }

    // MARK: - Body

    var body: some View {
        Group {
            if calls.isEmpty {
                JettyEmptyState(symbol: JettyImages.Common.history, title: JettyStrings.Common.noRequestsYet)
            } else {
                List {
                    Section {
                        ForEach(calls) { record in
                            row(record)
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) {
                                        model.deleteCall(id: record.id)
                                    } label: {
                                        Label(JettyStrings.History.delete, systemImage: JettyImages.History.delete)
                                    }
                                }
                        }
                    } header: {
                        Text(route.title)
                    } footer: {
                        Text(JettyStrings.History.requests(calls.count))
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .jettyScreen()
        .jettyNavigationTitle(JettyStrings.History.title)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(JettyStrings.History.clear, role: .destructive) {
                    confirmClear = true
                }
                .disabled(calls.isEmpty)
            }
        }
        .jettyDestructiveConfirm(
            JettyStrings.History.clearTitle,
            message: JettyStrings.History.clearMessage,
            confirm: JettyStrings.History.clear,
            isPresented: $confirmClear
        ) {
            model.clearHistory(for: route.endpointKey)
        }
        .onChange(of: calls.count) { count in
            if count == 0 {
                dismiss()
            }
        }
    }

    // MARK: - Subviews

    private func row(_ record: JettyRecord) -> some View {
        JettyPlainButton {
            path.append(record)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                JettyRecordTitle(text: record.url, monospaced: true, lineLimit: 3)
                JettyRecordMeta(record: record, mark: record.modification.title.map(JettyStrings.Common.prefixed) ?? "")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
