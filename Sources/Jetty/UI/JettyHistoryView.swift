//
//  JettyHistoryView.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI

struct JettyHistoryRoute: Hashable {
    let endpointKey: String
    let title: String
}

struct JettyHistoryView: View {
    let route: JettyHistoryRoute

    @ObservedObject var model: JettyInspectorModel
    @Binding var path: NavigationPath
    @Environment(\.dismiss) private var dismiss
    @State private var confirmClear = false

    private var calls: [JettyRecord] {
        model.history(for: route.endpointKey)
    }

    var body: some View {
        Group {
            if calls.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 34))
                        .foregroundStyle(.tertiary)
                    Text("No requests yet")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    Section {
                        ForEach(calls) { record in
                            row(record)
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) {
                                        model.deleteCall(id: record.id)
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                        }
                    } header: {
                        Text(route.title)
                    } footer: {
                        Text("\(calls.count) requests")
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Request history")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Clear history", role: .destructive) {
                    confirmClear = true
                }
                .disabled(calls.isEmpty)
            }
        }
        .alert("Clear history?", isPresented: $confirmClear) {
            Button("Clear history", role: .destructive) {
                model.clearHistory(for: route.endpointKey)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Calls for this endpoint are removed.")
        }
        .onChange(of: calls.count) { count in
            if count == 0 {
                dismiss()
            }
        }
    }

    private func row(_ record: JettyRecord) -> some View {
        Button {
            path.append(record)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(record.url)
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(.primary)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                meta(record)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
    }

    private func meta(_ record: JettyRecord) -> some View {
        let time = record.date.formatted(date: .omitted, time: .standard)
        let mark = record.responseModified ? "  ·  Mock" : (record.requestModified ? "  ·  Edited" : "")
        let rest = record.blocked ? "  ·  \(time)" : "\(mark)  ·  \(record.formattedDuration)  ·  \(time)"
        return (
            Text(record.statusText)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(JettyAppearance.statusColor(for: record))
            + Text(rest)
                .font(.caption)
                .foregroundColor(.secondary)
        )
        .lineLimit(1)
    }
}
