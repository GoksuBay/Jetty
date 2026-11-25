//
//  JettyDetailViewModel.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Combine
import SwiftUI

final class JettyDetailViewModel: ObservableObject {
    let record: JettyRecord

    private let model: JettyInspectorModel
    private var observation: AnyCancellable?

    init(record: JettyRecord, model: JettyInspectorModel) {
        self.record = record
        self.model = model
        observation = model.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }
    }

    var showsEdited: Bool {
        model.requestOverrideEnabled(record.endpointKey)
    }

    var showsMock: Bool {
        model.responseOverrideEnabled(record.endpointKey)
    }

    var requestDetail: String {
        showsEdited ? "On" : "Off"
    }

    var responseDetail: String {
        model.responseModifierDetail(record.endpointKey)
    }

    var historyCount: Int {
        model.history(for: record.endpointKey).count
    }

    var allowed: Binding<Bool> {
        Binding(
            get: { [model] in model.isAllowed(self.record.endpointKey) },
            set: { [model] in model.setAllowed($0, endpoint: self.record.endpointKey) }
        )
    }
}
