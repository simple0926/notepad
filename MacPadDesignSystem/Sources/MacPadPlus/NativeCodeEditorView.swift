import SwiftUI
import AppKit
import MacPadCore
import MacPadUI

/// v0.5.1: 修复 macOS 中文输入法（IME）闪屏、单字截断与录入不可见问题
/// - 严格守护 `textView.hasMarkedText()`：中文拼音组合期间绝不回写 `textView.string`、绝不重刷 `textStorage` 属性
/// - 显式维护 `typingAttributes` 与 `textColor`，确保新上屏汉字立即可见
/// - 增加渲染签名去重与防抖，避免每次光标移动触发 SwiftUI 重绘导致闪屏
struct NativeCodeEditorView: NSViewRepresentable {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var text: String
    let language: SyntaxLanguage
    let isLargeFileDegraded: Bool
    let fontSize: CGFloat
    let wordWrap: Bool
    let showInvisibles: Bool
    let searchMatches: [SearchMatch]
    let currentMatchIndex: Int
    @Binding var selectionRequest: NSRange?
    let onCursorChange: (Int, Int, Int, NSRange) -> Void
    let onDropFiles: ([URL]) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = !wordWrap
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder

        let textStorage = NSTextStorage()
        let layoutManager = InvisibleGlyphLayoutManager()
        textStorage.addLayoutManager(layoutManager)
        let textContainer = NSTextContainer(containerSize: NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude))
        layoutManager.addTextContainer(textContainer)

        let textView = DropEnabledTextView(frame: .zero, textContainer: textContainer)
        textView.onDropFiles = onDropFiles
        textView.isRichText = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.allowsUndo = true
        textView.usesFindBar = false
        textView.textContainerInset = NSSize(width: 8, height: 10)
        textView.isVerticallyResizable = true
        textView.autoresizingMask = [.width]
        textView.delegate = context.coordinator

        scrollView.documentView = textView

        let ruler = LineNumberRulerView(textView: textView)
        scrollView.verticalRulerView = ruler
        scrollView.hasVerticalRuler = true
        scrollView.rulersVisible = true

        context.coordinator.textView = textView
        context.coordinator.rulerView = ruler
        context.coordinator.layoutManager = layoutManager
        context.coordinator.scrollView = scrollView

        scrollView.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(
            context.coordinator,
            selector: #selector(Coordinator.viewportDidScroll(_:)),
            name: NSView.boundsDidChangeNotification,
            object: scrollView.contentView
        )

        applyLayoutOptions(scrollView: scrollView, textView: textView, layoutManager: layoutManager)
        applyAppearance(to: textView, ruler: ruler, layoutManager: layoutManager)
        textView.string = text
        context.coordinator.scheduleHighlight(immediate: true)
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = context.coordinator.textView,
              let ruler = context.coordinator.rulerView,
              let lm = context.coordinator.layoutManager else { return }

        // CRITICAL IME GUARD: Do ZERO mutations to textView during Chinese/CJK composition!
        if textView.hasMarkedText() {
            return
        }

        applyLayoutOptions(scrollView: scrollView, textView: textView, layoutManager: lm)
        applyAppearance(to: textView, ruler: ruler, layoutManager: lm)

        var textChangedExternally = false
        if textView.string != text {
            textChangedExternally = true
            context.coordinator.isProgrammaticUpdate = true
            let savedRange = textView.selectedRange()
            textView.string = text
            let maxLoc = (text as NSString).length
            textView.setSelectedRange(NSRange(location: min(savedRange.location, maxLoc), length: 0))
            context.coordinator.isProgrammaticUpdate = false
            ruler.needsDisplay = true
        }

        if let req = selectionRequest {
            let maxLen = (textView.string as NSString).length
            let clampedLoc = min(max(0, req.location), maxLen)
            let clampedLen = min(req.length, maxLen - clampedLoc)
            let safe = NSRange(location: clampedLoc, length: clampedLen)
            textView.setSelectedRange(safe)
            textView.scrollRangeToVisible(safe)
            DispatchQueue.main.async {
                self.selectionRequest = nil
            }
        }

        context.coordinator.scheduleHighlight(immediate: textChangedExternally)
    }

    private func applyLayoutOptions(scrollView: NSScrollView, textView: NSTextView, layoutManager: InvisibleGlyphLayoutManager) {
        if scrollView.hasHorizontalScroller == wordWrap {
            scrollView.hasHorizontalScroller = !wordWrap
        }
        if wordWrap {
            if textView.isHorizontallyResizable { textView.isHorizontallyResizable = false }
            if textView.textContainer?.widthTracksTextView != true {
                textView.textContainer?.widthTracksTextView = true
            }
            let width = max(200, scrollView.contentSize.width - textView.textContainerInset.width * 2)
            if textView.textContainer?.containerSize.width != width {
                textView.textContainer?.containerSize = NSSize(width: width, height: CGFloat.greatestFiniteMagnitude)
            }
        } else {
            if !textView.isHorizontallyResizable { textView.isHorizontallyResizable = true }
            if textView.textContainer?.widthTracksTextView != false {
                textView.textContainer?.widthTracksTextView = false
            }
            if textView.textContainer?.containerSize.width != CGFloat.greatestFiniteMagnitude {
                textView.textContainer?.containerSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
            }
        }
        if layoutManager.showInvisibles != showInvisibles {
            layoutManager.showInvisibles = showInvisibles
            textView.needsDisplay = true
        }
    }

    private func applyAppearance(to textView: NSTextView, ruler: LineNumberRulerView, layoutManager: InvisibleGlyphLayoutManager) {
        let p = MacPadPalette.resolved(for: colorScheme)
        let bg = NSColor(p.canvasBg.color)
        let fg = NSColor(p.textPrimary.color)
        let font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)

        if textView.backgroundColor != bg { textView.backgroundColor = bg }
        if textView.insertionPointColor != fg { textView.insertionPointColor = fg }
        if textView.textColor != fg { textView.textColor = fg }
        if textView.font != font { textView.font = font }

        // Always keep typingAttributes explicit so newly committed CJK characters are immediately visible
        textView.typingAttributes = [
            .font: font,
            .foregroundColor: fg
        ]

        ruler.bgColor = NSColor(p.gutterBg.color)
        ruler.textColor = NSColor(p.gutterText.color)
        ruler.hairlineColor = NSColor(p.hairline.color)
        layoutManager.invisibleColor = NSColor(p.textMuted.color).withAlphaComponent(0.55)
    }

    func applyViewportHighlighting(to textView: NSTextView) {
        // Double guard: NEVER mutate textStorage while IME has marked text!
        guard !textView.hasMarkedText(),
              let storage = textView.textStorage,
              let lm = textView.layoutManager,
              let tc = textView.textContainer else { return }

        let p = MacPadPalette.resolved(for: colorScheme)
        let totalLen = storage.length
        guard totalLen > 0 else { return }

        let visibleRect = textView.enclosingScrollView?.contentView.bounds ?? textView.bounds
        let glyphRange = lm.glyphRange(forBoundingRect: visibleRect, in: tc)
        let rawCharRange = lm.characterRange(forGlyphRange: glyphRange, actualGlyphRange: nil)

        let buffer = 4_000
        let start = max(0, rawCharRange.location - buffer)
        let end = min(totalLen, rawCharRange.location + rawCharRange.length + buffer)
        let targetRange = NSRange(location: start, length: max(0, end - start))
        guard targetRange.length > 0 else { return }

        let font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        let fg = NSColor(p.textPrimary.color)

        storage.beginEditing()
        storage.addAttribute(.font, value: font, range: targetRange)
        storage.addAttribute(.foregroundColor, value: fg, range: targetRange)
        storage.removeAttribute(.backgroundColor, range: targetRange)

        if !isLargeFileDegraded {
            let rules = syntaxRules(for: language, palette: p)
            for (pattern, color) in rules {
                if let regex = try? NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines]) {
                    for m in regex.matches(in: textView.string, range: targetRange) {
                        storage.addAttribute(.foregroundColor, value: NSColor(color), range: m.range)
                    }
                }
            }

            let sel = textView.selectedRange()
            if textView.selectedRanges.count == 1 && sel.length >= 2 && sel.length <= 64 && sel.location + sel.length <= totalLen {
                let word = (textView.string as NSString).substring(with: sel)
                if !word.contains("\n") && !word.trimmingCharacters(in: .whitespaces).isEmpty {
                    let escaped = NSRegularExpression.escapedPattern(for: word)
                    if let wordRegex = try? NSRegularExpression(pattern: escaped, options: []) {
                        let smartBg = NSColor(p.accentSoft.color)
                        for m in wordRegex.matches(in: textView.string, range: targetRange) where m.range != sel {
                            storage.addAttribute(.backgroundColor, value: smartBg, range: m.range)
                        }
                    }
                }
            }
        }

        for (idx, match) in searchMatches.enumerated() {
            let inter = NSIntersectionRange(match.range, targetRange)
            guard inter.length > 0 else { continue }
            let bg = idx == currentMatchIndex ? NSColor(p.matchCurrentBg.color) : NSColor(p.matchBg.color)
            storage.addAttribute(.backgroundColor, value: bg, range: inter)
        }
        storage.endEditing()
    }

    private func syntaxRules(for lang: SyntaxLanguage, palette p: MacPadPalette) -> [(String, Color)] {
        switch lang {
        case .json:
            return [
                ("\"[^\"\\\\]*\"\\s*:", p.synKey.color),
                (":\\s*\"[^\"\\\\]*\"", p.synString.color),
                ("\\b(true|false|null)\\b", p.synKeyword.color),
                ("\\b-?\\d+(\\.\\d+)?\\b", p.synNumber.color)
            ]
        case .log:
            return [
                ("^\\d{4}-\\d{2}-\\d{2}[ T]\\d{2}:\\d{2}:\\d{2}(\\.\\d+)?", p.synComment.color),
                ("\\b(ERROR|FATAL|CRITICAL)\\b", p.synError.color),
                ("\\b(WARN|WARNING)\\b", p.synWarn.color),
                ("\\b(INFO|DEBUG)\\b", p.synKey.color)
            ]
        case .sql:
            return [
                ("(?i)\\b(SELECT|FROM|WHERE|JOIN|LEFT|INNER|ON|GROUP BY|ORDER BY|LIMIT|INSERT|INTO|UPDATE|DELETE|CREATE|TABLE|AND|OR|AS|IN|NOT|NULL)\\b", p.synKeyword.color),
                ("'[^']*'", p.synString.color),
                ("--.*$", p.synComment.color)
            ]
        case .markdown:
            return [
                ("^#{1,6}\\s+.*$", p.synKey.color),
                ("`[^`]+`", p.synString.color)
            ]
        case .swift, .python, .javascript, .shell, .yaml, .xml:
            return [
                ("\\b(func|let|var|struct|class|enum|import|return|if|else|for|while|def|const|async|await)\\b", p.synKeyword.color),
                ("\"[^\"\\\\]*\"|'[^'\\\\]*'", p.synString.color),
                ("(//|#).*$", p.synComment.color)
            ]
        case .plainText:
            return []
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: NativeCodeEditorView
        weak var textView: NSTextView?
        weak var rulerView: LineNumberRulerView?
        weak var layoutManager: InvisibleGlyphLayoutManager?
        weak var scrollView: NSScrollView?
        var isProgrammaticUpdate = false
        private var highlightWork: DispatchWorkItem?
        private var lastSignature: String = ""

        init(_ parent: NativeCodeEditorView) {
            self.parent = parent
        }

        deinit {
            NotificationCenter.default.removeObserver(self)
        }

        func currentSignature(for tv: NSTextView) -> String {
            let sel = tv.selectedRange()
            let selPart = (sel.length >= 2 && sel.length <= 64) ? "\(sel.location):\(sel.length)" : "0"
            let visY = Int(scrollView?.contentView.bounds.origin.y ?? 0) / 100
            return "\(tv.string.count)-\(parent.language.rawValue)-\(parent.fontSize)-\(parent.colorScheme == .dark)-\(parent.searchMatches.count)-\(parent.currentMatchIndex)-\(selPart)-\(visY)"
        }

        func scheduleHighlight(immediate: Bool = false, force: Bool = false) {
            guard let tv = textView, !tv.hasMarkedText() else { return }
            let sig = currentSignature(for: tv)
            if !force && sig == lastSignature { return }

            highlightWork?.cancel()
            let run = { [weak self] in
                guard let self, let tv = self.textView, !tv.hasMarkedText() else { return }
                self.lastSignature = self.currentSignature(for: tv)
                self.parent.applyViewportHighlighting(to: tv)
            }
            if immediate {
                run()
            } else {
                let work = DispatchWorkItem(block: run)
                highlightWork = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.06, execute: work)
            }
        }

        @objc func viewportDidScroll(_ notification: Notification) {
            rulerView?.needsDisplay = true
            scheduleHighlight(immediate: false, force: true)
        }

        func textDidChange(_ notification: Notification) {
            guard !isProgrammaticUpdate, let tv = textView else { return }
            // CRITICAL: While Chinese/Japanese/Korean IME is composing (marked text active),
            // do NOT sync back to SwiftUI or re-highlight, otherwise composition breaks after 1 character!
            if tv.hasMarkedText() {
                rulerView?.needsDisplay = true
                return
            }
            parent.text = tv.string
            rulerView?.needsDisplay = true
            reportCursor(tv)
            scheduleHighlight(immediate: false, force: true)
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let tv = textView, !tv.hasMarkedText() else { return }
            reportCursor(tv)
            // Only re-highlight on selection change if user actually selected >= 2 chars (for Smart Highlighting)
            let sel = tv.selectedRange()
            if sel.length >= 2 || lastSignature.contains(":") {
                scheduleHighlight(immediate: false)
            }
        }

        private func reportCursor(_ tv: NSTextView) {
            let sel = tv.selectedRange()
            let ns = tv.string as NSString
            let safeLoc = min(sel.location, ns.length)
            let prefix = ns.substring(to: safeLoc)
            let parts = prefix.components(separatedBy: "\n")
            let line = parts.count
            let col = (parts.last?.count ?? 0) + 1
            parent.onCursorChange(line, col, safeLoc, sel)
        }
    }
}

