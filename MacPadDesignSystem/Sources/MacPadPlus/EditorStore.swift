import SwiftUI
import AppKit
import Combine
import MacPadCore
import MacPadUI

public final class EditorDocument: Identifiable, ObservableObject {
    public let id: UUID
    @Published public var title: String
    @Published public var filePath: String?
    @Published public var state: DocumentTabState
    @Published public var language: SyntaxLanguage
    @Published public var encoding: TextEncodingKind
    @Published public var eol: String
    @Published public var content: String
    @Published public var isLargeFileDegraded: Bool = false
    public var cursorLocation: Int = 0
    public var lastKnownModDate: Date?
    public var undoHistory: [String] = []

    public init(
        id: UUID = UUID(),
        title: String,
        filePath: String? = nil,
        state: DocumentTabState = .unsavedEmpty,
        language: SyntaxLanguage = .plainText,
        encoding: TextEncodingKind = .utf8,
        eol: String = "LF",
        content: String = "",
        cursorLocation: Int = 0,
        lastKnownModDate: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.filePath = filePath
        self.state = state
        self.language = language
        self.encoding = encoding
        self.eol = eol
        self.content = content
        self.cursorLocation = cursorLocation
        self.lastKnownModDate = lastKnownModDate
    }

    public var tabItem: QuietTabItem {
        QuietTabItem(
            id: id,
            title: title,
            filePath: filePath,
            state: state,
            language: language.rawValue,
            encoding: encoding.rawValue,
            eol: eol
        )
    }
}

@MainActor
public final class EditorStore: ObservableObject {
    public static let shared = EditorStore()

    @Published public var documents: [EditorDocument] = []
    @Published public var activeId: UUID?
    @Published public var cursorLine: Int = 1
    @Published public var cursorCol: Int = 1
    @Published public var snapshotStatus: String = "快照已本地保存"

    // Find & Replace (PAGE-002)
    @Published public var findOpen: Bool = false
    @Published public var query: String = "" { didSet { refreshFindMatches() } }
    @Published public var replacement: String = ""
    @Published public var matchCase: Bool = false { didSet { refreshFindMatches() } }
    @Published public var wholeWord: Bool = false { didSet { refreshFindMatches() } }
    @Published public var useRegex: Bool = false { didSet { refreshFindMatches() } }
    @Published public var matches: [SearchMatch] = []
    @Published public var currentMatchIndex: Int = -1
    @Published public var regexError: String? = nil
    @Published public var showCrossTabDrawer: Bool = false
    @Published public var crossTabSummary: String = ""
    @Published public var crossTabItems: [CrossTabHitItem] = []

    // Dialogs (PAGE-003 & PAGE-004)
    @Published public var pendingCloseDocId: UUID? = nil
    @Published public var conflictDocId: UUID? = nil
    @Published public var conflictIsDeleted: Bool = false
    @Published public var selectionRequest: NSRange? = nil

    // P1 (v0.2.0): Split View Diff
    @Published public var splitMode: Bool = false
    @Published public var compareDocId: UUID? = nil

    // v0.3.0: Cmd+K Command Palette, Live Log Filter & Column Sheet
    @Published public var showCommandPalette: Bool = false
    @Published public var paletteQuery: String = ""
    @Published public var filterMode: Bool = false { didSet { refreshFilter() } }
    @Published public var filterQuery: String = "" { didSet { refreshFilter() } }
    @Published public var filterMatchCase: Bool = false { didSet { refreshFilter() } }
    @Published public var filterUseRegex: Bool = false { didSet { refreshFilter() } }
    @Published public var filterInvert: Bool = false { didSet { refreshFilter() } }
    @Published public var filteredLines: [FilteredLine] = []
    @Published public var filterError: String? = nil
    @Published public var showColumnSheet: Bool = false

