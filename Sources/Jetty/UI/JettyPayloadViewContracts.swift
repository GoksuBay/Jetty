//
//  JettyPayloadViewContracts.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

enum JettyPayloadViewContracts {
    typealias Kind = JettyExchange

    struct Route: Hashable {
        let record: JettyRecord
        let kind: Kind
    }
}

extension JettyExchange {
    var payloadTitle: String {
        switch self {
        case .request: JettyStrings.Payload.request
        case .response: JettyStrings.Payload.response
        }
    }

    /// Title of the action that opens this side of a call.
    var seeTitle: String {
        switch self {
        case .request: JettyStrings.Common.seeRequest
        case .response: JettyStrings.Common.seeResponse
        }
    }

    var seeSymbol: String {
        switch self {
        case .request: JettyImages.Common.seeRequest
        case .response: JettyImages.Common.seeResponse
        }
    }
}
