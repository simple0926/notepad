import SwiftUI
import AppKit
import MacPadCore
import MacPadUI

final class MacPadAppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillTerminate(_ notification: Notification) {
        // DEC-002 / REQ-002: Cmd+Q 退出零弹窗，静默全量落盘快照
        MainActor.assumeIsolated {
            EditorStore.shared.flushAllSnapshots()
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        MainActor.assumeIsolated {
            for url in urls {
                EditorStore.shared.openFile(url: url)
            }
        }
    }
}

@main
struct MacPadPlusApp: App {
    @NSApplicationDelegateAdaptor(MacPadAppDelegate.self) var appDelegate
    @ObservedObject private var store = EditorStore.shared

    var body: some Scene {
        WindowGroup("记事本") {
            MacPadMainView(store: store)
                .frame(minWidth: 640, minHeight: 480)
        }
        .defaultSize(width: 1100, height: 720)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("新建标签页") { store.createNewTab() }
                    .keyboardShortcut("n", modifiers: .command)
                Button("打开文件…") { store.openFilePanel() }
                    .keyboardShortcut("o", modifiers: .command)
                Divider()
                Button("保存") { store.saveDocument(store.activeDocument) }
                    .keyboardShortcut("s", modifiers: .command)
                Button("另存为…") { store.saveDocument(store.activeDocument, forceSaveAs: true) }
                    .keyboardShortcut("s", modifiers: [.command, .shift])
                Divider()
                Button("关闭当前标签") {
                    if let id = store.activeId { store.requestCloseTab(id) }
                }
                .keyboardShortcut("w", modifiers: .command)
                Divider()
                Button("安装访达右键「新建 TXT 文件」…") {
                    store.installFinderNewTxtQuickAction()
                }
                Button("卸载访达右键「新建 TXT 文件」") {
                    store.uninstallFinderNewTxtQuickAction()
                }
            }

            CommandMenu("查找") {
                Button("查找…") { store.findOpen = true }
                    .keyboardShortcut("f", modifiers: .command)
                Button("跨所有标签查找") {
                    store.findOpen = true
                    store.runCrossTabSearch()
                }
                .keyboardShortcut("f", modifiers: [.command, .shift])
                Divider()
                Button("在文件夹中全局搜索…") {
                    store.showFolderSearchDrawer.toggle()
                }
                .keyboardShortcut("g", modifiers: [.command, .shift])
            }

            CommandMenu("行操作") {
                Button("去除重复行") { store.applyLineOperation(LineOperations.deduplicate) }
                Button("删除空行") { store.applyLineOperation(LineOperations.removeEmptyLines) }
                Divider()
                Button("行升序排列 (A→Z)") { store.applyLineOperation(LineOperations.sortAscending) }
                Button("行降序排列 (Z→A)") { store.applyLineOperation(LineOperations.sortDescending) }
                Divider()
                Button("列编辑器（前缀 / 后缀 / 自增编号）…") { store.showColumnSheet = true }
                    .keyboardShortcut("c", modifiers: [.option])
                Divider()
                Button("撤销批量操作") { store.undoLastBatchOp() }
                    .keyboardShortcut("z", modifiers: [.command, .option])
            }

            CommandMenu("格式化") {
                Button("格式化 JSON") { store.formatActiveJSON(minify: false) }
                    .keyboardShortcut("j", modifiers: [.command, .shift])
                Button("压缩 JSON") { store.formatActiveJSON(minify: true) }
                    .keyboardShortcut("j", modifiers: [.command, .option])
                Divider()
                Button("格式化 XML") { store.formatActiveXML() }
                    .keyboardShortcut("x", modifiers: [.command, .shift])
                Divider()
                Button("Base64 编码") { store.applyDevTransform(name: "Base64 编码") { DevTransformations.base64Encode($0) } }
                Button("Base64 解码") { store.applyDevTransform(name: "Base64 解码") { try DevTransformations.base64Decode($0) } }
                Button("URL 编码") { store.applyDevTransform(name: "URL 编码") { DevTransformations.urlEncode($0) } }
                Button("URL 解码") { store.applyDevTransform(name: "URL 解码") { try DevTransformations.urlDecode($0) } }
                Button("Unix 时间戳转本地时间") { store.applyDevTransform(name: "时间戳转换") { try DevTransformations.convertUnixTimestamps($0) } }
                Button("JSON 字符串转义") { store.applyDevTransform(name: "JSON 转义") { DevTransformations.escapeJSONString($0) } }
                Button("JSON 字符串反转义") { store.applyDevTransform(name: "JSON 反转义") { try DevTransformations.unescapeJSONString($0) } }
            }