    // v0.4.0: Find in Files, Font Zoom & Smart Highlighting
    @Published public var showFolderSearchDrawer: Bool = false
    @Published public var folderSearchDir: URL? = nil
    @Published public var folderSearchQuery: String = ""
    @Published public var folderSearchExts: String = ""
    @Published public var folderSearchRegex: Bool = false
    @Published public var folderSearchHits: [FolderSearchHit] = []
    @Published public var folderSearchSummary: String = ""
    @Published public var folderSearchError: String? = nil
    @Published public var editorFontSize: CGFloat = {
        let saved = UserDefaults.standard.double(forKey: "MacPadEditorFontSize")
        return (saved >= 10 && saved <= 26) ? CGFloat(saved) : MacPadMetrics.codeDefaultSize
    }()
    public var currentSelectionRange: NSRange = NSRange(location: 0, length: 0)

    // v0.5.0 & v0.6.0: Word Wrap, Show Invisibles, Split Mode & Script Plugins
    public enum SplitDisplayMode: Int, CaseIterable {
        case dualEdit = 0
        case diff = 1
        case markdownPreview = 2
    }

    @Published public var wordWrap: Bool = UserDefaults.standard.bool(forKey: "MacPadWordWrap") {
        didSet { UserDefaults.standard.set(wordWrap, forKey: "MacPadWordWrap") }
    }
    @Published public var showInvisibles: Bool = UserDefaults.standard.bool(forKey: "MacPadShowInvisibles") {
        didSet { UserDefaults.standard.set(showInvisibles, forKey: "MacPadShowInvisibles") }
    }
    @Published public var splitDisplayMode: SplitDisplayMode = .dualEdit
    @Published public var markdownPreviewOnly: Bool = false
    @Published public var plugins: [ScriptPlugin] = []

    public enum MarkdownViewMode: Int, CaseIterable {
        case edit = 0
        case split = 1
        case previewOnly = 2
    }

    public var currentMarkdownViewMode: MarkdownViewMode {
        if markdownPreviewOnly { return .previewOnly }
        if splitMode && splitDisplayMode == .markdownPreview { return .split }
        return .edit
    }

    public func setMarkdownViewMode(_ mode: MarkdownViewMode) {
        switch mode {
        case .edit:
            markdownPreviewOnly = false
            if splitMode && splitDisplayMode == .markdownPreview {
                splitMode = false
            }
        case .split:
            markdownPreviewOnly = false
            filterMode = false
            splitDisplayMode = .markdownPreview
            splitMode = true
        case .previewOnly:
            filterMode = false
            splitMode = false
            markdownPreviewOnly = true
        }
    }

    private var nextNewCounter: Int = 1
    private let storage: SessionStorage
    private let pluginManager: ScriptPluginManager
    private var debounceWork: DispatchWorkItem?
    private var fileWatchTimer: Timer?

    public init(storage: SessionStorage = SessionStorage(), pluginManager: ScriptPluginManager = ScriptPluginManager()) {
        self.storage = storage
        self.pluginManager = pluginManager
        restoreOrInitSession()
        reloadPlugins()
        startExternalFileMonitor()
    }

    public var activeDocument: EditorDocument {
        if let id = activeId, let doc = documents.first(where: { $0.id == id }) {
            return doc
        }
        if let first = documents.first {
            return first
        }
        let doc = makeNewDocument()
        documents = [doc]
        activeId = doc.id
        return doc
    }

    public var pendingCloseDoc: EditorDocument? {
        guard let id = pendingCloseDocId else { return nil }
        return documents.first(where: { $0.id == id })
    }

    public var conflictDoc: EditorDocument? {
        guard let id = conflictDocId else { return nil }
        return documents.first(where: { $0.id == id })
    }

    public var matchCountText: String {
        guard !matches.isEmpty, currentMatchIndex >= 0 else { return "0/0" }
        return "\(currentMatchIndex + 1)/\(matches.count)"
    }

