//
//  JettyJSONHighlight.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI

enum JettyJSONHighlight {
    enum Kind {
        case key
        case string
        case number
        case keyword
        case punctuation
    }

    struct Token {
        let range: Range<String.Index>
        let kind: Kind
    }

    struct Line: Identifiable {
        let id: Int
        let text: AttributedString
        let containsActiveMatch: Bool
    }

    private static let matchOpacity = 0.45

    static let typingAttributes: [NSAttributedString.Key: Any] = [
        .font: JettyAppearance.codeUIFont,
        .foregroundColor: UIColor.label
    ]

    // MARK: - Coloring

    static func attributed(_ text: String) -> AttributedString {
        var result = AttributedString(text)
        result.font = JettyAppearance.codeFont
        result.foregroundColor = .primary
        guard looksLikeJSON(text) else { return result }
        for token in tokens(in: text) {
            guard let lower = AttributedString.Index(token.range.lowerBound, within: result),
                  let upper = AttributedString.Index(token.range.upperBound, within: result) else {
                continue
            }
            result[lower..<upper].foregroundColor = color(token.kind)
        }
        return result
    }

    static func nsAttributed(_ text: String, query: String = "", activeMatch: Int = 0) -> NSAttributedString {
        let result = NSMutableAttributedString(string: text, attributes: typingAttributes)
        if looksLikeJSON(text) {
            for token in tokens(in: text) {
                result.addAttribute(.foregroundColor, value: UIColor(color(token.kind)), range: NSRange(token.range, in: text))
            }
        }
        applyMatchHighlights(result, query: query, activeMatch: activeMatch)
        return result
    }

    // MARK: - Lines

    /// Colors matches without splitting a line. The active match stays on its own line so the row can scroll into view.
    static func highlightedLines(_ source: AttributedString, query: String, activeMatch: Int) -> [Line] {
        var colored = source
        let plain = String(source.characters)
        let ranges = JettyTextSearch.ranges(in: plain, query: query)
        let active = JettyTextSearch.activeIndex(activeMatch, matchCount: ranges.count)
        if let active {
            for (index, range) in ranges.enumerated() {
                let bounds = bounds(of: range, in: plain, within: colored)
                colored[bounds].backgroundColor = matchColor(isActive: index == active)
            }
        }
        let matchStart = active.map { plain.distance(from: plain.startIndex, to: ranges[$0].lowerBound) }
        var lines: [Line] = []
        var lineStart = 0
        var offset = 0
        for character in plain {
            if character == "\n" {
                lines.append(line(in: colored, from: lineStart, to: offset, matchStart: matchStart))
                offset += 1
                lineStart = offset
            } else {
                offset += 1
            }
        }
        lines.append(line(in: colored, from: lineStart, to: offset, matchStart: matchStart))
        return lines
    }

    private static func line(
        in text: AttributedString,
        from start: Int,
        to end: Int,
        matchStart: Int?
    ) -> Line {
        let slice = slice(text, from: start, to: end)
        let containsMatch = matchStart.map { $0 >= start && $0 < max(end, start + 1) } ?? false
        return Line(id: start, text: slice, containsActiveMatch: containsMatch)
    }

    private static func slice(_ text: AttributedString, from start: Int, to end: Int) -> AttributedString {
        guard start < end else {
            var blank = AttributedString(" ")
            blank.font = JettyAppearance.codeFont
            blank.foregroundColor = .clear
            return blank
        }
        let lower = text.characters.index(text.startIndex, offsetBy: start)
        let upper = text.characters.index(lower, offsetBy: end - start)
        return AttributedString(text[lower..<upper])
    }

    private static func bounds(
        of range: Range<String.Index>,
        in plain: String,
        within text: AttributedString
    ) -> Range<AttributedString.Index> {
        let start = plain.distance(from: plain.startIndex, to: range.lowerBound)
        let length = plain.distance(from: range.lowerBound, to: range.upperBound)
        let lower = text.characters.index(text.startIndex, offsetBy: start)
        let upper = text.characters.index(lower, offsetBy: length)
        return lower..<upper
    }