/// 无侵入式不可见字符绘制（空格 · / Tab → / 换行 ↵）
final class InvisibleGlyphLayoutManager: NSLayoutManager {
    var showInvisibles: Bool = false
    var invisibleColor: NSColor = .tertiaryLabelColor

    override func drawGlyphs(forGlyphRange glyphsToShow: NSRange, at origin: NSPoint) {
        super.drawGlyphs(forGlyphRange: glyphsToShow, at: origin)
        guard showInvisibles, let storage = textStorage else { return }

        let ns = storage.string as NSString
        let charRange = characterRange(forGlyphRange: glyphsToShow, actualGlyphRange: nil)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 11, weight: .regular),
            .foregroundColor: invisibleColor
        ]

        let end = min(charRange.location + charRange.length, ns.length)
        var i = charRange.location
        while i < end {
            let ch = ns.character(at: i)
            let symbol: NSString?
            if ch == 0x20 { symbol = "·" }
            else if ch == 0x09 { symbol = "→" }
            else if ch == 0x0A { symbol = "↵" }
            else { symbol = nil }

            if let sym = symbol {
                let gIdx = glyphIndexForCharacter(at: i)
                var loc = location(forGlyphAt: gIdx)
                let lineRect = lineFragmentRect(forGlyphAt: gIdx, effectiveRange: nil)
                loc.x += origin.x + lineRect.minX
                loc.y = origin.y + lineRect.minY + 1
                sym.draw(at: loc, withAttributes: attrs)
            }
            i += 1
        }
    }
}

