//
//  JettyListViewModel.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Combine
import Foundation

final class JettyListViewModel: ObservableObject {
    @Published var query = ""
    @Published var mode: JettyListViewContracts.Mode = .filtered

    func rows(in calls: [JettyRecord]) -> [JettyRecord] {
        let source = mode == .filtered ? calls.uniqueByEndpoint() : calls
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return source }
        return source.filter { record in
            record.pathText.localizedCaseInsensitiveContains(text)
                || record.url.localizedCaseInsensitiveContains(text)
                || record.method.localizedCaseInsensitiveContains(text)
                || record.statusText.localizedCaseInsensitiveContains(text)
        }
    }

    func sectionTitle(for rows: [JettyRecord]) -> String {
        mode == .filtered ? JettyStrings.List.endpoints(rows.count) : JettyStrings.List.requests(rows.count)
    }

    var emptyTitle: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? JettyStrings.Common.noRequestsYet
            : JettyStrings.List.noMatches
    }
}
