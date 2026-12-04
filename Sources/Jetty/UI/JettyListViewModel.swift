//
//  JettyListViewModel.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Combine
import Foundation

struct JettyListEntry: Identifiable, Equatable {
    let record: JettyRecord
    /// Set while the call has not finished.
    let liveStatus: String?

    var id: UUID { record.id }

    var statusText: String {
        liveStatus ?? record.statusText
    }
}

final class JettyListViewModel: ObservableObject {
    @Published var query = ""
    @Published var mode: JettyListViewContracts.Mode = .filtered

    func rows(in calls: [JettyRecord], live: [JettyLiveCall]) -> [JettyListEntry] {
        let source = merged(calls: calls, live: live)
        let text = query.trimmed
        guard !text.isEmpty else { return source }
        return source.filter { entry in
            entry.record.pathText.localizedCaseInsensitiveContains(text)
                || entry.record.url.localizedCaseInsensitiveContains(text)
                || entry.record.method.localizedCaseInsensitiveContains(text)
                || entry.statusText.localizedCaseInsensitiveContains(text)
        }
    }

    func sectionTitle(for count: Int) -> String {
        switch mode {
        case .filtered: JettyStrings.List.endpoints(count)
        case .all: JettyStrings.List.requests(count)
        case .modified: JettyStrings.List.modified(count)
        }
    }

    var emptyTitle: String {
        if !query.trimmed.isEmpty {
            return JettyStrings.List.noMatches
        }
        return mode == .modified ? JettyStrings.List.noModified : JettyStrings.Common.noRequestsYet
    }

    var emptyMessage: String {
        if !query.trimmed.isEmpty {
            return JettyStrings.List.noMatchesHint
        }
        return mode == .modified ? JettyStrings.List.noModifiedHint : JettyStrings.List.noRequestsHint
    }

    var emptySymbol: String {
        if !query.trimmed.isEmpty {
            return JettyImages.List.noMatches
        }
        return mode == .modified ? JettyImages.List.noModified : JettyImages.Common.network
    }

    // MARK: - Private
    private func merged(calls: [JettyRecord], live: [JettyLiveCall]) -> [JettyListEntry] {
        let storedIDs = Set(calls.map(\.id))
        let liveEntries = live
            .filter { !storedIDs.contains($0.id) }
            .map { JettyListEntry(record: $0.record, liveStatus: $0.statusText) }
        let entries = liveEntries + calls.map { JettyListEntry(record: $0, liveStatus: nil) }
        switch mode {
        case .filtered:
            var seen: Set<String> = []
            return entries.filter { seen.insert($0.record.endpointKey).inserted }
        case .all:
            return entries
        case .modified:
            return entries.filter { $0.record.blocked || $0.record.responseModified }
        }
    }
}