final class DropEnabledTextView: NSTextView {
    var onDropFiles: (([URL]) -> Void)?

    // v0.6.2: 键盘列选择锚点（Option + Shift + 方向键）
    private var columnAnchor: (line: Int, col: Int)?
    private var columnActive: (line: Int, col: Int)?

    override func mouseDown(with event: NSEvent) {
        columnAnchor = nil
        columnActive = nil
        super.mouseDown(with: event)
    }

    override func keyDown(with event: NSEvent) {
        let mods = event.modifierFlags.intersection([.option, .shift, .command, .control])
        if mods == [.option, .shift], let special = event.specialKey {
            switch special {
            case .upArrow:
                extendColumnSelection(dLine: -1, dCol: 0)
                return
            case .downArrow:
                extendColumnSelection(dLine: 1, dCol: 0)
                return
            case .leftArrow:
                extendColumnSelection(dLine: 0, dCol: -1)
                return
            case .rightArrow:
                extendColumnSelection(dLine: 0, dCol: 1)
                return
            default:
                break
            }
        }
        if mods != [.option, .shift] {
            columnAnchor = nil
            columnActive = nil
        }
        super.keyDown(with: event)
    }

    override func cancelOperation(_ sender: Any?) {
        if selectedRanges.count > 1, let first = selectedRanges.first?.rangeValue {
            columnAnchor = nil
            columnActive = nil
            setSelectedRange(NSRange(location: first.location, length: 0))
            return
        }
        super.cancelOperation(sender)
    }

