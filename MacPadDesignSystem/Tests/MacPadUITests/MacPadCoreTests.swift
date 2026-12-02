import Foundation
import Testing
@testable import MacPadCore

@Test func gbkAndUtf8RoundTripDecoding() throws {
    let original = "2026Q4 财务报销明细 — 来自 Windows GBK 导出"
    let gbkData = try #require(TextEncodingKind.gbk.encode(original))
    // Decoding GBK bytes as strict UTF-8 must fail, while GB18030 succeeds
    #expect(String(data: gbkData, encoding: .utf8) == nil)
    let decoded = try #require(TextEncodingKind.decode(gbkData))
    #expect(decoded.encoding == .gbk)
    #expect(decoded.text == original)
}

@Test func lineOperationsWorkAccurately() {
    let input = "b\n\na\nb\n   \nc\na"
    #expect(LineOperations.deduplicate(input) == "b\n\na\n   \nc")
    #expect(LineOperations.removeEmptyLines(input) == "b\na\nb\nc\na")
    #expect(LineOperations.sortAscending("c\na\nb") == "a\nb\nc")
    #expect(LineOperations.sortDescending("c\na\nb") == "c\nb\na")
}

@Test func regexSearchAndInvalidPatternSafety() throws {
    let log = "10:01 INFO ok\n10:02 WARN slow\n10:03 ERROR failed"
    let hits = try SearchEngine.findMatches(in: log, query: "WARN|ERROR", matchCase: true, wholeWord: false, useRegex: true)
    #expect(hits.count == 2)
    #expect(hits[0].lineNumber == 2)
    #expect(hits[1].lineNumber == 3)

    // Invalid regex must throw cleanly instead of crashing
    #expect(throws: Error.self) {
        _ = try SearchEngine.findMatches(in: log, query: "[abc", matchCase: false, wholeWord: false, useRegex: true)
    }

    let replaced = try SearchEngine.replaceAll(in: log, query: "WARN|ERROR", replacement: "ALERT", matchCase: true, wholeWord: false, useRegex: true)
    #expect(replaced.count == 2)
    #expect(replaced.result.contains("10:02 ALERT slow"))
    #expect(replaced.result.contains("10:03 ALERT failed"))
}

@Test func sessionSnapshotPersistenceAndRestore() throws {
    let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("macpad-test-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let storage = SessionStorage(baseDirectory: tempDir)
    let tabId = UUID()
    let draft = "未保存的临时 SQL 草稿\nSELECT * FROM orders;"
    try storage.saveSnapshot(tabId: tabId, content: draft)
    let session = PersistedSession(
        activeTabId: tabId,
        nextNewCounter: 2,
        tabs: [
            PersistedTabMeta(
                id: tabId,
                title: "new 1",
                filePath: nil,
                stateRaw: "STATE-002",
                languageRaw: "SQL",
                encodingRaw: "UTF-8",
                eol: "LF",
                cursorLocation: 12,
                hasSnapshotFile: true
            )
        ]
    )
    try storage.saveSession(session)

    let loadedSession = try #require(storage.loadSession())
    #expect(loadedSession == session)
    #expect(storage.loadSnapshot(tabId: tabId) == draft)

    storage.removeSnapshot(tabId: tabId)
    #expect(storage.loadSnapshot(tabId: tabId) == nil)
}

@Test func jsonAndXmlFormattersWorkAndReportErrors() throws {
    let ugly = "{\"b\":1,\"a\":[2,3]}"
    let pretty = try TextFormatters.prettyPrintJSON(ugly)
    #expect(pretty.contains("\n"))
    #expect(pretty.contains("\"a\""))

    let compact = try TextFormatters.minifyJSON(pretty)
    #expect(!compact.contains("\n"))

    #expect(throws: FormatError.self) {
        _ = try TextFormatters.prettyPrintJSON("{broken json")
    }

    let xmlPretty = try TextFormatters.prettyPrintXML("<root><item id=\"1\">hi</item></root>")
    #expect(xmlPretty.contains("<root>"))
    #expect(xmlPretty.contains("<item id=\"1\">hi</item>"))
}

@Test func lineDiffEngineDetectsChangesAdditionsAndRemovals() {
    let left = "line1\nline2\nline3"
    let right = "line1\nline2_mod\nline3\nline4"
    let rows = LineDiffEngine.diff(left: left, right: right)

    #expect(rows.count == 4)
    #expect(rows[0].kind == .unchanged)
    #expect(rows[1].kind == .changed)
    #expect(rows[2].kind == .unchanged)
    #expect(rows[3].kind == .added)
    #expect(rows[3].rightText == "line4")
}

