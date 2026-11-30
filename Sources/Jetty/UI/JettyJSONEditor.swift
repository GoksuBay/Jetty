//
//  JettyJSONEditor.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI

struct JettyJSONEditor: View {
    @Binding var text: String
    var query: String
    var matchIndex: Int
    var onFinish: () -> Void
    @State private var height: CGFloat

    // MARK: - Initialization
    init(
        text: Binding<String>,
        query: String = "",
        matchIndex: Int = 0,
        onFinish: @escaping () -> Void = {}
    ) {
        _text = text
        self.query = query
        self.matchIndex = matchIndex
        self.onFinish = onFinish
        let lines = max(text.wrappedValue.split(separator: "\n", omittingEmptySubsequences: false).count, 1)
        _height = State(initialValue: CGFloat(lines) * 18 + 16)
    }

    // MARK: - Body

    var body: some View {
        JettyJSONEditorBox(
            text: $text,
            height: $height,
            query: query,
            matchIndex: matchIndex,
            onFinish: onFinish
        )
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(height: height, alignment: .top)
    }
}

private struct JettyJSONEditorBox: UIViewRepresentable {
    @Binding var text: String
    @Binding var height: CGFloat
    var query: String
    var matchIndex: Int
    var onFinish: () -> Void

    // MARK: - UIKit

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
        view.isScrollEnabled = true
        view.alwaysBounceVertical = false
        view.showsVerticalScrollIndicator = true
        view.clipsToBounds = true
        view.contentInsetAdjustmentBehavior = .never
        view.automaticallyAdjustsScrollIndicatorInsets = false
        view.contentInset = .zero
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.required, for: .vertical)
        view.setContentHuggingPriority(.defaultLow, for: .vertical)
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

        // MARK: - Delegate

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
            guard !updating, textView.isFirstResponder else { return }
            scrollCaret(of: textView)
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            let plain = textView.text ?? ""
            let formatted = JettyText.formattedBody(plain)
            if formatted != plain {
                updating = true
                parent.text = formatted
                textView.attributedText = JettyJSONHighlight.nsAttributed(formatted, query: parent.query, activeMatch: parent.matchIndex)
                textView.typingAttributes = JettyJSONHighlight.typingAttributes
                updating = false
                reportHeight(of: textView)
            }
            parent.onFinish()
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
            let width = textView.bounds.width > 1 ? textView.bounds.width : textView.frame.width
            guard width > 1 else { return }
            let height = JettySizingTextView.height(of: textView.attributedText, width: width, inset: textView.textContainerInset)
            guard abs(height - parent.height) > 0.5 else { return }
            textView.invalidateIntrinsicContentSize()
            DispatchQueue.main.async {
                self.parent.height = height
            }
        }

        // MARK: - Private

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

    override var intrinsicContentSize: CGSize {
        let width = bounds.width > 1 ? bounds.width : UIScreen.main.bounds.width - 64
        let height = Self.height(of: attributedText, width: width, inset: textContainerInset)
        return CGSize(width: UIView.noIntrinsicMetric, height: height)
    }

    static func height(of text: NSAttributedString?, width: CGFloat, inset: UIEdgeInsets) -> CGFloat {
        let storage = NSTextStorage()
        if let text, text.length > 0 {
            storage.setAttributedString(text)
        } else {
            let font = UIFont.monospacedSystemFont(ofSize: 13, weight: .regular)
            storage.setAttributedString(NSAttributedString(string: " ", attributes: [.font: font]))
        }
        let containerWidth = max(width - inset.left - inset.right, 1)
        let container = NSTextContainer(size: CGSize(width: containerWidth, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        let manager = NSLayoutManager()
        manager.addTextContainer(container)
        storage.addLayoutManager(manager)
        manager.ensureLayout(for: container)
        let used = manager.usedRect(for: container)
        return max(ceil(used.height + inset.top + inset.bottom), 36)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if contentInset != .zero {
            contentInset = .zero
        }
        onLayout?()
    }
}