            CommandMenu("视图") {
                Button("命令面板…") {
                    store.reloadPlugins()
                    store.showCommandPalette.toggle()
                }
                .keyboardShortcut("k", modifiers: .command)
                Button(store.filterMode ? "退出实时日志过滤" : "实时日志过滤视图") {
                    store.toggleFilterMode()
                }
                .keyboardShortcut("l", modifiers: .command)
                Divider()
                Button(store.splitMode ? "退出双标签分屏" : "开启双标签分屏（编辑 / Diff / MD 预览）") {
                    store.toggleSplitCompare()
                }
                .keyboardShortcut("\\", modifiers: .command)
                Button("Markdown 分屏实时预览") {
                    store.toggleMarkdownPreview()
                }
                .keyboardShortcut("m", modifiers: [.command, .shift])
                Divider()
                Button(store.wordWrap ? "关闭自动换行 (Word Wrap)" : "开启自动换行 (Word Wrap)") {
                    store.wordWrap.toggle()
                }
                .keyboardShortcut("z", modifiers: .option)
                Button(store.showInvisibles ? "隐藏不可见字符" : "显示不可见字符 (· → ↵)") {
                    store.showInvisibles.toggle()
                }
                .keyboardShortcut("i", modifiers: .option)
                Divider()
                Button("放大字号") { store.adjustFontSize(delta: 1) }
                    .keyboardShortcut("+", modifiers: .command)
                Button("缩小字号") { store.adjustFontSize(delta: -1) }
                    .keyboardShortcut("-", modifiers: .command)
                Button("重置默认字号") { store.resetFontSize() }
                    .keyboardShortcut("0", modifiers: .command)
            }

            CommandMenu("插件") {
                if store.plugins.isEmpty {
                    Text("插件目录为空（放 .sh / .py / .js 脚本即可）")
                } else {
                    ForEach(store.plugins) { plugin in
                        Button("\(plugin.name) (\(plugin.kind))") {
                            store.runScriptPlugin(plugin)
                        }
                    }
                }
                Divider()
                Button("打开插件文件夹…") { store.openPluginsFolder() }
                Button("刷新插件列表") { store.reloadPlugins() }
            }
        }
    }
}