    private func extendColumnSelection(dLine: Int, dCol: Int) {
        let ns = string as NSString
        let spans = ColumnSelectionEngine.lineSpans(in: ns)
        guard !spans.isEmpty else { return }

        if columnAnchor == nil || columnActive == nil {
            let pos = ColumnSelectionEngine.lineAndColumn(in: ns, at: selectedRange().location)
            columnAnchor = pos
            columnActive = pos
        }
        guard let anchor = columnAnchor, var active = columnActive else { return }
        active.line = min(max(0, active.line + dLine), spans.count - 1)
        active.col = max(0, active.col + dCol)
        columnActive = active

        let ranges = ColumnSelectionEngine.rectangularRanges(
            in: ns,
            anchorLine: anchor.line,
            anchorCol: anchor.col,
            activeLine: active.line,
            activeCol: active.col
        )
        let values = ranges.map { NSValue(range: $0) }
        setSelectedRanges(values, affinity: .downstream, stillSelecting: false)
        if let last = ranges.last {
            scrollRangeToVisible(last)
        }
        needsDisplay = true
    }

    override func insertText(_ insertString: Any, replacementRange: NSRange) {
        guard !hasMarkedText(),
              selectedRanges.count > 1,
              replacementRange.location == NSNotFound else {
            super.insertText(insertString, replacementRange: replacementRange)
            return
        }
        let plain: String
        if let s = insertString as? String {
            plain = s
        } else if let attr = insertString as? NSAttributedString {
            plain = attr.string
        } else {
            super.insertText(insertString, replacementRange: replacementRange)
            return
        }

        let sorted = selectedRanges.map(\.rangeValue).sorted { $0.location < $1.location }
        let reps = Array(repeating: plain, count: sorted.count)
        applyMultiRangeEdit(sortedRanges: sorted, replacements: reps)
    }

