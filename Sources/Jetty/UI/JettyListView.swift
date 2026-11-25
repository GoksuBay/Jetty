//
//  JettyListView.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI

struct JettyInspectorView: View {
    @StateObject private var model = JettyInspectorModel()
    @StateObject private var toast = JettyToastCenter()
    @Environment(\.dismiss) private var dismiss
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            JettyListView(model: model, path: $path)
                .navigationDestination(for: JettyRecord.self) { record in
                    JettyDetailView(record: record, model: model, path: $path)
                        .jettyCloseButton()
                }
                .navigationDestination(for: JettyPayloadRoute.self) { route in
                    JettyPayloadView(record: route.record, kind: route.kind)
                        .jettyCloseButton()
                }
                .navigationDestination(for: JettyHistoryRoute.self) { route in
                    JettyHistoryView(route: route, model: model, path: $path)
                        .jettyCloseButton()
                }
                .navigationDestination(for: JettyModifierRoute.self) { route in
                    JettyModifierView(route: route, model: model)
                        .jettyCloseButton()
                }
                .navigationDestination(for: JettySetupRoute.self) { _ in
                    JettySetupView()
                        .jettyCloseButton()
                }
        }
        .environment(\.jettyClose, { dismiss() })
        .environmentObject(toast)
        .overlay(alignment: .bottom) {
            if let message = toast.message {
                JettyToastBanner(message: message)
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: toast.message)
    }
}

private struct JettyCloseKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    var jettyClose: () -> Void {
        get { self[JettyCloseKey.self] }
        set { self[JettyCloseKey.self] = newValue }
    }
}

private struct JettyCloseButtonModifier: ViewModifier {
    @Environment(\.jettyClose) private var close

    func body(content: Content) -> some View {
        content.toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: close) {
                    Image(systemName: "xmark")
                }
                .accessibilityLabel("Close")
            }
        }
    }
}

private extension View {
    func jettyCloseButton() -> some View {
        modifier(JettyCloseButtonModifier())
    }
}

struct JettyListView: View {
    @StateObject private var viewModel: JettyListViewModel
    @Binding var path: NavigationPath

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var toast: JettyToastCenter
    @State private var confirmClear = false

    init(model: JettyInspectorModel, path: Binding<NavigationPath>) {
        _viewModel = StateObject(wrappedValue: JettyListViewModel(model: model))
        _path = path
    }

    var body: some View {
        Group {
            if viewModel.records.isEmpty {
                emptyState
            } else {
                recordList
            }
        }
        .jettyScreen()
        .navigationTitle("Jetty")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .top, spacing: 0) {
            listHeader
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                }
                .accessibilityLabel("Close")
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    path.append(JettySetupRoute())
                } label: {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel("Setup")
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Clear") {
                    confirmClear = true
                }
                .disabled(!viewModel.canClear)
            }
        }
        .alert("Clear requests?", isPresented: $confirmClear) {
            Button("Clear", role: .destructive) {
                Jetty.clear()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Blocked endpoints and modifiers are cleared too.")
        }
    }

    private var listHeader: some View {
        VStack(spacing: 10) {
            Picker("Requests", selection: $viewModel.mode) {
                ForEach(JettyListMode.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            .pickerStyle(.segmented)
            JettySearchField(prompt: "Method, path, or status", text: $viewModel.query) {
                if !viewModel.query.isEmpty {
                    Button {
                        viewModel.query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
            }
        }
        .jettyBar()
    }

    private var recordList: some View {
        List {
            Section {
                ForEach(viewModel.records) { record in
                    row(record)
                }
            } header: {
                Text(viewModel.sectionTitle)
            }
        }
        .listStyle(.insetGrouped)
    }

    private var emptyState: some View {
        JettyEmptyState(
            symbol: "network",
            title: viewModel.emptyTitle
        )
    }

    private func row(_ record: JettyRecord) -> some View {
        HStack(spacing: 12) {
            Button {
                path.append(record)
            } label: {
                HStack(spacing: 12) {
                    methodBadge(record.method)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(viewModel.mode == .all ? record.url : record.pathText)
                            .font(viewModel.mode == .all ? .system(size: 13, design: .monospaced) : .subheadline)
                            .foregroundStyle(.primary)
                            .lineLimit(viewModel.mode == .all ? 3 : 2)
                            .multilineTextAlignment(.leading)
                        meta(record)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            if viewModel.mode == .filtered {
                Toggle("Allow request", isOn: viewModel.allows(record))
                    .labelsHidden()
                    .tint(.green)
            }
        }
        .contextMenu {
            Button {
                path.append(JettyHistoryRoute(endpointKey: record.endpointKey, title: record.pathText))
            } label: {
                Label("Request history", systemImage: "clock.arrow.circlepath")
            }
            Button {
                JettyClipboard.copy(JettyCurl.command(for: record))
                toast.show("cURL copied")
            } label: {
                Label("Copy cURL", systemImage: "terminal")
            }
            Button {
                JettyClipboard.copy(record.url)
                toast.show("URL copied")
            } label: {
                Label("Copy URL", systemImage: "link")
            }
            Button {
                path.append(JettyPayloadRoute(record: record, kind: .request))
            } label: {
                Label("See Request", systemImage: "arrow.up.document")
            }
            Button {
                path.append(JettyPayloadRoute(record: record, kind: .response))
            } label: {
                Label("See Response", systemImage: "arrow.down.document")
            }
        }
    }

    private func methodBadge(_ method: String) -> some View {
        let color = JettyAppearance.methodColor(for: method)
        return JettyBadge(title: method, color: color)
            .frame(width: 64)
    }

    private func meta(_ record: JettyRecord) -> some View {
        let time = record.date.formatted(date: .omitted, time: .standard)
        let mark = viewModel.mark(for: record)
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
