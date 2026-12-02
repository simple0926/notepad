import SwiftUI
import MacPadCore
import MacPadUI

/// v0.6.0: 分屏工作台（支持「双侧编辑」「差异对比 Diff」「MD 预览」一键切换，默认关闭）
struct SplitDiffView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var store: EditorStore

    var body: some View {
        let p = MacPadPalette.resolved(for: colorScheme)
        let leftDoc = store.activeDocument
        let rightDoc = store.compareDocument ?? leftDoc
        let rows = store.splitDisplayMode == .diff ? LineDiffEngine.diff(left: leftDoc.content, right: rightDoc.content) : []
        let added = rows.filter { $0.kind == .added }.count
        let removed = rows.filter { $0.kind == .removed }.count
        let changed = rows.filter { $0.kind == .changed }.count

        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text("左侧：\(leftDoc.title)")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(p.textPrimary.color)
                    .lineLimit(1)

                if store.splitDisplayMode != .markdownPreview {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.system(size: 10))
                        .foregroundColor(p.textMuted.color)

                    HStack(spacing: 4) {
                        Text("右侧：")
                            .font(.system(size: 11.5))
                            .foregroundColor(p.textSecondary.color)
                        Menu(rightDoc.title) {
                            ForEach(store.documents) { candidate in
                                Button(candidate.title) {
                                    store.compareDocId = candidate.id
                                }
                            }
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                    }
                } else {
                    Text("→ Markdown 实时预览")
                        .font(.system(size: 11.5))
                        .foregroundColor(p.textSecondary.color)
                }

                Picker("", selection: $store.splitDisplayMode) {
                    Text("双侧编辑").tag(EditorStore.SplitDisplayMode.dualEdit)
                    Text("差异对比").tag(EditorStore.SplitDisplayMode.diff)
                    Text("MD 预览").tag(EditorStore.SplitDisplayMode.markdownPreview)
                }
                .pickerStyle(.segmented)
                .frame(width: 220)
                .controlSize(.small)

                Spacer()

                if store.splitDisplayMode == .diff {
                    HStack(spacing: 8) {
                        Text("+\(added)").foregroundColor(p.success.color)
                        Text("-\(removed)").foregroundColor(p.danger.color)
                        Text("~\(changed)").foregroundColor(p.warning.color)
                    }
                    .font(.system(size: 11, design: .monospaced))
                }

                Button("退出分屏 (⌘\\)") {
                    store.splitMode = false
                }
                .font(.system(size: 11))
                .buttonStyle(.plain)
                .foregroundColor(p.accent.color)
            }
            .padding(.horizontal, MacPadMetrics.spaceMD)
            .frame(height: 32)
            .background(p.chromeBg.color)
            .overlay(alignment: .bottom) {
                Rectangle().fill(p.hairline.color).frame(height: 0.5)
            }

            switch store.splitDisplayMode {
            case .dualEdit:
                HSplitView {
                    NativeCodeEditorView(
                        text: Binding(
                            get: { leftDoc.content },
                            set: { store.updateContent(of: leftDoc, newText: $0) }
                        ),
                        language: leftDoc.language,
                        isLargeFileDegraded: leftDoc.isLargeFileDegraded,
                        fontSize: store.editorFontSize,
                        wordWrap: store.wordWrap,
                        showInvisibles: store.showInvisibles,
                        searchMatches: store.matches,
                        currentMatchIndex: store.currentMatchIndex,
                        selectionRequest: $store.selectionRequest,
                        onCursorChange: { ln, col, loc, sel in
                            store.cursorLine = ln
                            store.cursorCol = col
                            leftDoc.cursorLocation = loc
                            store.currentSelectionRange = sel
                        },
                        onDropFiles: { urls in
                            for url in urls { store.openFile(url: url) }
                        }
                    )
                    .frame(minWidth: 240)

                    NativeCodeEditorView(
                        text: Binding(
                            get: { rightDoc.content },
                            set: { store.updateContent(of: rightDoc, newText: $0) }
                        ),
                        language: rightDoc.language,
                        isLargeFileDegraded: rightDoc.isLargeFileDegraded,
                        fontSize: store.editorFontSize,
                        wordWrap: store.wordWrap,
                        showInvisibles: store.showInvisibles,
                        searchMatches: [],
                        currentMatchIndex: -1,
                        selectionRequest: .constant(nil),
                        onCursorChange: { _, _, loc, _ in
                            rightDoc.cursorLocation = loc
                        },
                        onDropFiles: { urls in
                            for url in urls { store.openFile(url: url) }
                        }
                    )
                    .frame(minWidth: 240)
                }

            case .markdownPreview:
                HSplitView {
                    NativeCodeEditorView(
                        text: Binding(
                            get: { leftDoc.content },
                            set: { store.updateContent(of: leftDoc, newText: $0) }
                        ),
                        language: leftDoc.language,
                        isLargeFileDegraded: leftDoc.isLargeFileDegraded,
                        fontSize: store.editorFontSize,
                        wordWrap: store.wordWrap,
                        showInvisibles: store.showInvisibles,
                        searchMatches: store.matches,
                        currentMatchIndex: store.currentMatchIndex,
                        selectionRequest: $store.selectionRequest,
                        onCursorChange: { ln, col, loc, sel in
                            store.cursorLine = ln
                            store.cursorCol = col
                            leftDoc.cursorLocation = loc
                            store.currentSelectionRange = sel
                        },
                        onDropFiles: { urls in
                            for url in urls { store.openFile(url: url) }
                        }
                    )
                    .frame(minWidth: 240)

                    MarkdownPreviewView(markdown: leftDoc.content)
                        .frame(minWidth: 240)
                }

            case .diff:
                ScrollView([.vertical, .horizontal]) {
                    LazyVStack(spacing: 0) {
                        ForEach(rows) { row in
                            HStack(spacing: 0) {
                                diffCell(
                                    lineNo: row.leftLineNumber,
                                    text: row.leftText,
                                    tint: leftTint(for: row.kind, palette: p),
                                    palette: p
                                )
                                Rectangle()
                                    .fill(p.hairline.color)
                                    .frame(width: 1)
                                diffCell(
                                    lineNo: row.rightLineNumber,
                                    text: row.rightText,
                                    tint: rightTint(for: row.kind, palette: p),
                                    palette: p
                                )
                            }
                        }
                    }
                    .frame(minWidth: 640, alignment: .leading)
                }
                .background(p.canvasBg.color)
            }
        }
    }

    private func diffCell(lineNo: Int?, text: String, tint: Color, palette p: MacPadPalette) -> some View {
        HStack(spacing: 0) {
            Text(lineNo.map(String.init) ?? "")
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundColor(p.gutterText.color)
                .frame(width: 40, alignment: .trailing)
                .padding(.trailing, 8)
                .frame(maxHeight: .infinity)
                .background(p.gutterBg.color)

            Text(text.isEmpty ? " " : text)
                .font(.system(size: store.editorFontSize, design: .monospaced))
                .foregroundColor(p.textPrimary.color)
                .padding(.horizontal, 10)
                .padding(.vertical, 2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(tint)
        }
        .frame(maxWidth: .infinity, minHeight: MacPadMetrics.codeLineHeight, alignment: .leading)
    }

    private func leftTint(for kind: DiffLineKind, palette p: MacPadPalette) -> Color {
        switch kind {
        case .removed: return p.danger.color.opacity(0.14)
        case .changed: return p.warning.color.opacity(0.14)
        case .added, .unchanged: return Color.clear
        }
    }

    private func rightTint(for kind: DiffLineKind, palette p: MacPadPalette) -> Color {
        switch kind {
        case .added: return p.success.color.opacity(0.15)
        case .changed: return p.warning.color.opacity(0.14)
        case .removed, .unchanged: return Color.clear
        }
    }
}
