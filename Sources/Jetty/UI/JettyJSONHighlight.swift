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

    static func nsAttributed(_ text: String, query: String = "", activeMatch: Int = 0) -> NSAttributedString {
        let font = UIFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        let result = NSMutableAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: UIColor.label
        ])
        if looksLikeJSON(text) {
            for token in tokens(in: text) {
                result.addAttribute(.foregroundColor, value: uiColor(token.kind), range: NSRange(token.range, in: text))
            }
        }
        applyMatchHighlights(result, query: query, activeMatch: activeMatch)
        return result
    }

    struct Line: Identifiable {
        let id: Int
        let text: AttributedString
        let containsActiveMatch: Bool
    }

    /// Colors matches without splitting a line. The active match stays on its own line so the row can scroll into view.
    static func highlightedLines(_ source: AttributedString, query: String, activeMatch: Int) -> [Line] {
        var colored = source
        let plain = String(source.characters)
        let ranges = matchRanges(in: plain, query: query)
        let active = ranges.isEmpty ? nil : min(max(activeMatch, 0), ranges.count - 1)
        if let active {
            for (index, range) in ranges.enumerated() {
                let bounds = bounds(of: range, in: plain, within: colored)
                colored[bounds].backgroundColor = index == active
                    ? Color.yellow.opacity(0.45)
                    : Color.gray.opacity(0.45)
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
            blank.font = .system(size: 13, design: .monospaced)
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
        let ranges = matchRanges(in: plain, query: query)
        guard !ranges.isEmpty else { return }
        let active = min(max(activeMatch, 0), ranges.count - 1)
        for (index, range) in ranges.enumerated() {
            let color = index == active
                ? UIColor.systemYellow.withAlphaComponent(0.45)
                : UIColor.systemGray.withAlphaComponent(0.45)
            text.addAttribute(.backgroundColor, value: color, range: NSRange(range, in: plain))
        }
    }

    static func matchRanges(in text: String, query: String) -> [Range<String.Index>] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return [] }
        var ranges: [Range<String.Index>] = []
        var start = text.startIndex
        while start < text.endIndex,
              let found = text.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive], range: start..<text.endIndex) {
            ranges.append(found)
            start = found.upperBound
        }
        return ranges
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

struct JettyJSONEditor: View {
    @Binding var text: String
    var query: String
    var matchIndex: Int
    @State private var height: CGFloat

    init(text: Binding<String>, query: String = "", matchIndex: Int = 0) {
        _text = text
        self.query = query
        self.matchIndex = matchIndex
        let lines = max(text.wrappedValue.split(separator: "\n", omittingEmptySubsequences: false).count, 1)
        _height = State(initialValue: CGFloat(lines) * 18 + 16)
    }

    var body: some View {
        JettyJSONEditorBox(text: $text, height: $height, query: query, matchIndex: matchIndex)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: height)
    }
}

private struct JettyJSONEditorBox: UIViewRepresentable {
    @Binding var text: String
    @Binding var height: CGFloat
    var query: String
    var matchIndex: Int

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> JettySizingTextView {
        let view = JettySizingTextView()
        view.delegate = context.coordinator
        view.onLayout = { [weak view] in
            guard let view else { return }
            context.coordinator.reportHeight(of: view)
        }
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
        view.textContainer.widthTracksTextView = true
        view.isScrollEnabled = false
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentHuggingPriority(.required, for: .vertical)
        view.attributedText = JettyJSONHighlight.nsAttributed(text, query: query, activeMatch: matchIndex)
        return view
    }

