//
//  JettyCurl.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

enum JettyText {
    static func headers(_ headers: [String: String]) -> String {
        guard !headers.isEmpty else { return JettyStrings.Common.placeholder }
        return headers.keys.sorted().map { "\($0): \(headers[$0] ?? "")" }.joined(separator: "\n")
    }

    static func displayBody(_ text: String?) -> String {
        guard let text, !text.isEmpty else { return JettyStrings.Common.placeholder }
        return prettyJSON(text)
    }

    /// Pretty-prints JSON. Other text is unchanged.
    static func prettyJSON(_ text: String) -> String {
        if let rendered = serializedJSON(text) {
            return rendered
        }
        let trimmed = text.trimmed
        guard trimmed.first == "{" || trimmed.first == "[" else { return text }
        return loosePretty(trimmed)
    }

    // MARK: - Private

    private static func serializedJSON(_ text: String) -> String? {
        guard let data = text.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data),
              JSONSerialization.isValidJSONObject(object),
              let pretty = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]),
              let rendered = String(data: pretty, encoding: .utf8) else {
            return nil
        }
        return rendered
    }

    /// Breaks after commas when the body is not complete JSON, such as a response cut off by the server.
    private static func loosePretty(_ text: String) -> String {
        var output = ""
        var indent = 0
        var inString = false
        var escaped = false
        var index = text.startIndex

        while index < text.endIndex {
            let character = text[index]
            if inString {
                output.append(character)
                if escaped {
                    escaped = false
                } else if character == "\\" {
                    escaped = true
                } else if character == "\"" {
                    inString = false
                }
                index = text.index(after: index)
                continue
            }
            if character.isWhitespace {
                index = text.index(after: index)
                continue
            }
            switch character {
            case "\"":
                inString = true
                output.append(character)
            case "{", "[":
                output.append(character)
                indent += 1
                output.append("\n")
                output.append(String(repeating: "  ", count: indent))
            case "}", "]":
                indent = max(indent - 1, 0)
                output.append("\n")
                output.append(String(repeating: "  ", count: indent))
                output.append(character)
            case ",":
                output.append(character)
                output.append("\n")
                output.append(String(repeating: "  ", count: indent))
            case ":":
                output.append(" : ")
            default:
                output.append(character)
            }
            index = text.index(after: index)
        }
        return output
    }
}

enum JettyCurl {
    static func command(for record: JettyRecord) -> String {
        var lines = ["curl -X \(record.method) \(shellQuoted(record.url))"]
        for name in record.requestHeaders.keys.sorted() {
            let header = "\(name): \(record.requestHeaders[name] ?? "")"
            lines.append("  -H \(shellQuoted(header))")
        }
        if let body = record.requestBody, !body.isEmpty {
            lines.append("  --data-raw \(shellQuoted(body))")
        }
        return lines.joined(separator: " \\\n")
    }

    static func shellQuoted(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}

struct JettyPayloadContent {
    static let bodyHeading = "\n\n\(JettyStrings.Payload.body)\n"

    let preface: String
    let headers: [String: String]
    let body: String

    var plain: String {
        preface + JettyText.headers(headers) + Self.bodyHeading + body
    }
}

extension JettyRecord {
    func content(for exchange: JettyExchange) -> JettyPayloadContent {
        switch exchange {
        case .request:
            JettyPayloadContent(
                preface: requestPreface,
                headers: requestHeaders,
                body: JettyText.displayBody(requestBody)
            )
        case .response:
            JettyPayloadContent(
                preface: responsePreface,
                headers: responseHeaders,
                body: JettyText.displayBody(responseBody)
            )
        }
    }

    func document(for exchange: JettyExchange) -> String {
        content(for: exchange).plain
    }

    // MARK: - Private
    private var requestPreface: String {
        var lines = ["\(method) \(url)", ""]
        if requestModified {
            lines.append(JettyStrings.Payload.editedRequest)
            lines.append("")
        }
        return Self.preface(lines)
    }

    private var responsePreface: String {
        var lines = [statusText]
        if blocked {
            lines.append(JettyStrings.Payload.notSent)
        }
        if responseModified {
            lines.append(JettyStrings.Payload.mocked)
        } else if requestModified {
            lines.append(JettyStrings.Payload.editedRequest)
        }
        lines.append(JettyStrings.Payload.duration(formattedDuration))
        if let errorDescription {
            lines.append(JettyStrings.Payload.error(errorDescription))
        }
        lines.append("")
        return Self.preface(lines)
    }

    private static func preface(_ lines: [String]) -> String {
        (lines + [JettyStrings.Payload.headers]).joined(separator: "\n") + "\n"
    }
}
