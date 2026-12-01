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

    private var dirty = false
    private var saveWork: DispatchWorkItem?
    private let saveDelay: TimeInterval = 0.4

    static let methods = JettyHTTPMethod.allCases.map(\.rawValue)
    static let statusCodes = [200, 201, 204, 400, 401, 403, 404, 409, 422, 500, 503].map(String.init)

    // MARK: - Initialization
    init(route: JettyModifierViewContracts.Route) {
        self.record = route.record
        self.kind = route.kind
        var request = JettyModifiers.shared.requestOverride(for: route.record.endpointKey) ?? .seeded(from: route.record)
        request.body = JettyText.prettyJSON(request.body)
        var response = JettyResponseOverride.draft(
            for: route.record,
            stored: JettyModifiers.shared.responseOverride(for: route.record.endpointKey)
        )
        response.body = JettyText.prettyJSON(response.body)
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
            JettyModifiers.shared.setRequest(requestDraft, for: record.endpointKey)
        case .response:
            JettyModifiers.shared.setResponse(responseDraft, for: record.endpointKey)
        }
    }

    var requestBlockedByMock: Bool {
        kind == .request && responseDraft.enabled
    }

    var responseStatusInvalid: Bool {
        kind == .response && responseDraft.enabled && !responseDraft.delivers
    }

    var headers: [JettyHeaderField] {
        draftHeaders
    }

    var matchCount: Int {
        search.count(in: draftBody)
    }

    var matchLabel: String {
        search.label(in: draftBody)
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
            get: { self.draftBody },
            set: { self.draftBody = $0 }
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
        search.step(delta, in: draftBody)
    }

    func clearSearch() {
        search.clear()
    }

    func resetResponse() {
        var restored = responseDraft.restoringContent(from: record)
        restored.body = JettyText.prettyJSON(restored.body)
        responseDraft = restored
        search.clear()
    }

    func deleteHeaders(at offsets: IndexSet) {
        draftHeaders.remove(atOffsets: offsets)
    }

    func appendHeader() {
        draftHeaders.append(JettyHeaderField(id: UUID(), name: "", value: ""))
    }

    // MARK: - Private
    /// Headers of the side this screen edits.
    private var draftHeaders: [JettyHeaderField] {
        get { kind == .request ? requestDraft.headers : responseDraft.headers }
        set {
            switch kind {
            case .request: requestDraft.headers = newValue
            case .response: responseDraft.headers = newValue
            }
        }
    }

    /// Body of the side this screen edits.
    private var draftBody: String {
        get { kind == .request ? requestDraft.body : responseDraft.body }
        set {
            switch kind {
            case .request: requestDraft.body = newValue
            case .response: responseDraft.body = newValue
            }
        }
    }

    private func noteChange() {
        dirty = true
        saveWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.flush()
        }
        saveWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + saveDelay, execute: work)
    }

    private func header(_ id: UUID) -> JettyHeaderField? {
        draftHeaders.first { $0.id == id }
    }

    private func updateHeader(_ id: UUID, change: (inout JettyHeaderField) -> Void) {
        guard let index = draftHeaders.firstIndex(where: { $0.id == id }) else { return }
        change(&draftHeaders[index])
    }
}