    // MARK: - Session Restore & 500ms Snapshot (REQ-001, REQ-002)

    private func restoreOrInitSession() {
        if let saved = storage.loadSession(), !saved.tabs.isEmpty {
            self.nextNewCounter = max(saved.nextNewCounter, 1)
            var restored: [EditorDocument] = []
            for meta in saved.tabs {
                let st = DocumentTabState(rawValue: meta.stateRaw) ?? .unsavedEmpty
                let lang = SyntaxLanguage(rawValue: meta.languageRaw) ?? .plainText
                let enc = TextEncodingKind(rawValue: meta.encodingRaw) ?? .utf8
                var text = ""
                var modDate: Date? = nil

                if meta.hasSnapshotFile, let snap = storage.loadSnapshot(tabId: meta.id) {
                    text = snap
                } else if let path = meta.filePath, let data = try? Data(contentsOf: URL(fileURLWithPath: path)) {
                    text = TextEncodingKind.decode(data, preferred: enc)?.text ?? ""
                    modDate = fileModDate(path: path)
                }

                let doc = EditorDocument(
                    id: meta.id,
                    title: meta.title,
                    filePath: meta.filePath,
                    state: st,
                    language: lang,
                    encoding: enc,
                    eol: meta.eol,
                    content: text,
                    cursorLocation: meta.cursorLocation,
                    lastKnownModDate: modDate
                )
                restored.append(doc)
            }
            self.documents = restored
            self.activeId = saved.activeTabId ?? restored.first?.id
        } else {
            let first = makeNewDocument()
            self.documents = [first]
            self.activeId = first.id
            flushAllSnapshots()
        }
    }

    private func makeNewDocument() -> EditorDocument {
        let existingTitles = Set(documents.map(\.title))
        var n = 1
        while existingTitles.contains("new \(n)") {
            n += 1
        }
        nextNewCounter = n + 1
        return EditorDocument(title: "new \(n)", state: .unsavedEmpty)
    }

