//
//  JettyModifierViewModel.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI

final class JettyModifierViewModel: ObservableObject {
    let record: JettyRecord
    let kind: JettyModifierViewContracts.Kind

    @Published var requestDraft: JettyRequestOverride {
        didSet { noteChange() }
    }

    @Published var responseDraft: JettyResponseOverride {
        didSet { noteChange() }
    }

    @Published var search = JettyTextSearch()

    private var isPersisting = false
    private var dirty = false
    private var saveWork: DispatchWorkItem?
    private let saveDelay: TimeInterval = 0.4

    static let methods = ["GET", "POST", "PUT", "PATCH", "DELETE"]
    static let statusCodes = ["200", "201", "204", "400", "401", "403", "404", "409", "422", "500", "503"]

    // MARK: - Initialization
    init(route: JettyModifierViewContracts.Route) {
        self.record = route.record
        self.kind = route.kind
        var request = JettyModifiers.shared.requestOverride(for: route.record.endpointKey) ?? .seeded(from: route.record)
        request.body = JettyText.formattedBody(request.body)
        var response = JettyResponseOverride.draft(
            for: route.record,
            stored: JettyModifiers.shared.responseOverride(for: route.record.endpointKey)
        )
        response.body = JettyText.formattedBody(response.body)
        requestDraft = request
        responseDraft = response
    }

    // MARK: - Lifecycle
    deinit {
        flush()
    }

    /// Writes a pending edit immediately. Typing waits, then this runs on its own.
    func flush() {
        saveWork?.cancel()
        saveWork = nil
        guard dirty else { return }
        dirty = false
        switch kind {
        case .request:
            persistRequest()
        case .response:
            persistResponse()
        }
    }

    private func noteChange() {
        guard !isPersisting else { return }
        dirty = true
        saveWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.flush()
        }
        saveWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + saveDelay, execute: work)
    }

    var requestBlockedByMock: Bool {
        kind == .request && responseDraft.enabled
    }

    var responseStatusInvalid: Bool {
        kind == .response && responseDraft.enabled && !responseDraft.delivers
    }

    var headers: [JettyHeaderField] {
        kind == .request ? requestDraft.headers : responseDraft.headers
    }

    var body: String {
        kind == .request ? requestDraft.body : responseDraft.body
    }

    var matchCount: Int {
        search.count(in: body)
    }

    var matchLabel: String {
        search.label(in: body)
    }

    var bodyQueryText: Binding<String> {
        Binding(
            get: { self.search.query },
            set: { self.search.updateQuery($0) }
        )
    }

    var statusText: Binding<String> {
        Binding(
            get: { self.responseDraft.statusCode == 0 ? "" : String(self.responseDraft.statusCode) },
            set: { text in
                let digits = String(text.filter(\.isNumber).prefix(3))
                self.responseDraft.statusCode = Int(digits) ?? 0
            }
        )
    }

    var bodyText: Binding<String> {
        Binding(
            get: { self.body },
            set: { text in
                if self.kind == .request {
                    self.requestDraft.body = text
                } else {
                    self.responseDraft.body = text
                }
            }
        )
    }

    func headerName(_ id: UUID) -> Binding<String> {
        Binding(
            get: { self.header(id)?.name ?? "" },
            set: { name in self.updateHeader(id) { $0.name = name } }
        )
    }

    func headerValue(_ id: UUID) -> Binding<String> {
        Binding(
            get: { self.header(id)?.value ?? "" },
            set: { value in self.updateHeader(id) { $0.value = value } }
        )
    }

    func selectMethod(_ method: String) {
        requestDraft.method = method
    }

    func selectStatus(_ code: String) {
        responseDraft.statusCode = Int(code) ?? responseDraft.statusCode
    }

    func stepMatch(_ delta: Int) {
        search.step(delta, in: body)
    }

    func clearSearch() {
        search.clear()
    }

    func resetResponse() {
        var restored = responseDraft.restoringContent(from: record)
        restored.body = JettyText.formattedBody(restored.body)
        responseDraft = restored
        search.clear()
    }

    func deleteHeaders(at offsets: IndexSet) {
        if kind == .request {
            requestDraft.headers.remove(atOffsets: offsets)
        } else {
            responseDraft.headers.remove(atOffsets: offsets)
        }
    }

    func appendHeader() {
        let field = JettyHeaderField(id: UUID(), name: "", value: "")
        if kind == .request {
            requestDraft.headers.append(field)
        } else {
            responseDraft.headers.append(field)
        }
    }

    // MARK: - Private
    private func header(_ id: UUID) -> JettyHeaderField? {
        headers.first { $0.id == id }
    }

    private func updateHeader(_ id: UUID, change: (inout JettyHeaderField) -> Void) {
        if kind == .request {
            guard let index = requestDraft.headers.firstIndex(where: { $0.id == id }) else { return }
            change(&requestDraft.headers[index])
        } else {
            guard let index = responseDraft.headers.firstIndex(where: { $0.id == id }) else { return }
            change(&responseDraft.headers[index])
        }
    }

    private func persistRequest() {
        guard kind == .request, !isPersisting else { return }
        isPersisting = true
        JettyModifiers.shared.setRequest(requestDraft, for: record.endpointKey)
        isPersisting = false
    }

    private func persistResponse() {
        guard kind == .response, !isPersisting else { return }
        isPersisting = true
        JettyModifiers.shared.setResponse(responseDraft, for: record.endpointKey)
        isPersisting = false
    }
}
