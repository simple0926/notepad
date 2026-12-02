import SwiftUI

/// PAGE-002 查找与替换浮层（含非法正则实时校验与禁用态）
public struct FindReplaceOverlay: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding public var query: String
    @Binding public var replacement: String
    @Binding public var matchCase: Bool
    @Binding public var wholeWord: Bool
    @Binding public var useRegex: Bool
    public let matchCountText: String
    public let regexError: String?
    public let onPrev: () -> Void
    public let onNext: () -> Void
    public let onReplace: () -> Void
    public let onReplaceAll: () -> Void
    public let onCrossTab: () -> Void
    public let onClose: () -> Void

    public init(
        query: Binding<String>,
        replacement: Binding<String>,
        matchCase: Binding<Bool>,
        wholeWord: Binding<Bool>,
        useRegex: Binding<Bool>,
        matchCountText: String,
        regexError: String?,
        onPrev: @escaping () -> Void,
        onNext: @escaping () -> Void,
        onReplace: @escaping () -> Void,
        onReplaceAll: @escaping () -> Void,
        onCrossTab: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self._query = query
        self._replacement = replacement
        self._matchCase = matchCase
        self._wholeWord = wholeWord
        self._useRegex = useRegex
        self.matchCountText = matchCountText
        self.regexError = regexError
        self.onPrev = onPrev
        self.onNext = onNext
        self.onReplace = onReplace
        self.onReplaceAll = onReplaceAll
        self.onCrossTab = onCrossTab
        self.onClose = onClose
    }

    private var actionsDisabled: Bool {
        query.isEmpty || regexError != nil
    }

    public var body: some View {
        let p = MacPadPalette.resolved(for: colorScheme)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                TextField("查找内容…", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, design: .monospaced))
                    .padding(.horizontal, 7)
                    .frame(height: 24)
                    .background(p.inputBg.color)
                    .clipShape(RoundedRectangle(cornerRadius: MacPadMetrics.controlRadius))
                    .overlay(
                        RoundedRectangle(cornerRadius: MacPadMetrics.controlRadius)
                            .stroke(regexError != nil ? p.danger.color : p.hairline.color, lineWidth: regexError != nil ? 1.5 : 1)
                    )

                toggleButton("Aa", isOn: $matchCase, palette: p, help: "区分大小写")
                toggleButton("W", isOn: $wholeWord, palette: p, help: "整词匹配")
                toggleButton(".*", isOn: $useRegex, palette: p, help: "正则表达式")

                Text(regexError != nil ? "Err" : matchCountText)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(regexError != nil ? p.danger.color : p.textSecondary.color)
                    .frame(minWidth: 36)

                Button(action: onPrev) { Image(systemName: "chevron.up") }
                    .buttonStyle(.plain).disabled(actionsDisabled)
                Button(action: onNext) { Image(systemName: "chevron.down") }
                    .buttonStyle(.plain).disabled(actionsDisabled)
                Button(action: onClose) { Image(systemName: "xmark") }
                    .buttonStyle(.plain)
                    .foregroundColor(p.textMuted.color)
            }

            if let err = regexError {
                Text("正则错误：\(err)")
                    .font(.system(size: 11))
                    .foregroundColor(p.danger.color)
                    .lineLimit(2)
            }

            HStack(spacing: 5) {
                TextField("替换为…", text: $replacement)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, design: .monospaced))
                    .padding(.horizontal, 7)
                    .frame(height: 24)
                    .background(p.inputBg.color)
                    .clipShape(RoundedRectangle(cornerRadius: MacPadMetrics.controlRadius))
                    .overlay(
                        RoundedRectangle(cornerRadius: MacPadMetrics.controlRadius)
                            .stroke(p.hairline.color, lineWidth: 1)
                    )

                smallAction("替换", disabled: actionsDisabled, palette: p, action: onReplace)
                smallAction("全替", disabled: actionsDisabled, palette: p, action: onReplaceAll)
                smallAction("跨标签", disabled: actionsDisabled, palette: p, emphasized: true, action: onCrossTab)
            }
        }
        .padding(8)
        .frame(width: MacPadMetrics.findOverlayWidth)
        .background(p.overlayBg.color)
        .clipShape(RoundedRectangle(cornerRadius: MacPadMetrics.overlayRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: MacPadMetrics.overlayRadius, style: .continuous)
                .stroke(p.hairline.color, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.14), radius: 14, y: 6)
    }

    private func toggleButton(_ label: String, isOn: Binding<Bool>, palette: MacPadPalette, help: String) -> some View {
        Button(action: { isOn.wrappedValue.toggle() }) {
            Text(label)
                .font(.system(size: 11, weight: isOn.wrappedValue ? .semibold : .regular, design: .monospaced))
                .foregroundColor(isOn.wrappedValue ? palette.accent.color : palette.textSecondary.color)
                .padding(.horizontal, 5)
                .frame(height: 22)
                .background(isOn.wrappedValue ? palette.accentSoft.color : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 5))
                .overlay(
                    RoundedRectangle(cornerRadius: 5)
                        .stroke(isOn.wrappedValue ? palette.accent.color : palette.hairline.color, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .help(help)
    }

    private func smallAction(_ title: String, disabled: Bool, palette: MacPadPalette, emphasized: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: emphasized ? .medium : .regular))
                .foregroundColor(emphasized ? palette.accent.color : palette.textPrimary.color)
                .padding(.horizontal, 7)
                .frame(height: 22)
                .background(palette.inputBg.color)
                .clipShape(RoundedRectangle(cornerRadius: 5))
                .overlay(
                    RoundedRectangle(cornerRadius: 5)
                        .stroke(emphasized ? palette.accent.color.opacity(0.6) : palette.hairline.color, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.45 : 1)
    }
}

