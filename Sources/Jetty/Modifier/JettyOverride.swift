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

    static func fields(from headers: [String: String]) -> [JettyHeaderField] {
        headers.keys.sorted().map { name in
            JettyHeaderField(id: UUID(), name: name, value: headers[name] ?? "")
        }
    }
}

extension Array where Element == JettyHeaderField {
    /// Rows without a name are skipped.
    var dictionary: [String: String] {
        reduce(into: [:]) { result, field in
            let name = field.name.trimmed
            guard !name.isEmpty else { return }
            result[name] = field.value
        }
    }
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
            headers: JettyHeaderField.fields(from: record.requestHeaders),
            body: record.requestBody ?? ""
        )
    }
}

struct JettyParameterRule: Codable, Equatable, Hashable, Identifiable {
    var id: UUID
    var name: String
    var value: String

    var isWildcard: Bool {
        let text = value.trimmed
        return text.isEmpty || text.placeholderName != nil
    }
}

extension Array where Element == JettyParameterRule {
    /// Dolu bir değer yalnız o çağrıya uyar. Boş değer bütün çağrıları geçer.
    func matches(url: URL?) -> Bool {
        let rules = filter { !$0.isWildcard }
        guard !rules.isEmpty else { return true }
        guard let url else { return false }
        let actual = JettyEndpoint.parameterValues(in: url)
        return rules.allSatisfy { rule in
            actual[rule.name] == rule.value.trimmed
        }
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
        enabled && JettyHTTP.validStatusCodes.contains(statusCode)
    }

    /// Dolu bir parametre çağrıdaki değerle aynı olmalı. Boş değer her çağrıya uyar.
    func matches(url: URL?) -> Bool {
        guard delivers else { return false }
        return parameters.matches(url: url)
    }

    var scopedValues: [String] {
        parameters.compactMap { rule in
            rule.isWildcard ? nil : rule.value.trimmed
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
            statusCode: record.statusCode ?? JettyHTTP.defaultStatusCode,
            headers: JettyHeaderField.fields(from: record.responseHeaders),
            body: record.responseBody ?? "",
            parameters: JettyEndpoint.parameters(in: record.url).map {
                JettyParameterRule(id: $0.id, name: $0.name, value: "")
            }
        )
    }

    static func draft(for record: JettyRecord, stored: JettyResponseOverride?) -> JettyResponseOverride {
        guard var stored else {
            var seeded = seeded(from: record)
            if let rules = JettyParameterLocks.shared.appliedRules(for: record.endpointKey) {
                seeded.parameters = rules
            }
            return seeded
        }
        if let rules = JettyParameterLocks.shared.appliedRules(for: record.endpointKey) {
            stored.parameters = aligned(saved: rules, with: record.url)
        } else {
            stored.parameters = aligned(saved: stored.parameters, with: record.url)
        }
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

enum JettyOverrideApplier {
    static func request(_ override: JettyRequestOverride, onto request: URLRequest) -> URLRequest {
        guard override.enabled else { return request }
        var copy = request
        let method = override.method.trimmed
        if !method.isEmpty {
            copy.httpMethod = method.uppercased()
        }
        if let url = URL(string: override.url.trimmed), JettyHTTP.supports(url) {
            copy.url = url
        }
        replaceHeaders(on: &copy, with: override.headers.dictionary)
        copy.httpBody = override.body.isEmpty ? nil : Data(override.body.utf8)
        return copy
    }

    static func response(_ override: JettyResponseOverride, url: URL) -> (HTTPURLResponse, Data)? {
        guard override.delivers else { return nil }
        let data = Data(override.body.utf8)
        var headers = override.headers.dictionary
        let hasType = headers.keys.contains { $0.caseInsensitiveCompare(JettyHTTP.Header.contentType) == .orderedSame }
        if !override.body.isEmpty, !hasType {
            headers[JettyHTTP.Header.contentType] = JettyHTTP.Header.json
        }
        headers[JettyHTTP.Header.contentLength] = String(data.count)
        guard let http = HTTPURLResponse(
            url: url,
            statusCode: override.statusCode,
            httpVersion: JettyHTTP.version,
            headerFields: headers
        ) else {
            return nil
        }
        return (http, data)
    }

    // MARK: - Private
    private static func replaceHeaders(on request: inout URLRequest, with headers: [String: String]) {
        for name in (request.allHTTPHeaderFields ?? [:]).keys {
            request.setValue(nil, forHTTPHeaderField: name)
        }
        for (name, value) in headers {
            request.setValue(value, forHTTPHeaderField: name)
        }
    }
}
