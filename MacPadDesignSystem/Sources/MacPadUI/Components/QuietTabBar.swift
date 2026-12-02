import SwiftUI

/// PAGE-001 顶部轻量多标签栏（方向 A × Quiet Chrome）
/// - 激活标签采用紧凑贴合内容的浮起胶囊
/// - 脏态仅用克制圆点指示，不抢正文焦点
public struct QuietTabBar: View {
    @Environment(\.colorScheme) private var colorScheme
    public let tabs: [QuietTabItem]
    public let activeTabId: UUID?
    public let onSelect: (UUID) -> Void
    public let onClose: (UUID) -> Void
    public let onNewTab: () -> Void

    public init(
        tabs: [QuietTabItem],
        activeTabId: UUID?,
        onSelect: @escaping (UUID) -> Void,
        onClose: @escaping (UUID) -> Void,
        onNewTab: @escaping () -> Void
    ) {
        self.tabs = tabs
        self.activeTabId = activeTabId
        self.onSelect = onSelect
        self.onClose = onClose
        self.onNewTab = onNewTab
    }

    public var body: some View {
        let p = MacPadPalette.resolved(for: colorScheme)
        HStack(spacing: MacPadMetrics.spaceXS) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: MacPadMetrics.spaceXS) {
                    ForEach(tabs) { tab in
                        QuietTabPill(
                            tab: tab,
                            isActive: tab.id == activeTabId,
                            palette: p,
                            onSelect: { onSelect(tab.id) },
                            onClose: { onClose(tab.id) }
                        )
                    }
                }
                .padding(.horizontal, MacPadMetrics.spaceSM)
            }

            Button(action: onNewTab) {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(p.textSecondary.color)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("新建标签页 (⌘N)")
            .accessibilityLabel("新建标签页")
            .padding(.trailing, MacPadMetrics.spaceSM)
        }
        .frame(height: MacPadMetrics.tabBarHeight)
        .background(p.chromeBg.color)
        .overlay(alignment: .bottom) {
            Rectangle().fill(p.hairline.color).frame(height: 0.5)
        }
    }
}

private struct QuietTabPill: View {
    let tab: QuietTabItem
    let isActive: Bool
    let palette: MacPadPalette
    let onSelect: () -> Void
    let onClose: () -> Void
    private var hoverState = State(initialValue: false)
    private var isHovered: Bool { hoverState.wrappedValue }

    var body: some View {
        HStack(spacing: 6) {
            if tab.state.showsDirtyDot {
                Circle()
                    .fill(palette.accent.color)
                    .frame(width: 6, height: 6)
                    .accessibilityLabel("有未保存更改")
            }

            Text(tab.title)
                .font(.system(size: MacPadMetrics.uiControlSize, weight: isActive ? .medium : .regular))
                .foregroundColor(isActive ? palette.textPrimary.color : palette.textSecondary.color)
                .lineLimit(1)
                .truncationMode(.middle)

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(palette.textMuted.color)
                    .frame(width: 16, height: 16)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .opacity(isHovered || isActive ? 1 : 0)
            .accessibilityLabel("关闭 \(tab.title)")
        }
        .padding(.horizontal, 10)
        .frame(height: MacPadMetrics.tabHeight)
        .frame(minWidth: MacPadMetrics.tabMinWidth, maxWidth: MacPadMetrics.tabMaxWidth)
        .background(
            RoundedRectangle(cornerRadius: MacPadMetrics.tabRadius, style: .continuous)
                .fill(isActive ? palette.tabActiveBg.color : (isHovered ? palette.tabHoverBg.color : Color.clear))
                .shadow(color: isActive ? Color.black.opacity(0.08) : .clear, radius: 2, y: 1)
        )
        .contentShape(Rectangle())
        .onHover { hoverState.wrappedValue = $0 }
        .onTapGesture(perform: onSelect)
    }
}