/// PAGE-001 底部极简状态栏（Quiet Chrome 低存在感）
public struct QuietStatusBar: View {
    @Environment(\.colorScheme) private var colorScheme
    public let cursorText: String
    public let countText: String
    public let snapshotText: String
    public let language: String
    public let eol: String
    public let encoding: String
    public let onSelectLanguage: (String) -> Void
    public let onToggleEol: () -> Void
    public let onSelectEncoding: (String) -> Void

    public init(
        cursorText: String,
        countText: String,
        snapshotText: String,
        language: String,
        eol: String,
        encoding: String,
        onSelectLanguage: @escaping (String) -> Void,
        onToggleEol: @escaping () -> Void,
        onSelectEncoding: @escaping (String) -> Void
    ) {
        self.cursorText = cursorText
        self.countText = countText
        self.snapshotText = snapshotText
        self.language = language
        self.eol = eol
        self.encoding = encoding
        self.onSelectLanguage = onSelectLanguage
        self.onToggleEol = onToggleEol
        self.onSelectEncoding = onSelectEncoding
    }

    public var body: some View {
        let p = MacPadPalette.resolved(for: colorScheme)
        HStack(spacing: 12) {
            Text(cursorText)
            Text(countText)
            HStack(spacing: 4) {
                Circle().fill(p.success.color).frame(width: 6, height: 6)
                Text(snapshotText)
            }
            .foregroundColor(p.textMuted.color)

            Spacer()

            Menu(language) {
                ForEach(["Plain Text", "JSON", "SQL", "Log", "Markdown"], id: \.self) { lang in
                    Button(lang) { onSelectLanguage(lang) }
                }
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Button(eol, action: onToggleEol)
                .buttonStyle(.plain)
                .help("点击切换换行符 (LF / CRLF)")

            Menu(encoding) {
                Button("UTF-8") { onSelectEncoding("UTF-8") }
                Button("GB18030 (GBK)") { onSelectEncoding("GB18030 (GBK)") }
                Button("UTF-16") { onSelectEncoding("UTF-16") }
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
        .font(.system(size: MacPadMetrics.uiStatusSize))
        .foregroundColor(p.textSecondary.color)
        .padding(.horizontal, MacPadMetrics.spaceMD)
        .frame(height: MacPadMetrics.statusBarHeight)
        .background(p.statusBg.color)
        .overlay(alignment: .top) {
            Rectangle().fill(p.hairline.color).frame(height: 0.5)
        }
    }
}
