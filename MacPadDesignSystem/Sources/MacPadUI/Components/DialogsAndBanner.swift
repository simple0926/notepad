import SwiftUI

/// PAGE-002 跨标签查找结果抽屉
public struct CrossTabHitItem: Identifiable, Sendable {
    public let id: UUID
    public let tabTitle: String
    public let lineNumber: Int
    public let preview: String

    public init(id: UUID = UUID(), tabTitle: String, lineNumber: Int, preview: String) {
        self.id = id
        self.tabTitle = tabTitle
        self.lineNumber = lineNumber
        self.preview = preview
    }
}

public struct CrossTabResultsDrawer: View {
    @Environment(\.colorScheme) private var colorScheme
    public let summary: String
    public let items: [CrossTabHitItem]
    public let onSelect: (CrossTabHitItem) -> Void
    public let onClose: () -> Void

    public init(summary: String, items: [CrossTabHitItem], onSelect: @escaping (CrossTabHitItem) -> Void, onClose: @escaping () -> Void) {
        self.summary = summary
        self.items = items
        self.onSelect = onSelect
        self.onClose = onClose
    }

    public var body: some View {
        let p = MacPadPalette.resolved(for: colorScheme)
        VStack(spacing: 0) {
            HStack {
                Text(summary)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(p.textSecondary.color)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(p.textMuted.color)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, MacPadMetrics.spaceMD)
            .frame(height: 26)
            .background(p.chromeBg.color)
            .overlay(alignment: .bottom) {
                Rectangle().fill(p.hairline.color).frame(height: 0.5)
            }

            if items.isEmpty {
                Text("当前已打开标签页中未命中结果")
                    .font(.system(size: 12))
                    .foregroundColor(p.textMuted.color)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(items) { item in
                            Button(action: { onSelect(item) }) {
                                HStack(spacing: 8) {
                                    Text(item.tabTitle)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundColor(p.textPrimary.color)
                                        .frame(width: 110, alignment: .leading)
                                        .lineLimit(1)
                                    Text("L\(item.lineNumber)")
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(p.accent.color)
                                        .frame(width: 36, alignment: .trailing)
                                    Text(item.preview)
                                        .font(.system(size: 11.5, design: .monospaced))
                                        .foregroundColor(p.textSecondary.color)
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                    Spacer()
                                }
                                .padding(.horizontal, 10)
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
        .frame(height: 136)
        .background(p.gutterBg.color)
        .overlay(alignment: .top) {
            Rectangle().fill(p.hairline.color).frame(height: 0.5)
        }
    }
}

/// PAGE-001 大文件 (>20MB) 自动降级纯文本提示条 (ASM-001)
public struct LargeFileNoticeBanner: View {
    @Environment(\.colorScheme) private var colorScheme
    public let message: String
    public let onDismiss: () -> Void

    public init(message: String = "大文件 (>20MB) 已自动切换纯文本模式以保证流畅", onDismiss: @escaping () -> Void) {
        self.message = message
        self.onDismiss = onDismiss
    }

    public var body: some View {
        let p = MacPadPalette.resolved(for: colorScheme)
        HStack(spacing: 8) {
            Image(systemName: "bolt.fill")
                .font(.system(size: 11))
                .foregroundColor(p.warning.color)
            Text(message)
                .font(.system(size: 11.5))
                .foregroundColor(p.textPrimary.color)
            Spacer()
            Button("知道了", action: onDismiss)
                .font(.system(size: 11))
                .buttonStyle(.plain)
                .foregroundColor(p.accent.color)
        }
        .padding(.horizontal, MacPadMetrics.spaceMD)
        .frame(height: 28)
        .background(p.warning.color.opacity(0.11))
        .overlay(alignment: .bottom) {
            Rectangle().fill(p.warning.color.opacity(0.25)).frame(height: 0.5)
        }
    }
}

/// PAGE-003 未保存标签关闭确认弹窗
public struct UnsavedCloseSheet: View {
    @Environment(\.colorScheme) private var colorScheme
    public let tabTitle: String
    public let onDiscard: () -> Void
    public let onCancel: () -> Void
    public let onSave: () -> Void

    public init(tabTitle: String, onDiscard: @escaping () -> Void, onCancel: @escaping () -> Void, onSave: @escaping () -> Void) {
        self.tabTitle = tabTitle
        self.onDiscard = onDiscard
        self.onCancel = onCancel
        self.onSave = onSave
    }

    public var body: some View {
        let p = MacPadPalette.resolved(for: colorScheme)
        VStack(spacing: 12) {
            Image(systemName: "doc.text")
                .font(.system(size: 26))
                .foregroundColor(p.accent.color)
            Text("是否保存对“\(tabTitle)”的更改？")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(p.textPrimary.color)
                .multilineTextAlignment(.center)
            Text("你正在手动关闭未保存标签页。若不保存，草稿快照将被清除。（直接 ⌘Q 退出不会弹窗，下次自动恢复）")
                .font(.system(size: 12))
                .foregroundColor(p.textSecondary.color)
                .multilineTextAlignment(.center)
            HStack(spacing: 8) {
                Button("不保存", role: .destructive, action: onDiscard)
                Button("取消", role: .cancel, action: onCancel)
                Button("保存", action: onSave).keyboardShortcut(.defaultAction)
            }
            .padding(.top, 4)
        }
        .padding(20)
        .frame(width: 340)
        .background(p.overlayBg.color)
    }
}

/// PAGE-004 外部文件变更提示弹窗
public struct ExternalConflictSheet: View {
    @Environment(\.colorScheme) private var colorScheme
    public let fileName: String
    public let isDeleted: Bool
    public let onPrimary: () -> Void
    public let onSecondary: () -> Void

    public init(fileName: String, isDeleted: Bool = false, onPrimary: @escaping () -> Void, onSecondary: @escaping () -> Void) {
        self.fileName = fileName
        self.isDeleted = isDeleted
        self.onPrimary = onPrimary
        self.onSecondary = onSecondary
    }

    public var body: some View {
        let p = MacPadPalette.resolved(for: colorScheme)
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 26))
                .foregroundColor(p.warning.color)
            Text(isDeleted ? "“\(fileName)”已被外部移除" : "“\(fileName)”已在外部被修改")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(p.textPrimary.color)
            Text(isDeleted ? "原磁盘路径已不存在。你可以保留当前内容转为未保存草稿，或关闭此标签。" : "检测到磁盘原文件已被外部程序更新。是否重新加载磁盘最新版本？")
                .font(.system(size: 12))
                .foregroundColor(p.textSecondary.color)
                .multilineTextAlignment(.center)
            HStack(spacing: 8) {
                Button(isDeleted ? "关闭标签" : "保留当前", action: onSecondary)
                Button(isDeleted ? "保留为草稿" : "重新加载", action: onPrimary)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.top, 4)
        }
        .padding(20)
        .frame(width: 340)
        .background(p.overlayBg.color)
    }
}
