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
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.black.opacity(0.86), in: Capsule())
                    .padding(.bottom, 20)
                    .transition(.opacity)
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

private enum JettyListMode: String, CaseIterable, Identifiable {
    case filtered
    case all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .filtered: "Filtered"
        case .all: "All"
        }
    }
}

struct JettyListView: View {
    @ObservedObject var model: JettyInspectorModel
    @Binding var path: NavigationPath

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var toast: JettyToastCenter
    @State private var query = ""
    @State private var confirmClear = false
    @State private var mode: JettyListMode = .filtered

    private var source: [JettyRecord] {
        mode == .filtered ? model.records : model.calls
    }

    private var filtered: [JettyRecord] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return source }
        return source.filter { record in
            record.pathText.localizedCaseInsensitiveContains(text)
                || record.url.localizedCaseInsensitiveContains(text)
                || record.method.localizedCaseInsensitiveContains(text)
                || record.statusText.localizedCaseInsensitiveContains(text)
        }
    }

    var body: some View {
        let _ = model.gateTick
        let _ = model.modifierTick
        Group {
            if filtered.isEmpty {
                emptyState
            } else {
                recordList
            }
        }
        .background(Color(.systemGroupedBackground))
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
                .disabled(model.records.isEmpty)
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
        VStack(spacing: 8) {
            Picker("Requests", selection: $mode) {
                ForEach(JettyListMode.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            .pickerStyle(.segmented)
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Method, path, or status", text: $query)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }

    private var recordList: some View {
        List {
            Section {
                ForEach(filtered) { record in
                    row(record)
                }
            } header: {
                Text(mode == .filtered ? "\(filtered.count) endpoints" : "\(filtered.count) requests")
            }
        }
        .listStyle(.insetGrouped)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "network")
                .font(.system(size: 34))
                .foregroundStyle(.tertiary)
            Text(query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "No requests yet" : "No matching requests")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func row(_ record: JettyRecord) -> some View {
        HStack(spacing: 12) {
            Button {
                path.append(record)
            } label: {
                HStack(spacing: 12) {
                    methodBadge(record.method)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(mode == .all ? record.url : record.pathText)
                            .font(mode == .all ? .system(size: 13, design: .monospaced) : .subheadline)
                            .foregroundStyle(.primary)
                            .lineLimit(mode == .all ? 3 : 2)
                            .multilineTextAlignment(.leading)
                        meta(record)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            if mode == .filtered {
                Toggle("Allow request", isOn: allowed(record))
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
        return Text(method)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(color)
            .frame(width: 58, height: 26)
            .background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func meta(_ record: JettyRecord) -> some View {
        let time = record.date.formatted(date: .omitted, time: .standard)
        let mark = mode == .all ? callMark(record) : (model.activeModifierLabel(record.endpointKey).map { "  ·  \($0)" } ?? "")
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

    private func callMark(_ record: JettyRecord) -> String {
        if record.responseModified {
            return "  ·  Mock"
        }
        if record.requestModified {
            return "  ·  Edited"
        }
        return ""
    }

    private func allowed(_ record: JettyRecord) -> Binding<Bool> {
        Binding(
            get: { model.isAllowed(record.endpointKey) },
            set: { model.setAllowed($0, endpoint: record.endpointKey) }
        )
    }
}
