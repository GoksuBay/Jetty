//
//  JettyListViewModel.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Combine
import SwiftUI

enum JettyListMode: String, CaseIterable, Identifiable {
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

final class JettyListViewModel: ObservableObject {
    @Published var query = ""
    @Published var mode: JettyListMode = .filtered

    private let model: JettyInspectorModel
    private var observation: AnyCancellable?

    init(model: JettyInspectorModel) {
        self.model = model
        observation = model.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }
    }

    var records: [JettyRecord] {
        let source = mode == .filtered ? model.records : model.calls
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return source }
        return source.filter { record in
            record.pathText.localizedCaseInsensitiveContains(text)
                || record.url.localizedCaseInsensitiveContains(text)
                || record.method.localizedCaseInsensitiveContains(text)
                || record.statusText.localizedCaseInsensitiveContains(text)
        }
    }

    var canClear: Bool {
        !model.records.isEmpty
    }

    var sectionTitle: String {
        mode == .filtered ? "\(records.count) endpoints" : "\(records.count) requests"
    }

    var emptyTitle: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "No requests yet" : "No matching requests"
    }

    func allows(_ record: JettyRecord) -> Binding<Bool> {
        Binding(
            get: { [model] in model.isAllowed(record.endpointKey) },
            set: { [model] in model.setAllowed($0, endpoint: record.endpointKey) }
        )
    }

    func mark(for record: JettyRecord) -> String {
        let label = mode == .all ? record.modificationMark : model.activeModifierLabel(record.endpointKey)
        return label.map { "  ·  \($0)" } ?? ""
    }
}
