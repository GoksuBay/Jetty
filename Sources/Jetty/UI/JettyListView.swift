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

    // MARK: - Body

    var body: some View {
        NavigationStack(path: $path) {
            JettyListView(model: model, path: $path)
                .navigationDestination(for: JettyRecord.self) { record in
                    JettyDetailView(record: record, model: model)
                        .jettyCloseButton()
                }
                .navigationDestination(for: JettyPayloadViewContracts.Route.self) { route in
                    JettyPayloadView(record: route.record, kind: route.kind)
                        .jettyCloseButton()
                }
                .navigationDestination(for: JettyHistoryViewContracts.Route.self) { route in
                    JettyHistoryView(route: route, model: model, path: $path)
                        .jettyCloseButton()
                }
                .navigationDestination(for: JettyModifierViewContracts.Route.self) { route in
                    JettyModifierView(route: route, model: model)
                        .jettyCloseButton()
                }
                .navigationDestination(for: JettyDelayViewContracts.Route.self) { route in
                    JettyDelayView(route: route, model: model)
                        .jettyCloseButton()
                }
                .navigationDestination(for: JettySetupViewContracts.Route.self) { _ in
                    JettySetupView()
                        .jettyCloseButton()
                }
        }
        .environment(\.jettyClose, { dismiss() })
        .environmentObject(toast)
        .overlay(alignment: .bottom) {
            if let message = toast.message {
                JettyToastBanner(toast: message)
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
                JettyCloseButton(action: close)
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
    @ObservedObject var model: JettyInspectorModel
    @StateObject private var viewModel = JettyListViewModel()
    @Binding var path: NavigationPath

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var toast: JettyToastCenter
    @State private var confirmClear = false

    // MARK: - Initialization
    init(model: JettyInspectorModel, path: Binding<NavigationPath>) {
        self.model = model
        _path = path
    }

    private var rows: [JettyListEntry] {
        viewModel.rows(in: model.calls, live: model.live)
    }

    // MARK: - Body

    var body: some View {
        Group {
            if rows.isEmpty {
                emptyState
            } else {
                recordList
            }
        }
        .jettyScreen()
        .jettyNavigationTitle(JettyStrings.Common.jetty)
        .safeAreaInset(edge: .top, spacing: 0) {
            listHeader
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    path.append(JettySetupViewContracts.Route())
                } label: {
                    Image(systemName: JettyImages.List.setup)
                }
                .accessibilityLabel(JettyStrings.List.setup)
            }
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Button(role: .destructive) {
                    confirmClear = true
                } label: {
                    Image(systemName: JettyImages.List.clear)
                }
                .accessibilityLabel(JettyStrings.List.clear)
                .disabled(model.records.isEmpty)
                JettyCloseButton { dismiss() }
            }
        }
        .jettyDestructiveConfirm(
            JettyStrings.List.clearTitle,
            message: JettyStrings.List.clearMessage,
            confirm: JettyStrings.List.clear,
            isPresented: $confirmClear,
            action: Jetty.clear
        )
    }

    // MARK: - Subviews

    private var listHeader: some View {
        VStack(spacing: 10) {
            Picker(JettyStrings.List.picker, selection: $viewModel.mode) {
                ForEach(JettyListViewContracts.Mode.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            .pickerStyle(.segmented)
            JettySearchField(prompt: JettyStrings.List.searchPrompt, text: $viewModel.query) {
                if !viewModel.query.isEmpty {
                    JettyClearButton(action: { viewModel.query = "" }, soft: true)
                }
            }
        }
        .jettyBar()
    }

    private var recordList: some View {
        List {
            Section {
                ForEach(rows) { record in
                    row(record)
                }
            } header: {
                Text(viewModel.sectionTitle(for: rows.count))
            }
        }
        .listStyle(.insetGrouped)
    }

    private var emptyState: some View {
        JettyEmptyState(
            symbol: viewModel.emptySymbol,
            title: viewModel.emptyTitle,
            message: viewModel.emptyMessage
        )
    }

    private func row(_ entry: JettyListEntry) -> some View {
        let record = entry.record
        let endpointBlocked = !showsEachCall && !model.isAllowed(record.endpointKey)
        return HStack(spacing: 12) {
            JettyPlainButton {
                path.append(record)
            } label: {
                HStack(spacing: 12) {
                    methodBadge(record.method)
                    VStack(alignment: .leading, spacing: 4) {
                        JettyRecordTitle(
                            text: showsEachCall ? record.url : record.pathText,
                            monospaced: showsEachCall,
                            lineLimit: showsEachCall ? 3 : 2
                        )
                        JettyRecordMeta(
                            record: record,
                            mark: mark(for: record),
                            liveStatus: entry.liveStatus,
                            endpointBlocked: endpointBlocked
                        )
                    }
                    Spacer(minLength: 0)
                }
                .opacity(endpointBlocked ? 0.6 : 1)
            }
            if viewModel.mode == .filtered {
                JettyAllowToggle(isOn: model.allowedBinding(for: record.endpointKey))
            }
        }
        .contextMenu {
            Button {
                path.append(JettyHistoryViewContracts.Route(endpointKey: record.endpointKey, title: record.pathText))
            } label: {
                Label(JettyStrings.History.title, systemImage: JettyImages.Common.history)
            }
            ForEach([JettyCopyAction.curl, .url], id: \.self) { action in
                Button {
                    action.perform(on: record, toast: toast)
                } label: {
                    Label(action.title, systemImage: action.symbol)
                }
            }
            ForEach(JettyExchange.allCases, id: \.self) { exchange in
                Button {
                    path.append(JettyPayloadViewContracts.Route(record: record, kind: exchange))
                } label: {
                    Label(exchange.seeTitle, systemImage: exchange.seeSymbol)
                }
            }
        }
    }

    // MARK: - Private

    private var showsEachCall: Bool {
        viewModel.mode != .filtered
    }

    private func mark(for record: JettyRecord) -> JettyModification {
        showsEachCall
            ? record.modification
            : model.modifierState(for: record.endpointKey).mark
    }

    private func methodBadge(_ method: String) -> some View {
        let color = JettyAppearance.methodColor(for: method)
        return JettyBadge(title: method, color: color)
            .frame(width: 64)
    }
}
