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
    let route: JettyModifierRoute

    @ObservedObject var model: JettyInspectorModel
    @State private var requestDraft: JettyRequestOverride
    @State private var responseDraft: JettyResponseOverride

    init(route: JettyModifierRoute, model: JettyInspectorModel) {
        self.route = route
        self.model = model
        let key = route.record.endpointKey
        var request = JettyModifiers.shared.requestOverride(for: key) ?? .seeded(from: route.record)
        request.body = JettyText.formattedBody(request.body)
        var response = JettyResponseOverride.draft(
            for: route.record,
            stored: JettyModifiers.shared.responseOverride(for: key)
        )
        response.body = JettyText.formattedBody(response.body)
        _requestDraft = State(initialValue: request)
        _responseDraft = State(initialValue: response)
    }

    var body: some View {
        let _ = model.modifierTick
        List {
            Section {
                switch route.kind {
                case .request:
                    Toggle("Use modified request", isOn: $requestDraft.enabled)
                        .tint(.green)
                    Text("The next call sends this method, URL, headers, and body.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                case .response:
                    Toggle("Use this response", isOn: $responseDraft.enabled)
                        .tint(.green)
                    Text("The app receives this status, headers, and body. The request is not sent. A parameter value limits it to that call.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if !model.isAllowed(route.record.endpointKey) {
                    Text("This endpoint is blocked. Allow it before the modifier can run.")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
                if route.kind == .request, responseDraft.enabled {
                    Text("A response mock is on, so the app still receives that response.")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
                if route.kind == .response, responseDraft.enabled, !responseDraft.delivers {
                    Text("Use a status code from 100 to 599.")
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }

            switch route.kind {
            case .request:
                requestFields
            case .response:
                parameterSection
                responseFields
            }

            headerSection
            bodySection
        }
        .listStyle(.insetGrouped)
        .navigationTitle(route.kind.title)
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: requestDraft) { draft in
            guard route.kind == .request else { return }
            JettyModifiers.shared.setRequest(draft, for: route.record.endpointKey)
        }
        .onChange(of: responseDraft) { draft in
            guard route.kind == .response else { return }
            JettyModifiers.shared.setResponse(draft, for: route.record.endpointKey)
        }
    }

    private var requestFields: some View {
        Section("Request") {
            chipRow(Self.methods, selected: requestDraft.method.uppercased()) { method in
                requestDraft.method = method
            }
            TextField("Method", text: $requestDraft.method)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            TextField("URL", text: $requestDraft.url)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
        }
    }

    private var parameterSection: some View {
        Section {
            if responseDraft.parameters.isEmpty {
                Text("This endpoint has no parameters, so the response applies to every call.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ForEach($responseDraft.parameters) { $rule in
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
        } header: {
            Text("Parameters")
        }
    }

    private var responseFields: some View {
        Section("Status") {
            chipRow(Self.statusCodes, selected: String(responseDraft.statusCode)) { code in
                responseDraft.statusCode = Int(code) ?? responseDraft.statusCode
            }
            TextField("Status code", text: statusText)
                .keyboardType(.numberPad)
        }
    }

    private var headerSection: some View {
        Section("Headers") {
            ForEach(activeHeaders) { field in
                HStack(spacing: 12) {
                    TextField("Name", text: headerName(field.id))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .foregroundStyle(.cyan)
                    TextField("Value", text: headerValue(field.id))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .foregroundStyle(.pink)
                }
            }
            .onDelete(perform: deleteHeaders)
            Button("Add header") {
                appendHeader()
            }
        }
    }

    private var bodySection: some View {
        Section("Body") {
            JettyJSONEditor(text: bodyText)
                .frame(minHeight: 220)
        }
    }

    private var activeHeaders: [JettyHeaderField] {
        route.kind == .request ? requestDraft.headers : responseDraft.headers
    }

    private var statusText: Binding<String> {
        Binding(
            get: { responseDraft.statusCode == 0 ? "" : String(responseDraft.statusCode) },
            set: { text in
                let digits = String(text.filter(\.isNumber).prefix(3))
                responseDraft.statusCode = Int(digits) ?? 0
            }
        )
    }

    private var bodyText: Binding<String> {
        Binding(
            get: { route.kind == .request ? requestDraft.body : responseDraft.body },
            set: { text in
                if route.kind == .request {
                    requestDraft.body = text
                } else {
                    responseDraft.body = text
                }
            }
        )
    }

    private func headerName(_ id: UUID) -> Binding<String> {
        Binding(
            get: { header(id)?.name ?? "" },
            set: { name in
                updateHeader(id) { $0.name = name }
            }
        )
    }

    private func headerValue(_ id: UUID) -> Binding<String> {
        Binding(
            get: { header(id)?.value ?? "" },
            set: { value in
                updateHeader(id) { $0.value = value }
            }
        )
    }

    private func header(_ id: UUID) -> JettyHeaderField? {
        activeHeaders.first { $0.id == id }
    }

    private func updateHeader(_ id: UUID, change: (inout JettyHeaderField) -> Void) {
        if route.kind == .request {
            guard let index = requestDraft.headers.firstIndex(where: { $0.id == id }) else { return }
            change(&requestDraft.headers[index])
        } else {
            guard let index = responseDraft.headers.firstIndex(where: { $0.id == id }) else { return }
            change(&responseDraft.headers[index])
        }
    }

    private func deleteHeaders(at offsets: IndexSet) {
        if route.kind == .request {
            requestDraft.headers.remove(atOffsets: offsets)
        } else {
            responseDraft.headers.remove(atOffsets: offsets)
        }
    }

    private func appendHeader() {
        let field = JettyHeaderField(id: UUID(), name: "", value: "")
        if route.kind == .request {
            requestDraft.headers.append(field)
        } else {
            responseDraft.headers.append(field)
        }
    }

    private func chipRow(_ titles: [String], selected: String, action: @escaping (String) -> Void) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(titles, id: \.self) { title in
                Button {
                    action(title)
                } label: {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(
                            title == selected ? Color.accentColor.opacity(0.16) : Color.secondary.opacity(0.12),
                            in: Capsule()
                        )
                        .foregroundStyle(title == selected ? Color.accentColor : Color.primary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
    }

    private static let methods = ["GET", "POST", "PUT", "PATCH", "DELETE"]
    private static let statusCodes = ["200", "201", "204", "400", "401", "403", "404", "409", "422", "500", "503"]
}
