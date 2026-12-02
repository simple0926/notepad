import SwiftUI
import Combine
import MacPadUI

@main
struct MacPadShowcaseApp: App {
    @ObservedObject private var store = ShowcaseStore()

    var body: some Scene {
        WindowGroup("MacPad++ UI Design System Showcase") {
            MacPadShowcaseView(store: store)
                .frame(minWidth: 640, minHeight: 480)
        }
        .defaultSize(width: 1100, height: 720)
    }
}

final class ShowcaseStore: ObservableObject {
    @Published var schemeOverride: ColorScheme? = nil
    @Published var tabs: [QuietTabItem] = [
        QuietTabItem(title: "new 1", state: .unsavedDraft, language: "Plain Text"),
        QuietTabItem(title: "gateway.log", filePath: "/Users/colleague/logs/gateway.log", state: .fileClean, language: "Log"),
        QuietTabItem(title: "config.json", filePath: "/Users/colleague/config.json", state: .fileDirty, language: "JSON"),
        QuietTabItem(title: "windows-export.txt", filePath: "/Users/colleague/export.txt", state: .fileClean, language: "Plain Text", encoding: "GB18030 (GBK)", eol: "CRLF")
    ]
    @Published var activeId: UUID?
    @Published var query = "ERROR|WARN"
    @Published var replacement = ""
    @Published var matchCase = false
    @Published var wholeWord = false
    @Published var useRegex = true
    @Published var showLargeFileBanner = false
    @Published var showCrossTab = true
    @Published var showCloseSheet = false
    @Published var showExternalSheet = false

    var activeTab: QuietTabItem {
        tabs.first(where: { $0.id == activeId }) ?? tabs[1]
    }

    var regexError: String? {
        guard useRegex, !query.isEmpty else { return nil }
        do {
            _ = try NSRegularExpression(pattern: query)
            return nil
        } catch {
            return error.localizedDescription
        }
    }
}

struct MacPadShowcaseView: View {
    @ObservedObject var store: ShowcaseStore

    var body: some View {
        let palette = MacPadPalette.resolved(for: store.schemeOverride ?? .light)
        VStack(spacing: 0) {
            QuietTabBar(
                tabs: store.tabs,
                activeTabId: store.activeId ?? store.tabs[1].id,
                onSelect: { store.activeId = $0 },
                onClose: { id in
                    if let t = store.tabs.first(where: { $0.id == id }), t.state.requiresCloseConfirmation {
                        store.showCloseSheet = true
                    }
                },
                onNewTab: {
                    let t = QuietTabItem(title: "new \(store.tabs.count + 1)", state: .unsavedEmpty)
                    store.tabs.append(t)
                    store.activeId = t.id
                }
            )

            if store.showLargeFileBanner {
                LargeFileNoticeBanner { store.showLargeFileBanner = false }
            }

            ZStack(alignment: .topTrailing) {
                HStack(spacing: 0) {
                    VStack(alignment: .trailing, spacing: 0) {
                        ForEach(1...8, id: \.self) { ln in
                            Text("\(ln)")
                                .font(.system(size: MacPadMetrics.codeDefaultSize, design: .monospaced))
                                .frame(height: MacPadMetrics.codeLineHeight)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 12)
                    .padding(.horizontal, 10)
                    .frame(minWidth: MacPadMetrics.gutterMinWidth)
                    .background(palette.gutterBg.color)
                    .foregroundColor(palette.gutterText.color)

                    VStack(alignment: .leading, spacing: 0) {
                        Text("10:12:01.124 INFO  [gateway] Server started on :8080")
                        Text("10:12:04.510 INFO  [auth] Token verified user_1001")
                        Text("10:12:08.902 WARN  [proxy] Upstream latency 842ms > 500ms")
                        Text("10:12:11.003 ERROR [db] Connection pool exhausted (active=50)")
                        Text("10:12:11.419 ERROR [gateway] 503 Service Unavailable /api/v1/orders")
                        Spacer()
                    }
                    .font(.system(size: MacPadMetrics.codeDefaultSize, design: .monospaced))
                    .lineSpacing(7)
                    .padding(12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(palette.canvasBg.color)
                }

                FindReplaceOverlay(
                    query: $store.query,
                    replacement: $store.replacement,
                    matchCase: $store.matchCase,
                    wholeWord: $store.wholeWord,
                    useRegex: $store.useRegex,
                    matchCountText: "2/3",
                    regexError: store.regexError,
                    onPrev: {},
                    onNext: {},
                    onReplace: {},
                    onReplaceAll: {},
                    onCrossTab: { store.showCrossTab.toggle() },
                    onClose: {}
                )
                .padding(12)
            }

            if store.showCrossTab {
                CrossTabResultsDrawer(
                    summary: "跨标签查找 “\(store.query)” · 1 个标签命中 3 行",
                    items: [
                        CrossTabHitItem(tabTitle: "gateway.log", lineNumber: 3, preview: "10:12:08.902 WARN  [proxy] Upstream latency 842ms"),
                        CrossTabHitItem(tabTitle: "gateway.log", lineNumber: 4, preview: "10:12:11.003 ERROR [db] Connection pool exhausted"),
                        CrossTabHitItem(tabTitle: "gateway.log", lineNumber: 5, preview: "10:12:11.419 ERROR [gateway] 503 Service Unavailable")
                    ],
                    onSelect: { _ in },
                    onClose: { store.showCrossTab = false }
                )
            }

            QuietStatusBar(
                cursorText: "Ln 4, Col 14",
                countText: "8 行 · 312 字符",
                snapshotText: "快照已本地保存",
                language: store.activeTab.language,
                eol: store.activeTab.eol,
                encoding: store.activeTab.encoding,
                onSelectLanguage: { _ in },
                onToggleEol: {},
                onSelectEncoding: { _ in }
            )
        }
        .preferredColorScheme(store.schemeOverride)
        .toolbar {
            ToolbarItemGroup {
                Button("切换深/浅色") {
                    store.schemeOverride = (store.schemeOverride == .dark) ? .light : .dark
                }
                Button("大文件降级条") { store.showLargeFileBanner.toggle() }
                Button("PAGE-003 关脏标签") { store.showCloseSheet = true }
                Button("PAGE-004 外部变更") { store.showExternalSheet = true }
            }
        }
        .sheet(isPresented: $store.showCloseSheet) {
            UnsavedCloseSheet(tabTitle: "new 1", onDiscard: { store.showCloseSheet = false }, onCancel: { store.showCloseSheet = false }, onSave: { store.showCloseSheet = false })
        }
        .sheet(isPresented: $store.showExternalSheet) {
            ExternalConflictSheet(fileName: "gateway.log", onPrimary: { store.showExternalSheet = false }, onSecondary: { store.showExternalSheet = false })
        }
    }
}
