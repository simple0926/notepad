import SwiftUI
import AppKit
import MacPadCore
import MacPadUI

/// v0.3.0: Cmd+K 现代命令面板（彻底告别 10 层 Win32 菜单）
struct PaletteAction: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let shortcut: String
    let keywords: String
    let run: () -> Void
}

struct CommandPaletteOverlay: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var store: EditorStore

    private var allActions: [PaletteAction] {
        var list: [PaletteAction] = [
            PaletteAction(title: "新建标签页", subtitle: "创建未保存草稿 new N", shortcut: "⌘N", keywords: "new tab 新建 标签", run: { store.createNewTab() }),
            PaletteAction(title: "打开本地文件…", subtitle: "自动识别 UTF-8 / GBK 与高亮", shortcut: "⌘O", keywords: "open file 打开", run: { store.openFilePanel() }),
            PaletteAction(title: "保存当前标签", subtitle: "写回磁盘并清除脏态", shortcut: "⌘S", keywords: "save 保存", run: { store.saveDocument(store.activeDocument) }),
            PaletteAction(title: "开启 / 关闭实时日志过滤视图", subtitle: "输入关键词瞬间只看命中行，支持提取到新标签", shortcut: "⌘L", keywords: "filter log 过滤 日志 书签", run: { store.toggleFilterMode() }),
            PaletteAction(title: "开启 / 关闭双标签分屏（编辑 / Diff / MD 预览）", subtitle: "左右同步编辑、差异对比或实时 Markdown 预览", shortcut: "⌘\\", keywords: "split diff 分屏 对比", run: { store.toggleSplitCompare() }),
            PaletteAction(title: "Markdown 分屏实时预览", subtitle: "默认关闭，一键右侧预览排版（不建目录树）", shortcut: "⌘⇧M", keywords: "markdown md preview 预览 排版", run: { store.toggleMarkdownPreview() }),
            PaletteAction(title: "打开本地脚本插件目录…", subtitle: "放入 .sh / .py / .js 即可在 ⌘K 一键处理文本", shortcut: "", keywords: "plugin script folder 插件 脚本 目录", run: { store.openPluginsFolder() }),
            PaletteAction(title: "刷新本地插件列表", subtitle: "重新扫描 plugins 目录中的脚本", shortcut: "", keywords: "reload refresh plugin 刷新 插件", run: { store.reloadPlugins() }),
            PaletteAction(title: "列编辑器（前缀 / 后缀 / 自增编号）", subtitle: "等价 Notepad++ Alt+C 列编辑", shortcut: "⌥C", keywords: "column number prefix suffix 列编辑 编号 前缀 后缀", run: { store.showColumnSheet = true }),
            PaletteAction(title: "格式化 JSON", subtitle: "美化缩进并按 Key 排序", shortcut: "⌘⇧J", keywords: "json format pretty 格式化", run: { store.formatActiveJSON(minify: false) }),
            PaletteAction(title: "压缩 JSON", subtitle: "去除空白压缩为单行", shortcut: "⌘⌥J", keywords: "json minify compact 压缩", run: { store.formatActiveJSON(minify: true) }),
            PaletteAction(title: "格式化 XML", subtitle: "自动缩进排版 XML", shortcut: "⌘⇧X", keywords: "xml format 格式化", run: { store.formatActiveXML() }),
            PaletteAction(title: "去除重复行", subtitle: "保留首次出现顺序（可撤销）", shortcut: "", keywords: "dedupe unique 去重 行操作", run: { store.applyLineOperation(LineOperations.deduplicate) }),
            PaletteAction(title: "删除空行", subtitle: "移除纯空白行（可撤销）", shortcut: "", keywords: "empty blank 删除空行", run: { store.applyLineOperation(LineOperations.removeEmptyLines) }),
            PaletteAction(title: "行升序排列 (A→Z)", subtitle: "按自然字典序升序", shortcut: "", keywords: "sort asc 升序 排序", run: { store.applyLineOperation(LineOperations.sortAscending) }),
            PaletteAction(title: "行降序排列 (Z→A)", subtitle: "按自然字典序降序", shortcut: "", keywords: "sort desc 降序 排序", run: { store.applyLineOperation(LineOperations.sortDescending) }),
            PaletteAction(title: "查找与正则替换", subtitle: "打开浮层查找条", shortcut: "⌘F", keywords: "find replace regex 查找 替换 正则", run: { store.findOpen = true }),
            PaletteAction(title: "跨所有打开标签查找", subtitle: "扫描全部打开标签并列出命中行", shortcut: "⌘⇧F", keywords: "cross tab search 跨标签", run: { store.findOpen = true; store.runCrossTabSearch() }),
            PaletteAction(title: "文件夹全局搜索 (Find in Files)", subtitle: "递归搜本地目录，自动跳过 .git 与二进制", shortcut: "⌘⇧G", keywords: "folder directory grep find in files 文件夹 全局搜索", run: { store.showFolderSearchDrawer = true }),
            PaletteAction(title: "Base64 编码", subtitle: "对选区或全文执行 Base64 编码", shortcut: "", keywords: "base64 encode 编码", run: { store.applyDevTransform(name: "Base64 编码") { DevTransformations.base64Encode($0) } }),
            PaletteAction(title: "Base64 解码", subtitle: "对选区或全文执行 Base64 解码", shortcut: "", keywords: "base64 decode 解码", run: { store.applyDevTransform(name: "Base64 解码") { try DevTransformations.base64Decode($0) } }),
            PaletteAction(title: "URL 编码 / 解码（解码优先）", subtitle: "还原 %E4%B8%AD 乱码参数", shortcut: "", keywords: "url decode 编码 解码", run: { store.applyDevTransform(name: "URL 解码") { try DevTransformations.urlDecode($0) } }),
            PaletteAction(title: "Unix 时间戳转本地时间", subtitle: "自动识别 10 位秒 / 13 位毫秒时间戳", shortcut: "", keywords: "unix timestamp date time 时间戳 日志", run: { store.applyDevTransform(name: "时间戳转换") { try DevTransformations.convertUnixTimestamps($0) } }),
            PaletteAction(title: "JSON 字符串转义", subtitle: "将换行和引号转义为单行 JSON 字符串", shortcut: "", keywords: "json escape 转义", run: { store.applyDevTransform(name: "JSON 转义") { DevTransformations.escapeJSONString($0) } }),
            PaletteAction(title: "JSON 字符串反转义", subtitle: "还原 \\n 和 \\\" 为可读文本", shortcut: "", keywords: "json unescape 反转义", run: { store.applyDevTransform(name: "JSON 反转义") { try DevTransformations.unescapeJSONString($0) } }),
            PaletteAction(title: "放大代码字号", subtitle: "实时放大编辑区字号", shortcut: "⌘+", keywords: "zoom font larger 放大 字号", run: { store.adjustFontSize(delta: 1) }),
            PaletteAction(title: "缩小代码字号", subtitle: "实时缩小编辑区字号", shortcut: "⌘-", keywords: "zoom font smaller 缩小 字号", run: { store.adjustFontSize(delta: -1) }),
            PaletteAction(title: "切换自动换行 (Word Wrap)", subtitle: "长日志/文本自动折行显示", shortcut: "⌥Z", keywords: "word wrap 自动换行 折行", run: { store.wordWrap.toggle() }),
            PaletteAction(title: "显示 / 隐藏不可见字符", subtitle: "显示空格 ·、Tab → 与换行符 ↵", shortcut: "⌥I", keywords: "invisibles whitespace tab space 不可见字符 空格 换行符", run: { store.showInvisibles.toggle() }),
            PaletteAction(title: "切换编码为 GB18030 (GBK)", subtitle: "解决 Windows 导出文本乱码", shortcut: "", keywords: "gbk gb18030 encoding 编码 乱码", run: { store.setEncoding(TextEncodingKind.gbk.rawValue) }),
            PaletteAction(title: "切换编码为 UTF-8", subtitle: "标准跨平台无 BOM 编码", shortcut: "", keywords: "utf8 utf-8 encoding 编码", run: { store.setEncoding(TextEncodingKind.utf8.rawValue) }),
            PaletteAction(title: "安装访达右键「新建 TXT 文件」", subtitle: "在桌面/文件夹右键快速操作中一键新建 TXT 并用记事本打开", shortcut: "", keywords: "finder right click txt quick action 访达 右键 桌面 新建", run: { store.installFinderNewTxtQuickAction() }),
            PaletteAction(title: "卸载访达右键「新建 TXT 文件」", subtitle: "从 ~/Library/Services 移除访达新建 TXT 快速操作", shortcut: "", keywords: "uninstall finder txt 卸载 右键", run: { store.uninstallFinderNewTxtQuickAction() })
        ]
        // Dynamically append all discovered local script plugins (.sh / .py / .js)
        for plugin in store.plugins {
            list.append(
                PaletteAction(
                    title: "[插件] \(plugin.name)",
                    subtitle: "\(plugin.kind) 本地脚本 · 处理当前选区或全文（stdin → stdout）",
                    shortcut: plugin.kind,
                    keywords: "plugin script 插件 脚本 \(plugin.name) \(plugin.kind)",
                    run: { store.runScriptPlugin(plugin) }
                )
            )
        }
        return list
    }

    private var filteredActions: [PaletteAction] {
        let q = store.paletteQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return allActions }
        return allActions.filter {
            $0.title.lowercased().contains(q) ||
            $0.subtitle.lowercased().contains(q) ||
            $0.keywords.lowercased().contains(q)
        }
    }

    var body: some View {
        let p = MacPadPalette.resolved(for: colorScheme)
        ZStack(alignment: .top) {
            Color.black.opacity(0.24)
                .ignoresSafeArea()
                .onTapGesture { store.closeCommandPalette() }

            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(p.accent.color)
                    TextField("输入命令关键词（如：过滤、JSON、分屏、GBK、列编号…）", text: $store.paletteQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13.5))
                        .onSubmit {
                            if let first = filteredActions.first {
                                store.closeCommandPalette()
                                first.run()
                            }
                        }
                    Button("Esc") { store.closeCommandPalette() }
                        .font(.system(size: 10.5, design: .monospaced))
                        .buttonStyle(.plain)
                        .foregroundColor(p.textMuted.color)
                }
                .padding(.horizontal, 14)
                .frame(height: 44)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(p.hairline.color).frame(height: 0.5)
                }

                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(filteredActions) { act in
                            Button(action: {
                                store.closeCommandPalette()
                                act.run()
                            }) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(act.title)
                                            .font(.system(size: 12.5, weight: .medium))
                                            .foregroundColor(p.textPrimary.color)
                                        Text(act.subtitle)
                                            .font(.system(size: 11))
                                            .foregroundColor(p.textMuted.color)
                                    }
                                    Spacer()
                                    if !act.shortcut.isEmpty {
                                        Text(act.shortcut)
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundColor(p.textSecondary.color)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(p.chromeBg.color)
                                            .clipShape(RoundedRectangle(cornerRadius: 4))
                                    }
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(6)
                }
                .frame(maxHeight: 310)
            }
            .frame(width: 520)
            .background(p.overlayBg.color)
            .clipShape(RoundedRectangle(cornerRadius: MacPadMetrics.windowRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: MacPadMetrics.windowRadius, style: .continuous)
                    .stroke(p.hairline.color, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.26), radius: 28, y: 12)
            .padding(.top, 56)
        }
    }
}

