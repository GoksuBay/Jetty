//
//  JettyCopyAction.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

/// Something about a call that can be put on the clipboard.
enum JettyCopyAction: Hashable {
    case curl
    case url
    case document(JettyExchange)

    var title: String {
        switch self {
        case .curl: JettyStrings.Common.copyCurl
        case .url: JettyStrings.Common.copyURL
        case let .document(exchange): JettyStrings.Payload.copy(exchange.payloadTitle)
        }
    }

    var symbol: String {
        switch self {
        case .curl: JettyImages.Common.copyCurl
        case .url: JettyImages.Common.copyURL
        case .document(.request): JettyImages.Common.copy
        case .document(.response): JettyImages.Common.copyFilled
        }
    }

    var confirmation: String {
        switch self {
        case .curl: JettyStrings.Common.curlCopied
        case .url: JettyStrings.Common.urlCopied
        case let .document(exchange): JettyStrings.Payload.copied(exchange.payloadTitle)
        }
    }

    func text(for record: JettyRecord) -> String {
        switch self {
        case .curl: JettyCurl.command(for: record)
        case .url: record.url
        case let .document(exchange): record.document(for: exchange)
        }
    }

    func perform(on record: JettyRecord, toast: JettyToastCenter) {
        JettyClipboard.copy(text(for: record))
        toast.show(confirmation)
    }
}
