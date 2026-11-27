//
//  JettyOverride.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

struct JettyHeaderField: Codable, Equatable, Hashable, Identifiable {
    var id: UUID
    var name: String
    var value: String
}

struct JettyRequestOverride: Codable, Equatable, Hashable {
    var enabled: Bool
    var method: String
    var url: String
    var headers: [JettyHeaderField]
    var body: String

    static func seeded(from record: JettyRecord) -> JettyRequestOverride {
        JettyRequestOverride(
            enabled: false,
            method: record.method,
            url: record.url,
            headers: record.requestHeaders.keys.sorted().map { name in
                JettyHeaderField(id: UUID(), name: name, value: record.requestHeaders[name] ?? "")
            },
            body: JettyOverrideText.editable(record.requestBody)
        )
    }
}

struct JettyParameterRule: Codable, Equatable, Hashable, Identifiable {
    var id: UUID
    var name: String
    var value: String

    var isWildcard: Bool {
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty || (text.hasPrefix("{") && text.hasSuffix("}") && text.count > 2)
    }
}

struct JettyResponseOverride: Codable, Equatable, Hashable {
    var enabled: Bool
    var statusCode: Int
    var headers: [JettyHeaderField]
    var body: String
    var parameters: [JettyParameterRule]

    // MARK: - Initialization
    init(
        enabled: Bool,
        statusCode: Int,
        headers: [JettyHeaderField],
        body: String,
        parameters: [JettyParameterRule] = []
    ) {
        self.enabled = enabled
        self.statusCode = statusCode
        self.headers = headers
        self.body = body
        self.parameters = parameters
    }

    var delivers: Bool {
        enabled && (100 ... 599).contains(statusCode)
    }

    /// A filled parameter must equal the call. An empty value matches every call.
    func matches(url: URL?) -> Bool {
        guard delivers else { return false }
        let rules = parameters.filter { !$0.isWildcard }
        guard !rules.isEmpty else { return true }
        guard let url else { return false }
        let actual = JettyEndpoint.parameterValues(in: url)
        return rules.allSatisfy { rule in
            actual[rule.name] == rule.value.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    var scopedValues: [String] {
        parameters.compactMap { rule in
            rule.isWildcard ? nil : rule.value.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    /// Puts this override's headers and body back on the captured response. The switch, status, and parameter rules stay.
    func restoringContent(from record: JettyRecord) -> JettyResponseOverride {
        let original = Self.seeded(from: record)
        var copy = self
        copy.headers = original.headers
        copy.body = original.body
        return copy
    }

    static func seeded(from record: JettyRecord) -> JettyResponseOverride {
        JettyResponseOverride(
            enabled: false,
            statusCode: record.statusCode ?? 200,
            headers: record.responseHeaders.keys.sorted().map { name in
                JettyHeaderField(id: UUID(), name: name, value: record.responseHeaders[name] ?? "")
            },
            body: JettyOverrideText.editable(record.responseBody),
            parameters: JettyEndpoint.parameters(in: record.url)
        )
    }

    static func draft(for record: JettyRecord, stored: JettyResponseOverride?) -> JettyResponseOverride {
        guard var stored else { return seeded(from: record) }
        stored.parameters = aligned(saved: stored.parameters, with: record.url)
        return stored
    }

    /// Keeps saved values and adds parameter names from this call so they can be edited.
    static func aligned(saved: [JettyParameterRule], with urlString: String) -> [JettyParameterRule] {
        let discovered = JettyEndpoint.parameters(in: urlString)
        guard !saved.isEmpty else {
            return discovered.map { JettyParameterRule(id: UUID(), name: $0.name, value: "") }
        }
        var result: [JettyParameterRule] = []
        var seen = Set<String>()
        for found in discovered {
            if let existing = saved.first(where: { $0.name == found.name }) {
                result.append(existing)
            } else {
                result.append(JettyParameterRule(id: UUID(), name: found.name, value: ""))
            }
            seen.insert(found.name)
        }
        for rule in saved where !seen.contains(rule.name) {
            result.append(rule)
        }
        return result
    }

    enum CodingKeys: String, CodingKey {
        case enabled, statusCode, headers, body, parameters
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        enabled = try container.decode(Bool.self, forKey: .enabled)
        statusCode = try container.decode(Int.self, forKey: .statusCode)
        headers = try container.decode([JettyHeaderField].self, forKey: .headers)
        body = try container.decode(String.self, forKey: .body)
        parameters = try container.decodeIfPresent([JettyParameterRule].self, forKey: .parameters) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(enabled, forKey: .enabled)
        try container.encode(statusCode, forKey: .statusCode)
        try container.encode(headers, forKey: .headers)
        try container.encode(body, forKey: .body)
        try container.encode(parameters, forKey: .parameters)
    }
}

enum JettyOverrideText {
    static func editable(_ text: String?) -> String {
        guard let text, !text.isEmpty, text != "—" else { return "" }
        let marker = "\n… truncated"
        guard text.hasSuffix(marker) else { return text }
        return String(text.dropLast(marker.count))
    }
}

enum JettyOverrideApplier {
    static func request(_ override: JettyRequestOverride, onto request: URLRequest) -> URLRequest {
        guard override.enabled else { return request }
        var copy = request
        let method = override.method.trimmingCharacters(in: .whitespacesAndNewlines)
        if !method.isEmpty {
            copy.httpMethod = method.uppercased()
        }
        let urlText = override.url.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: urlText) {
            let scheme = url.scheme?.lowercased()
            if scheme == "http" || scheme == "https" {
                copy.url = url
            }
        }
        replaceHeaders(on: &copy, with: fields(override.headers))
        if override.body.isEmpty {
            copy.httpBody = nil
        } else {
            copy.httpBody = Data(override.body.utf8)
        }
        return copy
    }

    static func response(_ override: JettyResponseOverride, url: URL) -> (HTTPURLResponse, Data)? {
        guard override.delivers else { return nil }
        let data = Data(override.body.utf8)
        var headers = fields(override.headers)
        let hasType = headers.keys.contains { $0.caseInsensitiveCompare("Content-Type") == .orderedSame }
        if !override.body.isEmpty, !hasType {
            headers["Content-Type"] = "application/json"
        }
        headers["Content-Length"] = String(data.count)
        guard let http = HTTPURLResponse(
            url: url,
            statusCode: override.statusCode,
            httpVersion: "HTTP/1.1",
            headerFields: headers
        ) else {
            return nil
        }
        return (http, data)
    }

    // MARK: - Private
    private static func replaceHeaders(on request: inout URLRequest, with headers: [String: String]) {
        for name in request.allHTTPHeaderFields?.keys ?? [:].keys {
            request.setValue(nil, forHTTPHeaderField: name)
        }
        for (name, value) in headers {
            request.setValue(value, forHTTPHeaderField: name)
        }
    }

    private static func fields(_ headers: [JettyHeaderField]) -> [String: String] {
        var result: [String: String] = [:]
        for field in headers {
            let name = field.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { continue }
            result[name] = field.value
        }
        return result
    }
}