    override func deleteBackward(_ sender: Any?) {
        guard !hasMarkedText(), selectedRanges.count > 1 else {
            super.deleteBackward(sender)
            return
        }
        let ns = string as NSString
        let sorted = selectedRanges.map(\.rangeValue).sorted { $0.location < $1.location }
        var deleteTargets: [NSRange] = []
        for r in sorted {
            if r.length > 0 {
                deleteTargets.append(r)
            } else if r.location > 0 {
                let lineStart = ns.lineRange(for: NSRange(location: r.location, length: 0)).location
                if r.location > lineStart {
                    let prev = ns.rangeOfComposedCharacterSequence(at: r.location - 1)
                    deleteTargets.append(prev)
                } else {
                    deleteTargets.append(r)
                }
            } else {
                deleteTargets.append(r)
            }
        }
        let reps = Array(repeating: "", count: deleteTargets.count)
        applyMultiRangeEdit(sortedRanges: deleteTargets, replacements: reps)
    }

    override func deleteForward(_ sender: Any?) {
        guard !hasMarkedText(), selectedRanges.count > 1 else {
            super.deleteForward(sender)
            return
        }
        let ns = string as NSString
        let sorted = selectedRanges.map(\.rangeValue).sorted { $0.location < $1.location }
        var deleteTargets: [NSRange] = []
        for r in sorted {
            if r.length > 0 {
                deleteTargets.append(r)
            } else if r.location < ns.length {
                let ch = ns.character(at: r.location)
                if ch != 0x0A {
                    let next = ns.rangeOfComposedCharacterSequence(at: r.location)
                    deleteTargets.append(next)
                } else {
                    deleteTargets.append(r)
                }
            } else {
                deleteTargets.append(r)
            }
        }
        let reps = Array(repeating: "", count: deleteTargets.count)
        applyMultiRangeEdit(sortedRanges: deleteTargets, replacements: reps)
    }

