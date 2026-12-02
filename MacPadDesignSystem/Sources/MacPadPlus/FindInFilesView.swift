import SwiftUI
import AppKit
import MacPadCore
import MacPadUI

/// v0.4.0: 文件夹全局搜索面板（Cmd+Shift+G，Find in Files）
struct FindInFilesDrawer: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var store: EditorStore

    var body: some View {
        let p = MacPadPalette.resolved(for: colorScheme)
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "folder.badge.questionmark")
                    .foregroundColor(p.accent.color)

                Button(store.folderSearchDir?.lastPathComponent ?? "选择搜索文件夹…") {
                    store.chooseFolderForSearch()
                }
                .font(.system(size: 11.5, weight: .medium))
                .buttonStyle(.bordered)
                .controlSize(.small)

                TextField("在文件夹中搜索（支持正则）…", text: $store.folderSearchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, design: .monospaced))
                    .padding(.horizontal, 8)
                    .frame(height: 24)
                    .background(p.inputBg.color)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(store.folderSearchError != nil ? p.danger.color : p.hairline.color, lineWidth: 1)
                    )
                    .onSubmit { store.runFolderSearch() }

                TextField("后缀如 log,json", text: $store.folderSearchExts)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5, design: .monospaced))
                    .padding(.horizontal, 7)
                    .frame(width: 110, height: 24)
                    .background(p.inputBg.color)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(p.hairline.color, lineWidth: 1))
                    .onSubmit { store.runFolderSearch() }

                Toggle(".*", isOn: $store.folderSearchRegex)
                    .toggleStyle(.button)
                    .controlSize(.small)

                Button("搜索") { store.runFolderSearch() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(store.folderSearchDir == nil || store.folderSearchQuery.isEmpty)

                Spacer()

                Text(store.folderSearchSummary)
                    .font(.system(size: 11))
                    .foregroundColor(p.textSecondary.color)

                Button(action: { store.showFolderSearchDrawer = false }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(p.textMuted.color)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, MacPadMetrics.spaceMD)
            .frame(height: 36)
            .background(p.chromeBg.color)
            .overlay(alignment: .bottom) {
                Rectangle().fill(p.hairline.color).frame(height: 0.5)
            }

            if let err = store.folderSearchError {
                Text("搜索错误：\(err)")
                    .font(.system(size: 11.5))
                    .foregroundColor(p.danger.color)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if store.folderSearchHits.isEmpty {
                Text(store.folderSearchDir == nil ? "先点击左侧按钮选择一个本地目录，再输入关键词回车搜索" : "暂无命中结果（自动跳过 .git、node_modules 与二进制文件）")
                    .font(.system(size: 11.5))
                    .foregroundColor(p.textMuted.color)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(store.folderSearchHits) { hit in
                            Button(action: { store.openFolderSearchHit(hit) }) {
                                HStack(spacing: 8) {
                                    Text(hit.fileName)
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundColor(p.textPrimary.color)
                                        .frame(width: 140, alignment: .leading)
                                        .lineLimit(1)
                                    Text("L\(hit.lineNumber)")
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(p.accent.color)
                                        .frame(width: 40, alignment: .trailing)
                                    Text(hit.linePreview)
                                        .font(.system(size: 11.5, design: .monospaced))
                                        .foregroundColor(p.textSecondary.color)
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                    Spacer()
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 4)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .frame(height: 196)
        .background(p.gutterBg.color)
        .overlay(alignment: .top) {
            Rectangle().fill(p.hairline.color).frame(height: 0.5)
        }
    }
}