struct MacPadMainView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var store: EditorStore

    var body: some View {
        let p = MacPadPalette.resolved(for: colorScheme)
        let doc = store.activeDocument
        let linesCount = max(1, doc.content.components(separatedBy: "\n").count)
        let charsCount = doc.content.count

        VStack(spacing: 0) {
            HStack(spacing: 0) {
                QuietTabBar(
                    tabs: store.documents.map { $0.tabItem },
                    activeTabId: store.activeId,
                    onSelect: { store.selectTab($0) },
                    onClose: { store.requestCloseTab($0) },
                    onNewTab: { store.createNewTab() }
                )

                if doc.language == .markdown {
                    MarkdownModeSwitcher(store: store)
                        .padding(.trailing, 8)
                        .frame(height: MacPadMetrics.tabBarHeight)
                        .background(p.chromeBg.color)
                        .overlay(alignment: .bottom) {
                            Rectangle().fill(p.hairline.color).frame(height: 0.5)
                        }
                }
            }

            if doc.isLargeFileDegraded {
                LargeFileNoticeBanner {
                    doc.isLargeFileDegraded = false
                    store.objectWillChange.send()
                }
            }

            if store.filterMode {
                LiveFilterView(store: store)
            } else if store.markdownPreviewOnly && doc.language == .markdown {
                MarkdownPreviewView(markdown: doc.content)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if store.splitMode {
                SplitDiffView(store: store)
            } else {
                ZStack(alignment: .topTrailing) {
                    NativeCodeEditorView(
                        text: Binding(
                            get: { store.activeDocument.content },
                            set: { store.updateContent(of: store.activeDocument, newText: $0) }
                        ),
                        language: doc.language,
                        isLargeFileDegraded: doc.isLargeFileDegraded,
                        fontSize: store.editorFontSize,
                        wordWrap: store.wordWrap,
                        showInvisibles: store.showInvisibles,
                        searchMatches: store.matches,
                        currentMatchIndex: store.currentMatchIndex,
                        selectionRequest: $store.selectionRequest,
                        onCursorChange: { ln, col, loc, sel in
                            store.cursorLine = ln
                            store.cursorCol = col
                            store.activeDocument.cursorLocation = loc
                            store.currentSelectionRange = sel
                        },
                        onDropFiles: { urls in
                            for url in urls { store.openFile(url: url) }
                        }
                    )

                    if store.findOpen {
                        FindReplaceOverlay(
                            query: $store.query,
                            replacement: $store.replacement,
                            matchCase: $store.matchCase,
                            wholeWord: $store.wholeWord,
                            useRegex: $store.useRegex,
                            matchCountText: store.matchCountText,
                            regexError: store.regexError,
                            onPrev: { store.jumpMatch(delta: -1) },
                            onNext: { store.jumpMatch(delta: 1) },
                            onReplace: { store.replaceCurrentMatch() },
                            onReplaceAll: { store.replaceAllMatches() },
                            onCrossTab: { store.runCrossTabSearch() },
                            onClose: { store.findOpen = false }
                        )
                        .padding(12)
                    }
                }
            }

            if store.showFolderSearchDrawer {
                FindInFilesDrawer(store: store)
            }

            if store.showCrossTabDrawer {
                CrossTabResultsDrawer(
                    summary: store.crossTabSummary,
                    items: store.crossTabItems,
                    onSelect: { store.jumpToCrossTabItem($0) },
                    onClose: { store.showCrossTabDrawer = false }
                )
            }

            QuietStatusBar(
                cursorText: "Ln \(store.cursorLine), Col \(store.cursorCol)",
                countText: "\(linesCount) 行 · \(charsCount) 字符",
                snapshotText: store.snapshotStatus,
                language: doc.language.rawValue,
                eol: doc.eol,
                encoding: doc.encoding.rawValue,
                onSelectLanguage: { store.setLanguage($0) },
                onToggleEol: { store.toggleEol() },
                onSelectEncoding: { store.setEncoding($0) }
            )
        }
        .overlay {
            if store.showCommandPalette {
                CommandPaletteOverlay(store: store)
            }
        }
        .sheet(isPresented: $store.showColumnSheet) {
            ColumnEditorSheet(store: store)
        }
        .sheet(isPresented: Binding(
            get: { store.pendingCloseDoc != nil },
            set: { if !$0 { store.pendingCloseDocId = nil } }
        )) {
            if let closing = store.pendingCloseDoc {
                UnsavedCloseSheet(
                    tabTitle: closing.title,
                    onDiscard: { store.forceCloseTab(closing.id) },
                    onCancel: { store.pendingCloseDocId = nil },
                    onSave: {
                        if store.saveDocument(closing) {
                            store.forceCloseTab(closing.id)
                        }
                    }
                )
            }
        }
        .sheet(isPresented: Binding(
            get: { store.conflictDoc != nil },
            set: { if !$0 { store.conflictDocId = nil } }
        )) {
            if let conflict = store.conflictDoc {
                ExternalConflictSheet(
                    fileName: conflict.title,
                    isDeleted: store.conflictIsDeleted,
                    onPrimary: { store.resolveExternalConflict(reloadOrKeepDraft: true) },
                    onSecondary: { store.resolveExternalConflict(reloadOrKeepDraft: false) }
                )
            }
        }
    }
}

/// v0.6.1: 仅在 Markdown 文档时出现于顶栏右侧的三态图标切换器（纯编辑 / 分屏边写边看 / 纯预览）
struct MarkdownModeSwitcher: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var store: EditorStore

    var body: some View {
        let p = MacPadPalette.resolved(for: colorScheme)
        let mode = store.currentMarkdownViewMode
        HStack(spacing: 2) {
            modeBtn(icon: "pencil", help: "纯编辑模式", active: mode == .edit, palette: p) {
                store.setMarkdownViewMode(.edit)
            }
            modeBtn(icon: "rectangle.split.2x1", help: "分屏：左侧编辑 + 右侧实时预览 (⌘⇧M)", active: mode == .split, palette: p) {
                store.setMarkdownViewMode(.split)
            }
            modeBtn(icon: "eye", help: "纯阅读预览模式", active: mode == .previewOnly, palette: p) {
                store.setMarkdownViewMode(.previewOnly)
            }
        }
        .padding(2)
        .background(p.tabHoverBg.color)
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(p.hairline.color, lineWidth: 0.5)
        )
    }

    private func modeBtn(icon: String, help: String, active: Bool, palette p: MacPadPalette, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11.5, weight: active ? .semibold : .regular))
                .foregroundColor(active ? p.accent.color : p.textSecondary.color)
                .frame(width: 26, height: 22)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(active ? p.tabActiveBg.color : Color.clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}