    public func scheduleSnapshotSave() {
        snapshotStatus = "正在写入快照…"
        debounceWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                self?.flushAllSnapshots()
            }
        }
        debounceWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: work)
    }

    /// Cmd+Q 退出或防抖触发时静默全量落盘，绝不弹窗
    public func flushAllSnapshots() {
        debounceWork?.cancel()
        var metas: [PersistedTabMeta] = []
        for doc in documents {
            let needsSnap = doc.state.showsDirtyDot || (doc.filePath == nil && !doc.content.isEmpty)
            if needsSnap {
                try? storage.saveSnapshot(tabId: doc.id, content: doc.content)
            } else {
                storage.removeSnapshot(tabId: doc.id)
            }
            metas.append(PersistedTabMeta(
                id: doc.id,
                title: doc.title,
                filePath: doc.filePath,
                stateRaw: doc.state.rawValue,
                languageRaw: doc.language.rawValue,
                encodingRaw: doc.encoding.rawValue,
                eol: doc.eol,
                cursorLocation: doc.cursorLocation,
                hasSnapshotFile: needsSnap
            ))
        }
        try? storage.saveSession(PersistedSession(activeTabId: activeId, nextNewCounter: nextNewCounter, tabs: metas))
        snapshotStatus = "快照已本地保存"
    }

    // MARK: - Tab Lifecycle (REQ-001, REQ-003)

    public func createNewTab() {
        let doc = makeNewDocument()
        documents.append(doc)
        selectTab(doc.id)
        flushAllSnapshots()
    }

    public func selectTab(_ id: UUID) {
        activeId = id
        if activeDocument.language != .markdown {
            markdownPreviewOnly = false
            if splitMode && splitDisplayMode == .markdownPreview {
                splitMode = false
            }
        }
        refreshFindMatches()
        objectWillChange.send()
        scheduleSnapshotSave()
    }

    public func requestCloseTab(_ id: UUID) {
        guard let doc = documents.first(where: { $0.id == id }) else { return }
        if doc.state.requiresCloseConfirmation && !doc.content.isEmpty {
            pendingCloseDocId = id
        } else {
            forceCloseTab(id)
        }
    }

    public func forceCloseTab(_ id: UUID) {
        guard let idx = documents.firstIndex(where: { $0.id == id }) else { return }
        let target = documents[idx]
        if documents.count == 1, target.state == .unsavedEmpty, target.content.isEmpty {
            if target.title != "new 1" {
                target.title = "new 1"
                nextNewCounter = 2
                objectWillChange.send()
                flushAllSnapshots()
            }
            pendingCloseDocId = nil
            return
        }
        storage.removeSnapshot(tabId: id)
        documents.remove(at: idx)
        if documents.isEmpty {
            let fresh = makeNewDocument()
            documents = [fresh]
            activeId = fresh.id
            markdownPreviewOnly = false
            splitMode = false
            filterMode = false
        } else if activeId == id {
            activeId = documents[max(0, idx - 1)].id
            if activeDocument.language != .markdown {
                markdownPreviewOnly = false
                if splitMode && splitDisplayMode == .markdownPreview {
                    splitMode = false
                }
            }
        }
        pendingCloseDocId = nil
        refreshFindMatches()
        flushAllSnapshots()
    }

    // MARK: - Open & Save Files (REQ-004, REQ-005, REQ-008)

    public func openFilePanel() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        if panel.runModal() == .OK {
            for url in panel.urls {
                openFile(url: url)
            }
        }
    }

    public func openFile(url: URL) {
        let path = url.path
        if let existing = documents.first(where: { $0.filePath == path }) {
            selectTab(existing.id)
            return
        }
        guard let data = try? Data(contentsOf: url) else {
            showAlert(title: "无法读取文件", message: "没有权限或文件已损坏：\(url.lastPathComponent)")
            return
        }
        guard let decoded = TextEncodingKind.decode(data) else {
            showAlert(title: "无法解码文本", message: "该文件可能为二进制文件：\(url.lastPathComponent)")
            return
        }
        let isLarge = data.count > 20 * 1024 * 1024 // ASM-001
        let eol = decoded.text.contains("\r\n") ? "CRLF" : "LF"
        let normalized = decoded.text.replacingOccurrences(of: "\r\n", with: "\n")
        let doc = EditorDocument(
            title: url.lastPathComponent,
            filePath: path,
            state: .fileClean,
            language: isLarge ? .plainText : SyntaxLanguage.detect(from: url.lastPathComponent),
            encoding: decoded.encoding,
            eol: eol,
            content: normalized,
            lastKnownModDate: fileModDate(path: path)
        )
        doc.isLargeFileDegraded = isLarge

        // Replace single untouched empty tab if present
        if documents.count == 1, documents[0].state == .unsavedEmpty, documents[0].content.isEmpty {
            documents = [doc]
        } else {
            documents.append(doc)
        }
        selectTab(doc.id)
        flushAllSnapshots()
    }

    @discardableResult
    public func saveDocument(_ doc: EditorDocument, forceSaveAs: Bool = false) -> Bool {
        var targetURL: URL
        if let path = doc.filePath, !forceSaveAs {
            targetURL = URL(fileURLWithPath: path)
        } else {
            let panel = NSSavePanel()
            panel.nameFieldStringValue = doc.title.contains(".") ? doc.title : "\(doc.title).txt"
            guard panel.runModal() == .OK, let url = panel.url else { return false }
            targetURL = url
        }

        let outputText = doc.eol == "CRLF" ? doc.content.replacingOccurrences(of: "\n", with: "\r\n") : doc.content
        guard let data = doc.encoding.encode(outputText) else {
            showAlert(title: "编码转换可能丢失字符", message: "当前文本包含 \(doc.encoding.rawValue) 无法表示的字符，请切换为 UTF-8 后再保存。")
            return false
        }
        do {
            try data.write(to: targetURL, options: .atomic)
            doc.filePath = targetURL.path
            doc.title = targetURL.lastPathComponent
            if doc.language == .plainText {
                doc.language = SyntaxLanguage.detect(from: doc.title)
            }
            doc.state = .fileClean
            doc.lastKnownModDate = fileModDate(path: targetURL.path)
            storage.removeSnapshot(tabId: doc.id)
            flushAllSnapshots()
            objectWillChange.send()
            return true
        } catch {
            showAlert(title: "保存失败", message: error.localizedDescription)
            return false
        }
    }

    // MARK: - Editing, Encoding & Line Operations (REQ-008, REQ-009)

    public func updateContent(of doc: EditorDocument, newText: String, pushUndo: Bool = false) {
        guard newText != doc.content else { return }
        if pushUndo {
            doc.undoHistory.append(doc.content)
            if doc.undoHistory.count > 60 { doc.undoHistory.removeFirst() }
        }
        doc.content = newText
        if doc.filePath != nil {
            doc.state = .fileDirty
        } else {
            doc.state = newText.isEmpty ? .unsavedEmpty : .unsavedDraft
        }
        objectWillChange.send()
        refreshFindMatches()
        scheduleSnapshotSave()
    }

    public func undoLastBatchOp() {
        let doc = activeDocument
        guard let prev = doc.undoHistory.popLast() else { return }
        updateContent(of: doc, newText: prev, pushUndo: false)
    }

    public func setEncoding(_ encName: String) {
        guard let enc = TextEncodingKind(rawValue: encName) else { return }
        let doc = activeDocument
        doc.encoding = enc
        if let path = doc.filePath, doc.state == .fileClean,
           let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
           let decoded = TextEncodingKind.decode(data, preferred: enc) {
            doc.content = decoded.text.replacingOccurrences(of: "\r\n", with: "\n")
        }
        objectWillChange.send()
        scheduleSnapshotSave()
    }

    public func setLanguage(_ langName: String) {
        guard let lang = SyntaxLanguage(rawValue: langName) else { return }
        activeDocument.language = lang
        objectWillChange.send()
        scheduleSnapshotSave()
    }

    public func toggleEol() {
        activeDocument.eol = activeDocument.eol == "LF" ? "CRLF" : "LF"
        objectWillChange.send()
        scheduleSnapshotSave()
    }

    public func applyLineOperation(_ transform: (String) -> String) {
        let doc = activeDocument
        let next = transform(doc.content)
        updateContent(of: doc, newText: next, pushUndo: true)
    }

    // MARK: - P1 (v0.2.0): JSON / XML Formatting & Split Diff

    public func formatActiveJSON(minify: Bool) {
        let doc = activeDocument
        do {
            let formatted = minify ? try TextFormatters.minifyJSON(doc.content) : try TextFormatters.prettyPrintJSON(doc.content)
            doc.language = .json
            updateContent(of: doc, newText: formatted, pushUndo: true)
        } catch {
            showAlert(title: minify ? "JSON 压缩失败" : "JSON 格式化失败", message: error.localizedDescription)
        }
    }

    public func formatActiveXML() {
        let doc = activeDocument
        do {
            let formatted = try TextFormatters.prettyPrintXML(doc.content)
            doc.language = .xml
            updateContent(of: doc, newText: formatted, pushUndo: true)
        } catch {
            showAlert(title: "XML 格式化失败", message: error.localizedDescription)
        }
    }

    public var compareDocument: EditorDocument? {
        if let id = compareDocId, let found = documents.first(where: { $0.id == id }) {
            return found
        }
        return documents.first(where: { $0.id != activeDocument.id }) ?? documents.first
    }

    public func toggleSplitCompare() {
        if !splitMode {
            if documents.count < 2 {
                let extra = makeNewDocument()
                documents.append(extra)
                compareDocId = extra.id
            } else if compareDocId == nil || compareDocId == activeDocument.id {
                compareDocId = documents.first(where: { $0.id != activeDocument.id })?.id
            }
            splitMode = true
        } else {
            splitMode = false
        }
    }

    // MARK: - v0.3.0: Command Palette & Live Log Filter

    public func closeCommandPalette() {
        showCommandPalette = false
        paletteQuery = ""
    }

    public func toggleFilterMode() {
        filterMode.toggle()
        if filterMode {
            splitMode = false
            refreshFilter()
        }
    }

    public func refreshFilter() {
        guard filterMode else { return }
        do {
            filteredLines = try FilterEngine.filterLines(
                in: activeDocument.content,
                query: filterQuery,
                matchCase: filterMatchCase,
                useRegex: filterUseRegex,
                invert: filterInvert
            )
            filterError = nil
        } catch {
            filteredLines = []
            filterError = error.localizedDescription
        }
    }

    public func extractFilteredToNewTab() {
        let joined = filteredLines.map { $0.text }.joined(separator: "\n")
        let doc = makeNewDocument()
        doc.content = joined
        doc.state = joined.isEmpty ? .unsavedEmpty : .unsavedDraft
        doc.language = activeDocument.language
        documents.append(doc)
        filterMode = false
        selectTab(doc.id)
        flushAllSnapshots()
    }

    public func jumpToLine(_ lineNumber: Int) {
        let lines = activeDocument.content.components(separatedBy: "\n")
        var offset = 0
        for i in 0..<min(max(0, lineNumber - 1), lines.count) {
            offset += (lines[i] as NSString).length + 1
        }
        let len = (lineNumber - 1 >= 0 && lineNumber - 1 < lines.count) ? (lines[lineNumber - 1] as NSString).length : 0
        selectionRequest = NSRange(location: offset, length: len)
    }

    // MARK: - v0.4.0: Find in Files, Dev Transforms & Font Zoom

    public func chooseFolderForSearch() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            folderSearchDir = url
            if !folderSearchQuery.isEmpty { runFolderSearch() }
        }
    }

    public func runFolderSearch() {
        guard let dir = folderSearchDir, !folderSearchQuery.isEmpty else { return }
        do {
            let result = try FolderSearchEngine.search(
                directory: dir,
                query: folderSearchQuery,
                extensionsFilter: folderSearchExts,
                matchCase: false,
                useRegex: folderSearchRegex
            )
            folderSearchHits = result.hits
            folderSearchError = nil
            folderSearchSummary = "扫描 \(result.scannedFiles) 个文件，命中 \(result.hits.count) 处"
        } catch {
            folderSearchHits = []
            folderSearchError = error.localizedDescription
            folderSearchSummary = ""
        }
    }

    public func openFolderSearchHit(_ hit: FolderSearchHit) {
        openFile(url: URL(fileURLWithPath: hit.filePath))
        jumpToLine(hit.lineNumber)
    }

    /// 针对当前选区（若有）或全文执行编解码转换，支持单步撤销
    public func applyDevTransform(name: String, _ transform: (String) throws -> String) {
        let doc = activeDocument
        let ns = doc.content as NSString
        let hasSelection = currentSelectionRange.length > 0 && (currentSelectionRange.location + currentSelectionRange.length <= ns.length)
        let targetText = hasSelection ? ns.substring(with: currentSelectionRange) : doc.content
        do {
            let converted = try transform(targetText)
            if hasSelection {
                let mutable = NSMutableString(string: doc.content)
                mutable.replaceCharacters(in: currentSelectionRange, with: converted)
                updateContent(of: doc, newText: mutable as String, pushUndo: true)
            } else {
                updateContent(of: doc, newText: converted, pushUndo: true)
            }
        } catch {
            showAlert(title: "\(name)失败", message: error.localizedDescription)
        }
    }

    public func adjustFontSize(delta: CGFloat) {
        let next = min(26, max(10, editorFontSize + delta))
        editorFontSize = next
        UserDefaults.standard.set(Double(next), forKey: "MacPadEditorFontSize")
    }

    public func resetFontSize() {
        editorFontSize = MacPadMetrics.codeDefaultSize
        UserDefaults.standard.set(Double(editorFontSize), forKey: "MacPadEditorFontSize")
    }

    // MARK: - v0.6.0: Lightweight Script Plugins & Optional Markdown Split Preview

    public func reloadPlugins() {
        plugins = pluginManager.discoverPlugins()
    }

    public func openPluginsFolder() {
        NSWorkspace.shared.open(pluginManager.pluginsDirectory)
    }

    public func runScriptPlugin(_ plugin: ScriptPlugin) {
        applyDevTransform(name: "插件「\(plugin.name)」") { input in
            try pluginManager.run(plugin, input: input)
        }
    }

    public func toggleMarkdownPreview() {
        if splitMode && splitDisplayMode == .markdownPreview {
            splitMode = false
        } else {
            filterMode = false
            splitDisplayMode = .markdownPreview
            splitMode = true
        }
    }

    // MARK: - Find, Replace & Cross-Tab Search (REQ-006, REQ-007)

    public func refreshFindMatches() {
        guard findOpen, !query.isEmpty else {
            matches = []
            currentMatchIndex = -1
            regexError = nil
            return
        }
        do {
            let found = try SearchEngine.findMatches(
                in: activeDocument.content,
                query: query,
                matchCase: matchCase,
                wholeWord: wholeWord,
                useRegex: useRegex
            )
            regexError = nil
            matches = found
            if found.isEmpty {
                currentMatchIndex = -1
            } else if currentMatchIndex < 0 || currentMatchIndex >= found.count {
                currentMatchIndex = 0
            }
        } catch {
            matches = []
            currentMatchIndex = -1
            regexError = error.localizedDescription
        }
    }

    public func jumpMatch(delta: Int) {
        guard !matches.isEmpty else { return }
        currentMatchIndex = (currentMatchIndex + delta + matches.count) % matches.count
        selectionRequest = matches[currentMatchIndex].range
    }

    public func replaceCurrentMatch() {
        guard !matches.isEmpty, currentMatchIndex >= 0 else { return }
        let doc = activeDocument
        let range = matches[currentMatchIndex].range
        let ns = NSMutableString(string: doc.content)
        ns.replaceCharacters(in: range, with: replacement)
        updateContent(of: doc, newText: ns as String, pushUndo: true)
    }

    public func replaceAllMatches() {
        do {
            let (replaced, count) = try SearchEngine.replaceAll(
                in: activeDocument.content,
                query: query,
                replacement: replacement,
                matchCase: matchCase,
                wholeWord: wholeWord,
                useRegex: useRegex
            )
            if count > 0 {
                updateContent(of: activeDocument, newText: replaced, pushUndo: true)
            }
        } catch {
            regexError = error.localizedDescription
        }
    }

    public func runCrossTabSearch() {
        guard !query.isEmpty, regexError == nil else { return }
        var items: [CrossTabHitItem] = []
        var tabCount = 0
        for doc in documents {
            if let found = try? SearchEngine.findMatches(in: doc.content, query: query, matchCase: matchCase, wholeWord: wholeWord, useRegex: useRegex), !found.isEmpty {
                tabCount += 1
                var seenLines = Set<Int>()
                for m in found where seenLines.insert(m.lineNumber).inserted {
                    items.append(CrossTabHitItem(tabTitle: doc.title, lineNumber: m.lineNumber, preview: m.linePreview))
                }
            }
        }
        crossTabItems = items
        crossTabSummary = "跨标签查找 “\(query)”：在 \(tabCount) 个标签命中 \(items.count) 行"
        showCrossTabDrawer = true
    }

    public func jumpToCrossTabItem(_ item: CrossTabHitItem) {
        guard let doc = documents.first(where: { $0.title == item.tabTitle }) else { return }
        selectTab(doc.id)
        let lines = doc.content.components(separatedBy: "\n")
        var offset = 0
        for i in 0..<min(item.lineNumber - 1, lines.count) {
            offset += (lines[i] as NSString).length + 1
        }
        let len = (item.lineNumber - 1 < lines.count) ? (lines[item.lineNumber - 1] as NSString).length : 0
        selectionRequest = NSRange(location: offset, length: len)
    }

    // MARK: - External File Monitor (REQ-010, PAGE-004)

    private func fileModDate(path: String) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: path)[.modificationDate]) as? Date
    }

    private func startExternalFileMonitor() {
        fileWatchTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.checkExternalFileChanges()
            }
        }
    }

    private func checkExternalFileChanges() {
        guard conflictDocId == nil else { return }
        for doc in documents {
            guard let path = doc.filePath, doc.state != .externalConflict else { continue }
            if !FileManager.default.fileExists(atPath: path) {
                doc.state = .externalConflict
                conflictDocId = doc.id
                conflictIsDeleted = true
                return
            }
            if let currentMod = fileModDate(path: path), let lastMod = doc.lastKnownModDate, currentMod > lastMod {
                doc.state = .externalConflict
                conflictDocId = doc.id
                conflictIsDeleted = false
                return
            }
        }
    }

    public func resolveExternalConflict(reloadOrKeepDraft: Bool) {
        guard let doc = conflictDoc else { return }
        if conflictIsDeleted {
            if reloadOrKeepDraft {
                doc.filePath = nil
                doc.state = .unsavedDraft
            } else {
                forceCloseTab(doc.id)
            }
        } else {
            if reloadOrKeepDraft, let path = doc.filePath,
               let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
               let decoded = TextEncodingKind.decode(data, preferred: doc.encoding) {
                doc.content = decoded.text.replacingOccurrences(of: "\r\n", with: "\n")
                doc.lastKnownModDate = fileModDate(path: path)
                doc.state = .fileClean
            } else {
                if let path = doc.filePath { doc.lastKnownModDate = fileModDate(path: path) }
                doc.state = .fileDirty
            }
        }
        conflictDocId = nil
        conflictIsDeleted = false
        flushAllSnapshots()
        objectWillChange.send()
    }

    public func installFinderNewTxtQuickAction() {
        do {
            try FinderQuickActionInstaller.install()
            let alert = NSAlert()
            alert.messageText = "已安装访达「新建 TXT 文件」"
            alert.informativeText = """
            使用方式：
            1. 在桌面或访达中，右键任意文件夹或文件 →「快速操作」→「新建 TXT 文件」，会在当前目录自动创建「新建文本文档.txt」并用记事本打开。
            2. 在桌面空白处，可点顶部菜单「访达 → 服务 → 在桌面或当前窗口新建 TXT」（也可在系统设置 → 键盘快捷键 → 服务 中给它绑一个全局快捷键）。

            如果右键里暂未显示，请到「系统设置 → 通用 → 登录项与扩展 → 访达」勾选「新建 TXT 文件」。
            """
            alert.alertStyle = .informational
            alert.runModal()
        } catch {
            showAlert(title: "安装失败", message: error.localizedDescription)
        }
    }

    public func uninstallFinderNewTxtQuickAction() {
        do {
            try FinderQuickActionInstaller.uninstall()
            let alert = NSAlert()
            alert.messageText = "已卸载访达「新建 TXT 文件」"
            alert.informativeText = "已从 ~/Library/Services 移除相关快速操作与服务。"
            alert.alertStyle = .informational
            alert.runModal()
        } catch {
            showAlert(title: "卸载失败", message: error.localizedDescription)
        }
    }

    private func showAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.runModal()
    }
}
