//
//  JettyListViewContracts.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

enum JettyListViewContracts {
    enum Mode: String, CaseIterable, Identifiable {
        case filtered
        case all
        case modified

        var id: String { rawValue }

        var title: String {
            switch self {
            case .filtered: JettyStrings.List.filtered
            case .all: JettyStrings.List.all
            case .modified: JettyStrings.List.modified
            }
        }
    }
}