    override func paste(_ sender: Any?) {
        guard !hasMarkedText(),
              selectedRanges.count > 1,
              let clip = NSPasteboard.general.string(forType: .string) else {
            super.paste(sender)
            return
        }
        let sorted = selectedRanges.map(\.rangeValue).sorted { $0.location < $1.location }
        let normalized = clip.replacingOccurrences(of: "\r\n", with: "\n")
        let lines = normalized.components(separatedBy: "\n")
        let reps: [String] = (lines.count == sorted.count) ? lines : Array(repeating: normalized, count: sorted.count)
        applyMultiRangeEdit(sortedRanges: sorted, replacements: reps)
    }

    private func applyMultiRangeEdit(sortedRanges: [NSRange], replacements: [String]) {
        guard let storage = textStorage, sortedRanges.count == replacements.count else { return }
        let nsValues = sortedRanges.map { NSValue(range: $0) }
        guard shouldChangeText(inRanges: nsValues, replacementStrings: replacements) else { return }

        let newCarets = ColumnSelectionEngine.caretsAfterReplacing(ranges: sortedRanges, replacements: replacements)

        storage.beginEditing()
        for idx in stride(from: sortedRanges.count - 1, through: 0, by: -1) {
            let r = sortedRanges[idx]
            let rep = replacements[idx]
            storage.replaceCharacters(in: r, with: NSAttributedString(string: rep, attributes: typingAttributes))
        }
        storage.endEditing()
        didChangeText()

        setSelectedRanges(newCarets.map { NSValue(range: $0) }, affinity: .downstream, stillSelecting: false)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        // 多行多光标（长度均为 0）时为每一行绘制清晰竖线光标
        guard selectedRanges.count > 1,
              let lm = layoutManager,
              let tc = textContainer else { return }
        let ns = string as NSString
        let origin = textContainerOrigin
        insertionPointColor.setFill()
        for val in selectedRanges {
            let r = val.rangeValue
            guard r.length == 0, r.location <= ns.length else { continue }
            let rect: NSRect
            if r.location < ns.length {
                let g = lm.glyphIndexForCharacter(at: r.location)
                var b = lm.boundingRect(forGlyphRange: NSRange(location: g, length: 1), in: tc)
                b.size.width = 1.6
                rect = b.offsetBy(dx: origin.x, dy: origin.y)
            } else {
                var b = lm.extraLineFragmentRect
                if b.height <= 0, ns.length > 0 {
                    let g = lm.glyphIndexForCharacter(at: ns.length - 1)
                    b = lm.lineFragmentRect(forGlyphAt: g, effectiveRange: nil)
                    let loc = lm.location(forGlyphAt: g)
                    b.origin.x += loc.x + 7
                }
                b.size.width = 1.6
                rect = b.offsetBy(dx: origin.x, dy: origin.y)
            }
            if rect.intersects(dirtyRect) {
                rect.fill()
            }
        }
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        if sender.draggingPasteboard.canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) {
            return .copy
        }
        return super.draggingEntered(sender)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        if let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty {
            onDropFiles?(urls)
            return true
        }
        return super.performDragOperation(sender)
    }
}

