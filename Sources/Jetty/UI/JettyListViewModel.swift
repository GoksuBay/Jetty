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
    let isLive: Bool
    let percent: Int?

    var id: UUID { record.id }

    var statusText: String {
        guard isLive else { return record.statusText }
        if let percent {
            return JettyStrings.List.sendingPercent(percent)
        }
        return JettyStrings.List.sending
    }
}

final class JettyListViewModel: ObservableObject {
    @Published var query = ""
    @Published var mode: JettyListViewContracts.Mode = .filtered

    func rows(in calls: [JettyRecord], live: [JettyLiveCall]) -> [JettyListEntry] {
        let source = merged(calls: calls, live: live)
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return source }
        return source.filter { entry in
            entry.record.pathText.localizedCaseInsensitiveContains(text)
                || entry.record.url.localizedCaseInsensitiveContains(text)
                || entry.record.method.localizedCaseInsensitiveContains(text)
                || entry.statusText.localizedCaseInsensitiveContains(text)
        }
    }

    func sectionTitle(for count: Int) -> String {
        mode == .filtered ? JettyStrings.List.endpoints(count) : JettyStrings.List.requests(count)
    }

    var emptyTitle: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? JettyStrings.Common.noRequestsYet
            : JettyStrings.List.noMatches
    }

    // MARK: - Private
    private func merged(calls: [JettyRecord], live: [JettyLiveCall]) -> [JettyListEntry] {
        let storedIDs = Set(calls.map(\.id))
        let liveEntries = live
            .filter { !storedIDs.contains($0.id) }
            .map { JettyListEntry(record: $0.record, isLive: true, percent: $0.percent) }
        switch mode {
        case .filtered:
            var seen: Set<String> = []
            let finished = calls.map { JettyListEntry(record: $0, isLive: false, percent: nil) }
            return (liveEntries + finished).filter { seen.insert($0.record.endpointKey).inserted }
        case .all:
            let finished = calls.map { JettyListEntry(record: $0, isLive: false, percent: nil) }
            return liveEntries + finished
        }
    }
}