@Test func liveLogFilterSupportsNormalRegexAndInvert() throws {
    let log = "10:01 INFO boot\n10:02 WARN slow\n10:03 ERROR crash\n10:04 INFO ok"
    let errs = try FilterEngine.filterLines(in: log, query: "WARN|ERROR", useRegex: true)
    #expect(errs.count == 2)
    #expect(errs[0].lineNumber == 2)
    #expect(errs[1].lineNumber == 3)

    let inverted = try FilterEngine.filterLines(in: log, query: "INFO", invert: true)
    #expect(inverted.count == 2)
    #expect(inverted[0].text.contains("WARN"))
}

@Test func columnOperationsPrefixSuffixAndSequentialNumbering() {
    let src = "apple\nbanana\ncherry"
    #expect(ColumnOperations.insertPrefix(src, prefix: "- ") == "- apple\n- banana\n- cherry")
    #expect(ColumnOperations.insertSuffix(src, suffix: ",") == "apple,\nbanana,\ncherry,")
    #expect(ColumnOperations.insertSequentialNumbers(src, start: 1, step: 1, separator: ". ", padWidth: 2) == "01. apple\n02. banana\n03. cherry")
}

@Test func large20MBFileFilterAndSearchPerformanceBenchmark() throws {
    // Generate ~20MB realistic log (~250,000 lines)
    let sampleLine = "2026-12-02 15:00:00.123 INFO  [gateway] request_id=abc12345 latency=12ms status=200\n"
    let errorLine  = "2026-12-02 15:00:01.999 ERROR [db] connection pool exhausted timeout=5000ms\n"
    var chunk = String(repeating: sampleLine, count: 999) + errorLine
    let largeText = String(repeating: chunk, count: 250) // ~21 MB, 250,000 lines
    chunk = ""
    let byteCount = largeText.utf8.count
    #expect(byteCount > 20 * 1024 * 1024)

    let t0 = CFAbsoluteTimeGetCurrent()
    let filtered = try FilterEngine.filterLines(in: largeText, query: "ERROR", matchCase: true, useRegex: false)
    let elapsed = CFAbsoluteTimeGetCurrent() - t0

    #expect(filtered.count == 250)
    // Must filter 20MB (250k lines) in under 2.5 seconds on Apple Silicon
    #expect(elapsed < 2.5, "20MB filter took \(elapsed)s")
}

@Test func devTransformationsWorkForBase64UrlJsonAndTimestamps() throws {
    let encoded = DevTransformations.base64Encode("你好 MacPad")
    #expect(try DevTransformations.base64Decode(encoded) == "你好 MacPad")
    #expect(throws: TransformError.self) {
        _ = try DevTransformations.base64Decode("!!!not_base64!!!")
    }

    let urlEnc = DevTransformations.urlEncode("key=中文 测试")
    #expect(try DevTransformations.urlDecode(urlEnc) == "key=中文 测试")

    let esc = DevTransformations.escapeJSONString("line1\n\"quoted\"")
    #expect(esc == "line1\\n\\\"quoted\\\"")
    #expect(try DevTransformations.unescapeJSONString(esc) == "line1\n\"quoted\"")

    let utc = TimeZone(secondsFromGMT: 0)!
    #expect(try DevTransformations.convertUnixTimestamps("1700000000", timeZone: utc) == "2023-11-14 22:13:20")
    let inline = try DevTransformations.convertUnixTimestamps("ts=1700000000000 ok", timeZone: utc)
    #expect(inline.contains("2023-11-14 22:13:20"))
}