    static func applyMatchHighlights(_ text: NSMutableAttributedString, query: String, activeMatch: Int) {
        let plain = text.string
        let ranges = JettyTextSearch.ranges(in: plain, query: query)
        guard let active = JettyTextSearch.activeIndex(activeMatch, matchCount: ranges.count) else { return }
        for (index, range) in ranges.enumerated() {
            let color = UIColor(matchColor(isActive: index == active))
            text.addAttribute(.backgroundColor, value: color, range: NSRange(range, in: plain))
        }
    }

    static func looksLikeJSON(_ text: String) -> Bool {
        let trimmed = text.trimmed
        return trimmed.hasPrefix("{") || trimmed.hasPrefix("[")
    }

    // MARK: - Tokens

    static func tokens(in text: String) -> [Token] {
        var tokens: [Token] = []
        var index = text.startIndex
        while index < text.endIndex {
            let character = text[index]
            if character.isWhitespace {
                index = text.index(after: index)
                continue
            }
            if character == "\"" {
                let start = index
                index = endOfString(in: text, from: text.index(after: index))
                let kind: Kind = nextNonWhitespace(in: text, from: index) == ":" ? .key : .string
                tokens.append(Token(range: start..<index, kind: kind))
                continue
            }
            if "{}[],:".contains(character) {
                let next = text.index(after: index)
                tokens.append(Token(range: index..<next, kind: .punctuation))
                index = next
                continue
            }
            if character == "-" || character.isNumber {
                let start = index
                index = text.index(after: index)
                while index < text.endIndex, "0123456789.eE+-".contains(text[index]) {
                    index = text.index(after: index)
                }
                tokens.append(Token(range: start..<index, kind: .number))
                continue
            }
            if let keyword = keyword(in: text, at: index) {
                let end = text.index(index, offsetBy: keyword.count)
                tokens.append(Token(range: index..<end, kind: .keyword))
                index = end
                continue
            }
            index = text.index(after: index)
        }
        return tokens
    }

    // MARK: - Private
    private static func matchColor(isActive: Bool) -> Color {
        (isActive ? Color.yellow : Color.gray).opacity(matchOpacity)
    }

    private static func color(_ kind: Kind) -> Color {
        switch kind {
        case .key: .purple
        case .string: .green
        case .number: .blue
        case .keyword: .orange
        case .punctuation: .secondary
        }
    }

    private static func endOfString(in text: String, from start: String.Index) -> String.Index {
        var index = start
        while index < text.endIndex {
            if text[index] == "\\" {
                index = text.index(after: index)
                if index < text.endIndex {
                    index = text.index(after: index)
                }
                continue
            }
            if text[index] == "\"" {
                return text.index(after: index)
            }
            index = text.index(after: index)
        }
        return index
    }

    private static func nextNonWhitespace(in text: String, from start: String.Index) -> Character? {
        var index = start
        while index < text.endIndex {
            if !text[index].isWhitespace {
                return text[index]
            }
            index = text.index(after: index)
        }
        return nil
    }

    private static func keyword(in text: String, at index: String.Index) -> String? {
        for word in ["true", "false", "null"] {
            guard text[index...].hasPrefix(word) else { continue }
            let end = text.index(index, offsetBy: word.count)
            if end < text.endIndex, text[end].isLetter || text[end].isNumber {
                continue
            }
            return word
        }
        return nil
    }
}

// MARK: - Headers

enum JettyHeaderHighlight {
    static func attributed(_ headers: [String: String]) -> AttributedString {
        var result = AttributedString()
        let names = headers.keys.sorted()
        guard !names.isEmpty else {
            result = AttributedString(JettyStrings.Common.placeholder)
            result.font = JettyAppearance.codeFont
            result.foregroundColor = .secondary
            return result
        }
        for (offset, name) in names.enumerated() {
            var key = AttributedString(name)
            key.foregroundColor = .cyan
            var separator = AttributedString(": ")
            separator.foregroundColor = .secondary
            var value = AttributedString(headers[name] ?? "")
            value.foregroundColor = .pink
            result += key + separator + value
            if offset < names.count - 1 {
                result += AttributedString("\n")
            }
        }
        result.font = JettyAppearance.codeFont
        return result
    }
}
