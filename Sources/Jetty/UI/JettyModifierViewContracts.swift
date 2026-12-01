//
//  JettyModifierViewContracts.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

enum JettyModifierViewContracts {
    typealias Kind = JettyExchange

    struct Route: Hashable {
        let record: JettyRecord
        let kind: Kind
    }
}

extension JettyExchange {
    var modifierTitle: String {
        switch self {
        case .request: JettyStrings.Modifier.requestTitle
        case .response: JettyStrings.Modifier.responseTitle
        }
    }
}
