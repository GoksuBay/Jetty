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

    static func attributed(_ text: String) -> AttributedString {
        var result = AttributedString(text)
        result.font = .system(size: 13, design: .monospaced)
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

    static func nsAttributed(_ text: String) -> NSAttributedString {
        let font = UIFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        let result = NSMutableAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: UIColor.label
        ])
        guard looksLikeJSON(text) else { return result }
        for token in tokens(in: text) {
            result.addAttribute(.foregroundColor, value: uiColor(token.kind), range: NSRange(token.range, in: text))
        }
        return result
    }

    static let typingAttributes: [NSAttributedString.Key: Any] = [
        .font: UIFont.monospacedSystemFont(ofSize: 13, weight: .regular),
        .foregroundColor: UIColor.label
    ]

    static func looksLikeJSON(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.hasPrefix("{") || trimmed.hasPrefix("[")
    }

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

    private static func color(_ kind: Kind) -> Color {
        switch kind {
        case .key: .purple
        case .string: .green
        case .number: .blue
        case .keyword: .orange
        case .punctuation: .secondary
        }
    }

    private static func uiColor(_ kind: Kind) -> UIColor {
        switch kind {
        case .key: .systemPurple
        case .string: .systemGreen
        case .number: .systemBlue
        case .keyword: .systemOrange
        case .punctuation: .secondaryLabel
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

struct JettyJSONEditor: UIViewRepresentable {
    @Binding var text: String

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.delegate = context.coordinator
        view.backgroundColor = .clear
        view.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        view.textColor = .label
        view.typingAttributes = JettyJSONHighlight.typingAttributes
        view.autocorrectionType = .no
        view.autocapitalizationType = .none
        view.smartQuotesType = .no
        view.smartDashesType = .no
        view.textContainerInset = UIEdgeInsets(top: 8, left: 0, bottom: 8, right: 0)
        view.textContainer.lineFragmentPadding = 0
        view.isScrollEnabled = true
        view.attributedText = JettyJSONHighlight.nsAttributed(text)
        return view
    }

    func updateUIView(_ uiView: UITextView, context: Context) {
        context.coordinator.parent = self
        guard !context.coordinator.updating, uiView.text != text else { return }
        context.coordinator.updating = true
        let selected = uiView.selectedRange
        uiView.attributedText = JettyJSONHighlight.nsAttributed(text)
        uiView.typingAttributes = JettyJSONHighlight.typingAttributes
        let length = (uiView.text as NSString).length
        if selected.location <= length {
            uiView.selectedRange = NSRange(location: selected.location, length: min(selected.length, length - selected.location))
        }
        context.coordinator.updating = false
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: JettyJSONEditor
        var updating = false

        init(_ parent: JettyJSONEditor) {
            self.parent = parent
        }

        func textViewDidChange(_ textView: UITextView) {
            guard !updating else { return }
            updating = true
            let selected = textView.selectedRange
            let plain = textView.text ?? ""
            parent.text = plain
            textView.attributedText = JettyJSONHighlight.nsAttributed(plain)
            textView.typingAttributes = JettyJSONHighlight.typingAttributes
            if selected.location <= plain.utf16.count {
                textView.selectedRange = selected
            }
            updating = false
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            let plain = textView.text ?? ""
            let formatted = JettyText.formattedBody(plain)
            guard formatted != plain else { return }
            updating = true
            parent.text = formatted
            textView.attributedText = JettyJSONHighlight.nsAttributed(formatted)
            textView.typingAttributes = JettyJSONHighlight.typingAttributes
            updating = false
        }
    }
}

enum JettyHeaderHighlight {
    static func attributed(_ headers: [String: String]) -> AttributedString {
        var result = AttributedString()
        let names = headers.keys.sorted()
        guard !names.isEmpty else {
            result = AttributedString("—")
            result.font = .system(size: 13, design: .monospaced)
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
        result.font = .system(size: 13, design: .monospaced)
        return result
    }
}
