//
//  JettyPayloadView.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI

enum JettyPayloadKind: Hashable {
    case request
    case response

    var title: String {
        switch self {
        case .request: "Request"
        case .response: "Response"
        }
    }

    func document(for record: JettyRecord) -> String {
        switch self {
        case .request: record.requestDocument
        case .response: record.responseDocument
        }
    }
}

struct JettyPayloadRoute: Hashable {
    let record: JettyRecord
    let kind: JettyPayloadKind
}

struct JettyPayloadView: View {
    let record: JettyRecord
    let kind: JettyPayloadKind

    @EnvironmentObject private var toast: JettyToastCenter

    private var document: String {
        kind.document(for: record)
    }

    private var intro: String {
        let marker = "\nHeaders\n"
        guard let range = document.range(of: marker) else { return document }
        return String(document[..<range.upperBound])
    }

    private var headers: [String: String] {
        kind == .request ? record.requestHeaders : record.responseHeaders
    }

    private var bodyText: String {
        let marker = "\nBody\n"
        guard let range = document.range(of: marker, options: .backwards) else { return "" }
        return String(document[range.upperBound...])
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(intro)
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(.primary)
                Text(JettyHeaderHighlight.attributed(headers))
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("\nBody\n")
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(.primary)
                Text(JettyJSONHighlight.attributed(bodyText))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .textSelection(.enabled)
            .padding(.horizontal, 20)
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(.systemBackground))
        .navigationTitle(kind.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    JettyClipboard.copy(document)
                    toast.show("\(kind.title) copied")
                } label: {
                    Image(systemName: "doc.on.doc")
                }
                .accessibilityLabel("Copy \(kind.title)")
            }
        }
    }
}
