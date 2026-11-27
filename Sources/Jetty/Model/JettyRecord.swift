//
//  JettyRecord.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

struct JettyRecord: Codable, Equatable, Hashable, Identifiable {
    let id: UUID
    let date: Date
    let method: String
    let url: String
    let requestHeaders: [String: String]
    let requestBody: String?
    let statusCode: Int?
    let responseHeaders: [String: String]
    let responseBody: String?
    let errorDescription: String?
    let duration: TimeInterval
    let blocked: Bool
    /// Endpoint this call belongs to. Set when the sent URL was rewritten.
    let sourceEndpointKey: String?
    let requestModified: Bool
    let responseModified: Bool
    /// `URLError` code when the call failed. Wins over the HTTP status in the list.
    let urlErrorCode: Int?

    // MARK: - Initialization
    init(
        id: UUID,
        date: Date,
        method: String,
        url: String,
        requestHeaders: [String: String],
        requestBody: String?,
        statusCode: Int?,
        responseHeaders: [String: String],
        responseBody: String?,
        errorDescription: String?,
        duration: TimeInterval,
        blocked: Bool,
        sourceEndpointKey: String? = nil,
        requestModified: Bool = false,
        responseModified: Bool = false,
        urlErrorCode: Int? = nil
    ) {
        self.id = id
        self.date = date
        self.method = method
        self.url = url
        self.requestHeaders = requestHeaders
        self.requestBody = requestBody
        self.statusCode = statusCode
        self.responseHeaders = responseHeaders
        self.responseBody = responseBody
        self.errorDescription = errorDescription
        self.duration = duration
        self.blocked = blocked
        self.sourceEndpointKey = sourceEndpointKey
        self.requestModified = requestModified
        self.responseModified = responseModified
        self.urlErrorCode = urlErrorCode
    }

    // MARK: - Display

    var endpointKey: String {
        if let sourceEndpointKey, !sourceEndpointKey.isEmpty {
            return sourceEndpointKey
        }
        return JettyEndpoint.key(method: method, url: URL(string: url))
    }

    var pathText: String {
        if let sourceEndpointKey {
            let pieces = sourceEndpointKey.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
            if pieces.count == 2 {
                return String(pieces[1])
            }
        }
        let display = JettyEndpoint.displayPath(for: url)
        return display.isEmpty ? url : display
    }

    var statusText: String {
        if blocked {
            return "Blocked"
        }
        if urlErrorCode == URLError.Code.cancelled.rawValue {
            return JettyStrings.Common.cancelled
        }
        if urlErrorCode == URLError.Code.timedOut.rawValue {
            return JettyStrings.Common.timedOut
        }
        if let statusCode {
            return String(statusCode)
        }
        if errorDescription != nil {
            return JettyStrings.Common.failed
        }
        return "—"
    }

    var formattedDuration: String {
        if duration < 1 {
            return String(format: "%.0f ms", duration * 1000)
        }
        return String(format: "%.2f s", duration)
    }

    var modification: JettyModification {
        if responseModified {
            return .mock
        }
        if requestModified {
            return .edited
        }
        return .none
    }

    enum CodingKeys: String, CodingKey {
        case id, date, method, url, requestHeaders, requestBody, statusCode
        case responseHeaders, responseBody, errorDescription, duration, blocked
        case sourceEndpointKey, requestModified, responseModified, urlErrorCode
    }

    // MARK: - Codable

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        date = try container.decode(Date.self, forKey: .date)
        method = try container.decode(String.self, forKey: .method)
        url = try container.decode(String.self, forKey: .url)
        requestHeaders = try container.decode([String: String].self, forKey: .requestHeaders)
        requestBody = try container.decodeIfPresent(String.self, forKey: .requestBody)
        statusCode = try container.decodeIfPresent(Int.self, forKey: .statusCode)
        responseHeaders = try container.decode([String: String].self, forKey: .responseHeaders)
        responseBody = try container.decodeIfPresent(String.self, forKey: .responseBody)
        errorDescription = try container.decodeIfPresent(String.self, forKey: .errorDescription)
        duration = try container.decode(TimeInterval.self, forKey: .duration)
        blocked = try container.decode(Bool.self, forKey: .blocked)
        sourceEndpointKey = try container.decodeIfPresent(String.self, forKey: .sourceEndpointKey)
        requestModified = try container.decodeIfPresent(Bool.self, forKey: .requestModified) ?? false
        responseModified = try container.decodeIfPresent(Bool.self, forKey: .responseModified) ?? false
        urlErrorCode = try container.decodeIfPresent(Int.self, forKey: .urlErrorCode)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(date, forKey: .date)
        try container.encode(method, forKey: .method)
        try container.encode(url, forKey: .url)
        try container.encode(requestHeaders, forKey: .requestHeaders)
        try container.encodeIfPresent(requestBody, forKey: .requestBody)
        try container.encodeIfPresent(statusCode, forKey: .statusCode)
        try container.encode(responseHeaders, forKey: .responseHeaders)
        try container.encodeIfPresent(responseBody, forKey: .responseBody)
        try container.encodeIfPresent(errorDescription, forKey: .errorDescription)
        try container.encode(duration, forKey: .duration)
        try container.encode(blocked, forKey: .blocked)
        try container.encodeIfPresent(sourceEndpointKey, forKey: .sourceEndpointKey)
        try container.encode(requestModified, forKey: .requestModified)
        try container.encode(responseModified, forKey: .responseModified)
        try container.encodeIfPresent(urlErrorCode, forKey: .urlErrorCode)
    }
}

enum JettyModification: Equatable {
    case none
    case edited
    case mock
}

extension Array where Element == JettyRecord {
    /// Keeps the first call for each endpoint. The list is already newest first.
    func uniqueByEndpoint() -> [JettyRecord] {
        var seen: Set<String> = []
        return filter { seen.insert($0.endpointKey).inserted }
    }
}
