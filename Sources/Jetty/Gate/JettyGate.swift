//
//  JettyGate.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import Foundation

/// Turns a concrete URL into one blockable endpoint.
/// Path templates such as `loadsheet/signed/{flightId}` collapse every flight id into a single row.
/// Query values are dropped, so only the parameter names remain.
enum JettyEndpoint {
    static func key(method: String, url: URL?) -> String {
        let verb = method.uppercased()
        let path = displayPath(for: url)
        guard !path.isEmpty else { return verb }
        return "\(verb) \(path)"
    }

    static func displayPath(for urlString: String) -> String {
        displayPath(for: URL(string: urlString))
    }

    static func displayPath(for url: URL?) -> String {
        guard let url else { return "" }
        var host = url.host ?? ""
        if let port = url.port {
            host += ":\(port)"
        }
        let segments = url.path.split(separator: "/").map(String.init)
        let rendered = JettyRoutes.shared.render(segments)
        let path = rendered.isEmpty ? "/" : "/" + rendered.joined(separator: "/")
        return host + path + queryNames(from: url)
    }

    /// Path placeholders and query names, with the concrete value from this call.
    static func parameters(in url: URL) -> [JettyParameterRule] {
        var rules: [JettyParameterRule] = []
        let segments = url.path.split(separator: "/").map(String.init)
        let rendered = JettyRoutes.shared.render(segments)
        if rendered.count == segments.count {
            for (raw, shown) in zip(segments, rendered) {
                guard shown.hasPrefix("{"), shown.hasSuffix("}"), shown.count > 2 else { continue }
                let name = String(shown.dropFirst().dropLast())
                rules.append(JettyParameterRule(id: UUID(), name: name, value: raw))
            }
        }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        for item in items where !item.name.isEmpty {
            rules.append(JettyParameterRule(id: UUID(), name: item.name, value: item.value ?? ""))
        }
        return rules
    }

    static func parameters(in urlString: String) -> [JettyParameterRule] {
        guard let url = URL(string: urlString) else { return [] }
        return parameters(in: url)
    }

    static func parameterValues(in url: URL) -> [String: String] {
        var values: [String: String] = [:]
        for rule in parameters(in: url) where values[rule.name] == nil {
            values[rule.name] = rule.value
        }
        return values
    }

    private static func queryNames(from url: URL) -> String {
        guard let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems, !items.isEmpty else {
            return ""
        }
        let names = items.map(\.name).filter { !$0.isEmpty }.sorted()
        guard !names.isEmpty else { return "" }
        return "?" + names.joined(separator: "&")
    }
}

/// Suffix patterns registered by the app. `{name}` matches one path segment.
final class JettyRoutes {
    static let shared = JettyRoutes()

    private let lock = NSLock()
    private var patterns: [Pattern] = []

    func register(_ templates: [String]) {
        let parsed = templates.compactMap(Pattern.init)
        lock.lock()
        patterns.append(contentsOf: parsed)
        lock.unlock()
    }

    func reset() {
        lock.lock()
        patterns = []
        lock.unlock()
    }

    func render(_ segments: [String]) -> [String] {
        lock.lock()
        let current = patterns
        lock.unlock()
        return Self.render(segments, patterns: current)
    }

    static func render(_ segments: [String], patterns: [Pattern]) -> [String] {
        let ranked = patterns.compactMap { pattern -> (score: Int, rendered: [String])? in
            guard segments.count >= pattern.segments.count else { return nil }
            let start = segments.count - pattern.segments.count
            var rendered = Array(segments.prefix(start))
            for (offset, piece) in pattern.segments.enumerated() {
                let value = segments[start + offset]
                switch piece {
                case let .literal(text):
                    guard value == text else { return nil }
                    rendered.append(value)
                case let .parameter(name):
                    rendered.append("{\(name)}")
                }
            }
            let score = pattern.segments.count * 10 + pattern.literalCount
            return (score, rendered)
        }
        if let best = ranked.max(by: { $0.score < $1.score }) {
            return best.rendered
        }
        return segments.map(normalize)
    }

    /// `flight123` becomes `{flightNumber}` when no route named that segment.
    static func normalize(_ segment: String) -> String {
        if segment.hasPrefix("{"), segment.hasSuffix("}") {
            return segment
        }
        if segment.range(of: #"^[A-Za-z]{2,}\d+$"#, options: .regularExpression) != nil {
            let letters = segment.prefix { $0.isLetter }
            return "{\(letters)Number}"
        }
        if UUID(uuidString: segment) != nil || (!segment.isEmpty && segment.allSatisfy(\.isNumber)) {
            return "{id}"
        }
        return segment
    }

    struct Pattern {
        enum Piece {
            case literal(String)
            case parameter(String)
        }

        let segments: [Piece]
        let literalCount: Int

        init?(_ template: String) {
            let parts = template.split(separator: "/").map(String.init).filter { !$0.isEmpty }
            guard !parts.isEmpty else { return nil }
            segments = parts.map { part in
                if part.hasPrefix("{"), part.hasSuffix("}"), part.count > 2 {
                    let name = String(part.dropFirst().dropLast())
                    return .parameter(name)
                }
                return .literal(part)
            }
            literalCount = segments.reduce(into: 0) { count, piece in
                if case .literal = piece { count += 1 }
            }
        }
    }
}

/// Endpoints whose switch is off. Missing endpoints stay allowed.
final class JettyGate {
    static let shared = JettyGate()

    private let defaults: UserDefaults
    private let key = "jetty.blockedEndpoints"
    private let lock = NSLock()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func endpoints() -> Set<String> {
        lock.lock()
        defer { lock.unlock() }
        return blockedEndpoints()
    }

    func isBlocked(_ endpoint: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return blockedEndpoints().contains(endpoint)
    }

    func setBlocked(_ blocked: Bool, endpoint: String) {
        lock.lock()
        var endpoints = blockedEndpoints()
        if blocked {
            endpoints.insert(endpoint)
        } else {
            endpoints.remove(endpoint)
        }
        defaults.set(Array(endpoints), forKey: key)
        lock.unlock()
        NotificationCenter.default.post(name: JettyNotification.gateDidChange, object: nil)
    }

    func clear() {
        lock.lock()
        defaults.removeObject(forKey: key)
        lock.unlock()
        NotificationCenter.default.post(name: JettyNotification.gateDidChange, object: nil)
    }

    private func blockedEndpoints() -> Set<String> {
        Set(defaults.stringArray(forKey: key) ?? [])
    }
}
