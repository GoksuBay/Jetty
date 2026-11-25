//
//  JettyPayloadViewContracts.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

enum JettyPayloadViewContracts {
    enum Kind: Hashable {
        case request
        case response

        var title: String {
            switch self {
            case .request: JettyStrings.Payload.request
            case .response: JettyStrings.Payload.response
            }
        }

        func content(for record: JettyRecord) -> JettyPayloadContent {
            switch self {
            case .request: record.requestContent
            case .response: record.responseContent
            }
        }

        func document(for record: JettyRecord) -> String {
            content(for: record).plain
        }
    }

    struct Route: Hashable {
        let record: JettyRecord
        let kind: Kind
    }
}
