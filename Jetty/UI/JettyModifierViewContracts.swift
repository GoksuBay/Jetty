//
//  JettyModifierViewContracts.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

enum JettyModifierViewContracts {
    enum Kind: Hashable {
        case request
        case response

        var title: String {
            switch self {
            case .request: JettyStrings.Modifier.requestTitle
            case .response: JettyStrings.Modifier.responseTitle
            }
        }
    }

    struct Route: Hashable {
        let record: JettyRecord
        let kind: Kind
    }
}
