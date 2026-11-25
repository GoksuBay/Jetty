//
//  JettyJSONCoding.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

enum JettyJSONCoding {
    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    static func data<Value: Encodable>(from value: Value) -> Data? {
        try? encoder.encode(value)
    }

    static func value<Value: Decodable>(_ type: Value.Type, from data: Data) -> Value? {
        try? decoder.decode(type, from: data)
    }
}
