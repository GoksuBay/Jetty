//
//  JettyRequestBuilder.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

enum JettyBodyPreview {
    static func string(from data: Data?, truncated: Bool = false) -> String? {
        guard let data, !data.isEmpty else { return nil }

        let didTruncate = truncated || data.count > JettyLimits.maxCapturedBytes
        var valid = Data(data.prefix(JettyLimits.maxCapturedBytes))
        while !valid.isEmpty, String(data: valid, encoding: .utf8) == nil {
            valid.removeLast()
        }

        guard !valid.isEmpty, var text = String(data: valid, encoding: .utf8) else {
            return "<binary \(data.count) bytes>"
        }
        if didTruncate {
            text += "\n… truncated"
        }
        return text
    }
}

enum JettyRequestBuilder {
    /// Copies the request and, when the body is only a stream, reads that stream
    /// into `httpBody` so the forwarded request still has its payload.
    static func prepared(_ request: URLRequest) -> URLRequest {
        var copy = request
        if copy.httpBody == nil, let stream = copy.httpBodyStream {
            if let data = JettyStreamReader.readAll(stream) {
                // Assigning `httpBody` replaces the stream. Clearing the stream
                // afterwards also clears the body.
                copy.httpBody = data
            }
        }
        return copy
    }
}

enum JettyStreamReader {
    static func readAll(_ stream: InputStream) -> Data? {
        let shouldOpen = stream.streamStatus == .notOpen
        if shouldOpen {
            stream.open()
        }
        defer {
            if shouldOpen {
                stream.close()
            }
        }

        var data = Data()
        let bufferSize = 8_192
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: bufferSize)
        defer { buffer.deallocate() }

        while true {
            let count = stream.read(buffer, maxLength: bufferSize)
            if count < 0 {
                return data.isEmpty ? nil : data
            }
            if count == 0 {
                break
            }
            data.append(buffer, count: count)
        }
        return data
    }
}