/// v0.3.0: 实时日志过滤视图（Cmd+L）
struct LiveFilterView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var store: EditorStore

    var body: some View {
        let p = MacPadPalette.resolved(for: colorScheme)
        let doc = store.activeDocument
        let totalLines = doc.content.isEmpty ? 0 : doc.content.components(separatedBy: "\n").count

        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "line.3.horizontal.decrease.circle")
                    .foregroundColor(p.accent.color)

                TextField("实时过滤行（输入关键字或正则，瞬间仅看命中行）…", text: $store.filterQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, design: .monospaced))
                    .padding(.horizontal, 8)
                    .frame(height: 24)
                    .background(p.inputBg.color)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(store.filterError != nil ? p.danger.color : p.hairline.color, lineWidth: 1)
                    )

                filterToggle("Aa", isOn: $store.filterMatchCase, palette: p)
                filterToggle(".*", isOn: $store.filterUseRegex, palette: p)
                filterToggle("排除", isOn: $store.filterInvert, palette: p)

                Text("\(store.filteredLines.count) / \(totalLines) 行")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(p.textSecondary.color)

                Button("复制到剪贴板") {
                    let joined = store.filteredLines.map { $0.text }.joined(separator: "\n")
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(joined, forType: .string)
                }
                .font(.system(size: 11))
                .buttonStyle(.plain)
                .foregroundColor(p.textPrimary.color)

                Button("提取到新标签") {
                    store.extractFilteredToNewTab()
                }
                .font(.system(size: 11, weight: .medium))
                .buttonStyle(.plain)
                .foregroundColor(p.accent.color)

                Button(action: { store.filterMode = false }) {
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

            if let err = store.filterError {
                Text("过滤正则错误：\(err)")
                    .font(.system(size: 11.5))
                    .foregroundColor(p.danger.color)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(p.canvasBg.color)
            } else {
                ScrollView([.vertical, .horizontal]) {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(store.filteredLines) { item in
                            Button(action: {
                                store.filterMode = false
                                store.jumpToLine(item.lineNumber)
                            }) {
                                HStack(spacing: 0) {
                                    Text("\(item.lineNumber)")
                                        .font(.system(size: 11.5, design: .monospaced))
                                        .foregroundColor(p.accent.color)
                                        .frame(width: 48, alignment: .trailing)
                                        .padding(.trailing, 10)
                                        .frame(maxHeight: .infinity)
                                        .background(p.gutterBg.color)

                                    Text(item.text.isEmpty ? " " : item.text)
                                        .font(.system(size: MacPadMetrics.codeDefaultSize, design: .monospaced))
                                        .foregroundColor(p.textPrimary.color)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 2)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .frame(minHeight: MacPadMetrics.codeLineHeight)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .background(p.canvasBg.color)
            }
        }
    }

    private func filterToggle(_ label: String, isOn: Binding<Bool>, palette p: MacPadPalette) -> some View {
        Button(action: { isOn.wrappedValue.toggle() }) {
            Text(label)
                .font(.system(size: 11, weight: isOn.wrappedValue ? .semibold : .regular))
                .foregroundColor(isOn.wrappedValue ? p.accent.color : p.textSecondary.color)
                .padding(.horizontal, 6)
                .frame(height: 22)
                .background(isOn.wrappedValue ? p.accentSoft.color : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 5))
                .overlay(
                    RoundedRectangle(cornerRadius: 5)
                        .stroke(isOn.wrappedValue ? p.accent.color : p.hairline.color, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

/// v0.3.0: 列编辑器弹窗（Option+C：批量插前缀/后缀/列自增编号，配合原生 Option+拖选 矩形列选）
struct ColumnEditorSheet: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var store: EditorStore
    private var modeState = State(initialValue: 0) // 0=prefix, 1=suffix, 2=number
    private var textInputState = State(initialValue: "")
    private var startState = State(initialValue: "1")
    private var stepState = State(initialValue: "1")
    private var padState = State(initialValue: "0")
    private var sepState = State(initialValue: ". ")

    var body: some View {
        let p = MacPadPalette.resolved(for: colorScheme)
        VStack(alignment: .leading, spacing: 12) {
            Text("列编辑器（提示：编辑区按住 Option + 鼠标拖选可直接矩形列选）")
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundColor(p.textPrimary.color)

            Picker("操作类型", selection: modeState.projectedValue) {
                Text("每行插入前缀").tag(0)
                Text("每行插入后缀").tag(1)
                Text("行首自增编号").tag(2)
            }
            .pickerStyle(.segmented)

            if modeState.wrappedValue == 0 || modeState.wrappedValue == 1 {
                TextField(modeState.wrappedValue == 0 ? "输入要插入的前缀（如 - 或 '）" : "输入要插入的后缀（如 , 或 ;）", text: textInputState.projectedValue)
                    .textFieldStyle(.roundedBorder)
            } else {
                HStack(spacing: 10) {
                    VStack(alignment: .leading) {
                        Text("起始值").font(.caption)
                        TextField("1", text: startState.projectedValue).textFieldStyle(.roundedBorder)
                    }
                    VStack(alignment: .leading) {
                        Text("步长").font(.caption)
                        TextField("1", text: stepState.projectedValue).textFieldStyle(.roundedBorder)
                    }
                    VStack(alignment: .leading) {
                        Text("补零位数").font(.caption)
                        TextField("0", text: padState.projectedValue).textFieldStyle(.roundedBorder)
                    }
                    VStack(alignment: .leading) {
                        Text("分隔符").font(.caption)
                        TextField(". ", text: sepState.projectedValue).textFieldStyle(.roundedBorder)
                    }
                }
            }

            HStack {
                Spacer()
                Button("取消") { store.showColumnSheet = false }
                Button("应用（可撤销）") {
                    if modeState.wrappedValue == 0 {
                        let pre = textInputState.wrappedValue
                        store.applyLineOperation { ColumnOperations.insertPrefix($0, prefix: pre) }
                    } else if modeState.wrappedValue == 1 {
                        let suf = textInputState.wrappedValue
                        store.applyLineOperation { ColumnOperations.insertSuffix($0, suffix: suf) }
                    } else {
                        let st = Int(startState.wrappedValue) ?? 1
                        let sp = Int(stepState.wrappedValue) ?? 1
                        let pw = Int(padState.wrappedValue) ?? 0
                        let sep = sepState.wrappedValue
                        store.applyLineOperation {
                            ColumnOperations.insertSequentialNumbers($0, start: st, step: sp, separator: sep, padWidth: pw)
                        }
                    }
                    store.showColumnSheet = false
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding(.top, 6)
        }
        .padding(18)
        .frame(width: 440)
        .background(p.overlayBg.color)
    }
}
