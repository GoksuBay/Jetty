//
//  JettyModifierView.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI

enum JettyModifierKind: Hashable {
    case request
    case response

    var title: String {
        switch self {
        case .request: "Modify Request"
        case .response: "Modify Response"
        }
    }
}

struct JettyModifierRoute: Hashable {
    let record: JettyRecord
    let kind: JettyModifierKind
}

struct JettyModifierView: View {
    @StateObject private var viewModel: JettyModifierViewModel
    @EnvironmentObject private var toast: JettyToastCenter
    @State private var headersExpanded = true

    init(route: JettyModifierRoute, model: JettyInspectorModel) {
        _viewModel = StateObject(wrappedValue: JettyModifierViewModel(route: route, model: model))
    }

    private var kind: JettyModifierKind { viewModel.kind }

    var body: some View {
        List {
            Section {
                switch kind {
                case .request:
                    Toggle("Use modified request", isOn: $viewModel.requestDraft.enabled)
                        .tint(.green)
                    Text("The next call sends this method, URL, headers, and body.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                case .response:
                    Toggle("Use this response", isOn: $viewModel.responseDraft.enabled)
                        .tint(.green)
                    Text("The app receives this status, headers, and body. The request is not sent. A parameter value limits it to that call.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button(action: resetResponse) {
                        Label("Reset response", systemImage: "arrow.counterclockwise")
                    }
                }
                if viewModel.isBlocked {
                    Text("This endpoint is blocked. Allow it before the modifier can run.")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
                if viewModel.requestBlockedByMock {
                    Text("A response mock is on, so the app still receives that response.")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
                if viewModel.responseStatusInvalid {
                    Text("Use a status code from 100 to 599.")
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }
            .jettyCardRows()

            switch kind {
            case .request:
                requestFields
            case .response:
                parameterSection
                responseFields
            }

            headerSection
            bodySection
        }
        .listStyle(.plain)
        .jettyScreen()
        .navigationTitle(kind.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var requestFields: some View {
        Section {
            sectionLabel("Request")
            chipRow(JettyModifierViewModel.methods, selected: viewModel.requestDraft.method.uppercased()) { method in
                viewModel.selectMethod(method)
            }
            TextField("Method", text: $viewModel.requestDraft.method)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            TextField("URL", text: $viewModel.requestDraft.url)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
        }
        .jettyCardRows()
    }

    private var parameterSection: some View {
        Section {
            sectionLabel("Parameters")
            if viewModel.responseDraft.parameters.isEmpty {
                Text("This endpoint has no parameters, so the response applies to every call.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ForEach($viewModel.responseDraft.parameters) { $rule in
                    HStack(spacing: 12) {
                        Text(rule.name)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .frame(maxWidth: 140, alignment: .leading)
                        TextField("Any", text: $rule.value)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                }
                Text("Leave a value empty to match every call to this endpoint.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .jettyCardRows()
    }

    private var responseFields: some View {
        Section {
            sectionLabel("Status")
            chipRow(JettyModifierViewModel.statusCodes, selected: String(viewModel.responseDraft.statusCode)) { code in
                viewModel.selectStatus(code)
            }
            TextField("Status code", text: viewModel.statusText)
                .keyboardType(.numberPad)
        }
        .jettyCardRows()
    }

    private var headerSection: some View {
        Section {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    headersExpanded.toggle()
                }
            } label: {
                HStack(spacing: 12) {
                    Text("Headers")
                        .font(.subheadline.weight(.semibold))
                    Spacer(minLength: 0)
                    Image(systemName: headersExpanded ? "chevron.up" : "chevron.down")
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(.primary)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color(.separator), lineWidth: 1.5)
                )
                .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Headers")
            .accessibilityValue(headersExpanded ? "Expanded" : "Collapsed")
            .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 8, trailing: 16))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            if headersExpanded {
                ForEach(viewModel.headers) { field in
                    HStack(spacing: 12) {
                        TextField("Name", text: viewModel.headerName(field.id))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .foregroundStyle(.cyan)
                        TextField("Value", text: viewModel.headerValue(field.id))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .foregroundStyle(.pink)
                    }
                }
                .onDelete(perform: viewModel.deleteHeaders)
                Button("Add header") {
                    viewModel.appendHeader()
                }
            }
        }
        .jettyCardRows()
    }

    private var bodySection: some View {
        Section {
            JettyJSONEditor(text: viewModel.bodyText, query: viewModel.search.query, matchIndex: viewModel.search.index)
                .jettyCardRows()
        } header: {
            VStack(alignment: .leading, spacing: 6) {
                Text("Body")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                bodySearch
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        Color(.secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
            }
            .font(.body)
            .textCase(nil)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                Color(.systemGroupedBackground)
                    .padding(.horizontal, -24)
            }
        }
    }

    private func sectionLabel(_ title: String) -> some View {
        Text(title)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .listRowInsets(EdgeInsets(top: 18, leading: 20, bottom: 4, trailing: 20))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }

    private var bodySearch: some View {
        JettySearchField(prompt: "Find in body", text: viewModel.bodyQueryText) {
            if viewModel.search.isActive {
                Text(viewModel.matchLabel)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(viewModel.matchCount == 0 ? Color.red : Color.secondary)
                Button(action: { viewModel.stepMatch(-1) }) {
                    Image(systemName: "chevron.up")
                }
                .disabled(viewModel.matchCount == 0)
                .accessibilityLabel("Previous match")
                Button(action: { viewModel.stepMatch(1) }) {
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

    private func resetResponse() {
        viewModel.resetResponse()
        toast.show("Headers and body restored")
    }

    private func chipRow(_ titles: [String], selected: String, action: @escaping (String) -> Void) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(titles, id: \.self) { title in
                JettyChip(title: title, isSelected: title == selected) {
                    action(title)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

private extension View {
    /// Inset card rows. The list itself is plain so the Body header can pin.
    func jettyCardRows() -> some View {
        listRowInsets(EdgeInsets(top: 10, leading: 32, bottom: 10, trailing: 32))
            .listRowBackground(
                Color(.secondarySystemGroupedBackground)
                    .padding(.horizontal, 16)
            )
    }
}