    func updateUIView(_ uiView: JettySizingTextView, context: Context) {
        context.coordinator.parent = self
        let focusChanged = context.coordinator.lastQuery != query || context.coordinator.lastMatch != matchIndex
        if !context.coordinator.updating, uiView.text != text || focusChanged {
            context.coordinator.updating = true
            let selected = uiView.selectedRange
            uiView.attributedText = JettyJSONHighlight.nsAttributed(text, query: query, activeMatch: matchIndex)
            uiView.typingAttributes = JettyJSONHighlight.typingAttributes
            if focusChanged {
                context.coordinator.lastQuery = query
                context.coordinator.lastMatch = matchIndex
                context.coordinator.focusMatch(in: uiView)
            } else {
                let length = (uiView.text as NSString).length
                if selected.location <= length {
                    uiView.selectedRange = NSRange(location: selected.location, length: min(selected.length, length - selected.location))
                }
            }
            context.coordinator.updating = false
        }
        context.coordinator.reportHeight(of: uiView)
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: JettyJSONEditorBox
        var updating = false
        var lastQuery = ""
        var lastMatch = 0

        init(_ parent: JettyJSONEditorBox) {
            self.parent = parent
        }

        func textViewDidChange(_ textView: UITextView) {
            guard !updating else { return }
            updating = true
            let selected = textView.selectedRange
            let plain = textView.text ?? ""
            parent.text = plain
            textView.attributedText = JettyJSONHighlight.nsAttributed(plain, query: parent.query, activeMatch: parent.matchIndex)
            textView.typingAttributes = JettyJSONHighlight.typingAttributes
            if selected.location <= plain.utf16.count {
                textView.selectedRange = selected
            }
            updating = false
            reportHeight(of: textView)
            scrollCaret(of: textView)
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            guard !updating else { return }
            scrollCaret(of: textView)
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            let plain = textView.text ?? ""
            let formatted = JettyText.formattedBody(plain)
            guard formatted != plain else { return }
            updating = true
            parent.text = formatted
            textView.attributedText = JettyJSONHighlight.nsAttributed(formatted, query: parent.query, activeMatch: parent.matchIndex)
            textView.typingAttributes = JettyJSONHighlight.typingAttributes
            updating = false
            reportHeight(of: textView)
        }

        func focusMatch(in textView: UITextView) {
            let plain = textView.text ?? ""
            let ranges = JettyJSONHighlight.matchRanges(in: plain, query: parent.query)
            guard !ranges.isEmpty else {
                let length = (plain as NSString).length
                let location = min(textView.selectedRange.location, length)
                textView.selectedRange = NSRange(location: location, length: 0)
                return
            }
            let index = min(max(parent.matchIndex, 0), ranges.count - 1)
            let scroller = enclosingScroller(from: textView)
            let start = scroller?.contentOffset ?? .zero
            textView.selectedRange = NSRange(ranges[index], in: plain)
            textView.layoutIfNeeded()
            scroller?.setContentOffset(start, animated: false)
            guard let range = textView.selectedTextRange, let scroller else { return }
            let rect = textView.convert(textView.firstRect(for: range), to: scroller).insetBy(dx: 0, dy: -80)
            guard !rect.isNull, !rect.isInfinite, rect.height > 0 else { return }
            let target = contentOffset(toReveal: rect, in: scroller)
            DispatchQueue.main.async {
                scroller.setContentOffset(start, animated: false)
                scroller.setContentOffset(target, animated: true)
            }
        }

        func reportHeight(of textView: UITextView) {
            let width = textView.bounds.width
            guard width > 0 else { return }
            let fitting = ceil(textView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height)
            guard abs(fitting - parent.height) > 0.5 else { return }
            DispatchQueue.main.async {
                self.parent.height = fitting
            }
        }

        private func scrollCaret(of textView: UITextView) {
            guard let range = textView.selectedTextRange else { return }
            reveal(textView.caretRect(for: range.end), in: textView)
        }

        private func reveal(_ rect: CGRect, in textView: UITextView) {
            guard !rect.isNull, !rect.isInfinite, rect.height > 0 else { return }
            guard let scrollView = enclosingScroller(from: textView) else { return }
            let converted = textView.convert(rect, to: scrollView).insetBy(dx: 0, dy: -80)
            scrollView.setContentOffset(contentOffset(toReveal: converted, in: scrollView), animated: false)
        }

        private func enclosingScroller(from view: UIView) -> UIScrollView? {
            var ancestor = view.superview
            while let current = ancestor {
                if let scrollView = current as? UIScrollView,
                   scrollView.contentSize.height > scrollView.bounds.height + 1 {
                    return scrollView
                }
                ancestor = current.superview
            }
            return nil
        }

        private func contentOffset(toReveal rect: CGRect, in scrollView: UIScrollView) -> CGPoint {
            let inset = scrollView.adjustedContentInset
            var offset = scrollView.contentOffset
            let visibleMinY = offset.y + inset.top
            let visibleMaxY = offset.y + scrollView.bounds.height - inset.bottom
            if rect.minY < visibleMinY {
                offset.y = rect.minY - inset.top
            } else if rect.maxY > visibleMaxY {
                offset.y = rect.maxY - scrollView.bounds.height + inset.bottom
            }
            let minY = -inset.top
            let maxY = max(minY, scrollView.contentSize.height - scrollView.bounds.height + inset.bottom)
            offset.y = min(max(offset.y, minY), maxY)
            return offset
        }
    }
}

private final class JettySizingTextView: UITextView {
    var onLayout: (() -> Void)?

    override func layoutSubviews() {
        super.layoutSubviews()
        onLayout?()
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