final class LineNumberRulerView: NSRulerView {
    weak var textView: NSTextView?
    var bgColor: NSColor = .windowBackgroundColor
    var textColor: NSColor = .secondaryLabelColor
    var hairlineColor: NSColor = .separatorColor

    init(textView: NSTextView) {
        self.textView = textView
        super.init(scrollView: textView.enclosingScrollView, orientation: .verticalRuler)
        self.clientView = textView
        self.ruleThickness = MacPadMetrics.gutterMinWidth
    }

    required init(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func drawHashMarksAndLabels(in rect: NSRect) {
        bgColor.setFill()
        rect.fill()

        hairlineColor.setFill()
        NSRect(x: bounds.maxX - 0.5, y: rect.minY, width: 0.5, height: rect.height).fill()

        guard let tv = textView, let lm = tv.layoutManager, let tc = tv.textContainer else { return }
        let visibleRect = scrollView?.contentView.bounds ?? bounds
        let glyphRange = lm.glyphRange(forBoundingRect: visibleRect, in: tc)
        let charRange = lm.characterRange(forGlyphRange: glyphRange, actualGlyphRange: nil)
        let ns = tv.string as NSString

        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .regular),
            .foregroundColor: textColor
        ]

        var lineNumber = 1
        var idx = 0
        while idx < charRange.location {
            let r = ns.range(of: "\n", range: NSRange(location: idx, length: charRange.location - idx))
            if r.location == NSNotFound { break }
            lineNumber += 1
            idx = r.location + 1
        }

        var charIndex = charRange.location
        let endIndex = min(charRange.location + charRange.length, ns.length)
        let insetTop = tv.textContainerInset.height

        if ns.length == 0 {
            let label = "1" as NSString
            let size = label.size(withAttributes: attrs)
            label.draw(at: NSPoint(x: bounds.width - size.width - 8, y: insetTop + 1 - visibleRect.minY), withAttributes: attrs)
            return
        }

        while charIndex <= endIndex {
            let lineRange = ns.lineRange(for: NSRange(location: min(charIndex, max(0, ns.length - 1)), length: 0))
            let glyphIndex = lm.glyphIndexForCharacter(at: lineRange.location)
            let lineRect = lm.lineFragmentRect(forGlyphAt: glyphIndex, effectiveRange: nil)
            let y = lineRect.minY + insetTop - visibleRect.minY + 1
            let label = "\(lineNumber)" as NSString
            let size = label.size(withAttributes: attrs)
            label.draw(at: NSPoint(x: bounds.width - size.width - 8, y: y), withAttributes: attrs)
            lineNumber += 1
            let nextIdx = NSMaxRange(lineRange)
            if nextIdx <= charIndex || nextIdx >= ns.length { break }
            charIndex = nextIdx
        }
    }
}
