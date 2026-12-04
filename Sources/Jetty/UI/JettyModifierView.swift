//
//  JettyModifierView.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI

struct JettyModifierView: View {
    @ObservedObject var model: JettyInspectorModel
    @StateObject private var viewModel: JettyModifierViewModel
    @EnvironmentObject private var toast: JettyToastCenter
    @State private var headersExpanded = true

    // MARK: - Initialization
    init(route: JettyModifierViewContracts.Route, model: JettyInspectorModel) {
        self.model = model
        _viewModel = StateObject(wrappedValue: JettyModifierViewModel(route: route))
    }

    private var kind: JettyModifierViewContracts.Kind { viewModel.kind }

    // MARK: - Body

    var body: some View {
        List {
            Section {
                switch kind {
                case .request:
                    Toggle(JettyStrings.Modifier.useRequest, isOn: $viewModel.requestDraft.enabled)
                        .tint(.green)
                    JettyNote(text: JettyStrings.Modifier.requestNote)
                case .response:
                    Toggle(JettyStrings.Modifier.useResponse, isOn: $viewModel.responseDraft.enabled)
                        .tint(.green)
                    JettyNote(text: JettyStrings.Modifier.responseNote)
                    Button(action: resetResponse) {
                        Label(JettyStrings.Modifier.reset, systemImage: JettyImages.Modifier.reset)
                    }
                }
                if !model.isAllowed(viewModel.record.endpointKey) {
                    JettyBlockedNote(text: JettyStrings.Modifier.blocked) {
                        model.setAllowed(true, endpoint: viewModel.record.endpointKey)
                    }
                }
                if viewModel.requestBlockedByMock {
                    JettyNote(text: JettyStrings.Modifier.mockOn, color: .orange)
                }
                if viewModel.responseStatusInvalid {
                    JettyNote(text: JettyStrings.Modifier.invalidStatus, color: .red)
                }
            }
            .jettyCardRows()

            switch kind {
            case .request:
                requestFields
            case .response:
                if model.hasParameters(viewModel.record) {
                    parameterSection
                }
                responseFields
            }

            headerSection
            bodySection
        }
        .listStyle(.plain)
        .jettyScreen()
        .jettyNavigationTitle(kind.modifierTitle)
        .onDisappear { viewModel.flush() }
    }

    // MARK: - Subviews

    private var requestFields: some View {
        Section {
            JettySectionLabel(title: JettyStrings.Modifier.request)
            JettyChipRow(titles: JettyModifierViewModel.methods, selected: viewModel.requestDraft.method.uppercased()) { method in
                viewModel.selectMethod(method)
            }
            labeledField(JettyStrings.Modifier.method) {
                TextField(JettyStrings.Modifier.method, text: $viewModel.requestDraft.method)
                    .jettyTyping()
            }
            labeledField(JettyStrings.Modifier.url) {
                TextField(JettyStrings.Modifier.url, text: $viewModel.requestDraft.url)
                    .jettyTyping()
                    .keyboardType(.URL)
            }
        }
        .jettyCardRows()
    }

    private var parameterSection: some View {
        Section {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(JettyStrings.Modifier.onlyThisParameter)
                    Text(model.parameterLockNote(for: viewModel.record))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Toggle(
                    JettyStrings.Modifier.onlyThisParameter,
                    isOn: model.parameterLockBinding(for: viewModel.record)
                )
                .labelsHidden()
                .tint(.green)
            }
            ForEach(model.parameterFields(for: viewModel.record), id: \.name) { rule in
                HStack(spacing: 12) {
                    Text(rule.name)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .frame(maxWidth: 140, alignment: .leading)
                    TextField(
                        JettyStrings.Modifier.value,
                        text: model.parameterValueBinding(for: viewModel.record, name: rule.name)
                    )
                    .jettyTyping()
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Color(.separator), lineWidth: 1.5)
                    )
                }
            }
        }
        .jettyCardRows()
    }

    private var responseFields: some View {
        Section {
            JettySectionLabel(title: JettyStrings.Modifier.status)
            JettyChipRow(titles: JettyModifierViewModel.statusCodes, selected: String(viewModel.responseDraft.statusCode)) { code in
                viewModel.selectStatus(code)
            }
            labeledField(JettyStrings.Modifier.statusCode) {
                TextField(JettyStrings.Modifier.statusCode, text: viewModel.statusText)
                    .keyboardType(.numberPad)
            }
        }
        .jettyCardRows()
    }

    private func labeledField<Field: View>(_ title: String, @ViewBuilder field: () -> Field) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 96, alignment: .leading)
            field()
                .font(.system(.body, design: .monospaced))
        }
    }

    private var headerSection: some View {
        Section {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    headersExpanded.toggle()
                }
            } label: {
                HStack(spacing: 12) {
                    Text(JettyStrings.Modifier.headers)
                        .font(.subheadline.weight(.semibold))
                    Spacer(minLength: 0)
                    Image(systemName: headersExpanded ? JettyImages.Common.chevronUp : JettyImages.Common.chevronDown)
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
            .accessibilityLabel(JettyStrings.Modifier.headers)
            .accessibilityValue(headersExpanded ? JettyStrings.Modifier.expanded : JettyStrings.Modifier.collapsed)
            .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 8, trailing: 16))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            if headersExpanded {
                ForEach(viewModel.headers) { field in
                    HStack(spacing: 12) {
                        TextField(JettyStrings.Modifier.name, text: viewModel.headerName(field.id))
                            .jettyTyping()
                            .foregroundStyle(.cyan)
                        TextField(JettyStrings.Modifier.value, text: viewModel.headerValue(field.id))
                            .jettyTyping()
                            .foregroundStyle(.pink)
                    }
                }
                .onDelete(perform: viewModel.deleteHeaders)
                Button(JettyStrings.Modifier.addHeader) {
                    viewModel.appendHeader()
                }
            }
        }
        .jettyCardRows()
    }

    private var bodySection: some View {
        Section {
            JettyJSONEditor(
                text: viewModel.bodyText,
                query: viewModel.search.query,
                matchIndex: viewModel.search.index,
                onFinish: viewModel.flush
            )
                .jettyCardRows()
        } header: {
            VStack(alignment: .leading, spacing: 6) {
                JettyNote(text: JettyStrings.Modifier.body)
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

    private var bodySearch: some View {
        JettySearchField(prompt: JettyStrings.Modifier.findInBody, text: viewModel.bodyQueryText) {
            JettyMatchControls(
                isActive: viewModel.search.isActive,
                count: viewModel.matchCount,
                label: viewModel.matchLabel,
                step: viewModel.stepMatch,
                clear: viewModel.clearSearch
            )
        }
        .buttonStyle(.borderless)
    }

    // MARK: - Private
    private func resetResponse() {
        viewModel.resetResponse()
        toast.show(JettyStrings.Modifier.restored)
    }
}