@Test func folderSearchFindsMatchesAndSkipsGitAndBinaries() throws {
    let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("macpad-dir-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: tempDir) }
    try FileManager.default.createDirectory(at: tempDir.appendingPathComponent(".git"), withIntermediateDirectories: true)

    try "hello world\nERROR timeout".write(to: tempDir.appendingPathComponent("app.log"), atomically: true, encoding: .utf8)
    try "ERROR inside git".write(to: tempDir.appendingPathComponent(".git/ignored.log"), atomically: true, encoding: .utf8)
    try Data([0x00, 0x01, 0x45, 0x52, 0x52, 0x4F, 0x52]).write(to: tempDir.appendingPathComponent("bin.dat"))

    let res = try FolderSearchEngine.search(directory: tempDir, query: "ERROR", extensionsFilter: "log,txt")
    #expect(res.scannedFiles == 1)
    #expect(res.hits.count == 1)
    #expect(res.hits[0].fileName == "app.log")
    #expect(res.hits[0].lineNumber == 2)
}

@Test func scriptPluginDiscoveryAndStdinStdoutExecution() throws {
    let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("macpad-plugins-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let mgr = ScriptPluginManager(pluginsDirectory: tempDir, seedExamples: false)
    let pyScript = tempDir.appendingPathComponent("upper.py")
    try "import sys\nsys.stdout.write(sys.stdin.read().upper())\n".write(to: pyScript, atomically: true, encoding: .utf8)

    let found = mgr.discoverPlugins()
    #expect(found.count == 1)
    #expect(found[0].name == "upper")
    #expect(found[0].kind == "Python")

    let out = try mgr.run(found[0], input: "hello macpad")
    #expect(out == "HELLO MACPAD")
}

@Test func markdownRendererConvertsHeadingsCodeListsAndTables() {
    let md = """
    # 标题一
    普通 **加粗** 与 `code`
    - 列表项 A
    - 列表项 B

    | 列1 | 列2 |
    | --- | --- |
    | A | B |
    """
    let html = MarkdownHTMLRenderer.renderDocument(markdown: md, isDark: false)
    #expect(html.contains("<h1>标题一</h1>"))
    #expect(html.contains("<strong>加粗</strong>"))
    #expect(html.contains("<code>code</code>"))
    #expect(html.contains("<li>列表项 A</li>"))
    #expect(html.contains("<table>"))
}

@Test func columnSelectionEngineComputesRectangularRangesAndCarets() {
    let text = "\"taskOrder\": 1\n\"taskSerial\": 2\n\"isSampling\": 3" as NSString
    let ranges = ColumnSelectionEngine.rectangularRanges(in: text, anchorLine: 0, anchorCol: 1, activeLine: 2, activeCol: 5)
    #expect(ranges.count == 3)
    #expect(text.substring(with: ranges[0]) == "task")
    #expect(text.substring(with: ranges[1]) == "task")
    #expect(text.substring(with: ranges[2]) == "isSa")

    let carets = ColumnSelectionEngine.caretsAfterReplacing(ranges: ranges, replacements: ["id", "id", "id"])
    #expect(carets.count == 3)
    #expect(carets[0] == NSRange(location: 3, length: 0))
    #expect(carets[1].location == ranges[1].location - 2 + 2)
    #expect(carets[2].location == ranges[2].location - 4 + 2)
}

@Test func finderQuickActionInstallerGeneratesValidWorkflowsAndCreatesDeduplicatedTxtFiles() throws {
    let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("notepad-qa-test-\(UUID().uuidString)", isDirectory: true)
    let servicesDir = tmp.appendingPathComponent("Services", isDirectory: true)
    let targetDir = tmp.appendingPathComponent("WorkDir", isDirectory: true)
    try FileManager.default.createDirectory(at: targetDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tmp) }

    let bundles = try FinderQuickActionInstaller.install(into: servicesDir, refreshPBS: false)
    #expect(bundles.count == 2)
    #expect(FinderQuickActionInstaller.isInstalled(in: servicesDir))

    for bundle in bundles {
        let infoData = try Data(contentsOf: bundle.appendingPathComponent("Contents/Info.plist"))
        let infoObj = try PropertyListSerialization.propertyList(from: infoData, format: nil) as? [String: Any]
        #expect(infoObj?["NSServices"] != nil)

        let wflowData = try Data(contentsOf: bundle.appendingPathComponent("Contents/document.wflow"))
        let wflowObj = try PropertyListSerialization.propertyList(from: wflowData, format: nil) as? [String: Any]
        #expect(wflowObj?["actions"] != nil)
    }

    // Run shell script twice in targetDir to verify creation & deduplication
    let script = FinderQuickActionInstaller.shellScript(openApp: false)
    for _ in 0..<2 {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/zsh")
        proc.arguments = ["-c", script, "zsh", targetDir.path]
        try proc.run()
        proc.waitUntilExit()
        #expect(proc.terminationStatus == 0)
    }

    #expect(FileManager.default.fileExists(atPath: targetDir.appendingPathComponent("新建文本文档.txt").path))
    #expect(FileManager.default.fileExists(atPath: targetDir.appendingPathComponent("新建文本文档 2.txt").path))

    try FinderQuickActionInstaller.uninstall(from: servicesDir, refreshPBS: false)
    #expect(!FinderQuickActionInstaller.isInstalled(in: servicesDir))
}
