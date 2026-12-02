import Foundation

/// v0.3.0: 实时日志过滤引擎（替代老式“打书签→反选→删未标记行”三步操作）
public struct FilteredLine: Identifiable, Equatable, Sendable {
    public let id: Int
    public let lineNumber: Int
    public let text: String
}

public enum FilterEngine {
    public static func filterLines(
        in text: String,
        query: String,
        matchCase: Bool = false,
        useRegex: Bool = false,
        invert: Bool = false
    ) throws -> [FilteredLine] {
        let lines = text.isEmpty ? [] : text.components(separatedBy: "\n")
        if query.isEmpty {
            return lines.enumerated().map { FilteredLine(id: $0.offset, lineNumber: $0.offset + 1, text: $0.element) }
        }
        let regex = try SearchEngine.buildRegex(query: query, matchCase: matchCase, wholeWord: false, useRegex: useRegex)
        var results: [FilteredLine] = []
        results.reserveCapacity(min(lines.count, 512))
        for (idx, line) in lines.enumerated() {
            let ns = line as NSString
            let matched = regex.firstMatch(in: line, options: [], range: NSRange(location: 0, length: ns.length)) != nil
            if matched != invert {
                results.append(FilteredLine(id: idx, lineNumber: idx + 1, text: line))
            }
        }
        return results
    }
}

/// v0.3.0: 列编辑辅助引擎（批量插入前缀/后缀、列自增编号）
public enum ColumnOperations {
    public static func insertPrefix(_ text: String, prefix: String, skipEmpty: Bool = false) -> String {
        text.components(separatedBy: "\n").map { line in
            if skipEmpty && line.trimmingCharacters(in: .whitespaces).isEmpty { return line }
            return prefix + line
        }.joined(separator: "\n")
    }

    public static func insertSuffix(_ text: String, suffix: String, skipEmpty: Bool = false) -> String {
        text.components(separatedBy: "\n").map { line in
            if skipEmpty && line.trimmingCharacters(in: .whitespaces).isEmpty { return line }
            return line + suffix
        }.joined(separator: "\n")
    }

    public static func insertSequentialNumbers(
        _ text: String,
        start: Int = 1,
        step: Int = 1,
        separator: String = ". ",
        padWidth: Int = 0
    ) -> String {
        let lines = text.components(separatedBy: "\n")
        var current = start
        return lines.map { line in
            let numStr: String
            if padWidth > 0 {
                numStr = String(format: "%0*d", padWidth, current)
            } else {
                numStr = "\(current)"
            }
            current += step
            return numStr + separator + line
        }.joined(separator: "\n")
    }
}

/// v0.6.2: 矩形列选择与多行同步编辑计算引擎（对应 Notepad++ Alt+鼠标拖动 / Alt+Shift+方向键）
public enum ColumnSelectionEngine {
    public struct LineSpan: Equatable, Sendable {
        public let location: Int
        public let length: Int // excludes trailing newline
    }

    public static func lineSpans(in ns: NSString) -> [LineSpan] {
        var spans: [LineSpan] = []
        let total = ns.length
        var start = 0
        while start <= total {
            let nl = ns.range(of: "\n", options: [], range: NSRange(location: start, length: total - start))
            if nl.location == NSNotFound {
                spans.append(LineSpan(location: start, length: total - start))
                break
            } else {
                spans.append(LineSpan(location: start, length: nl.location - start))
                start = nl.location + 1
            }
        }
        return spans
    }

    public static func lineAndColumn(in ns: NSString, at location: Int) -> (line: Int, col: Int) {
        let clamped = min(max(0, location), ns.length)
        let spans = lineSpans(in: ns)
        for (i, span) in spans.enumerated() {
            if clamped <= span.location + span.length || i == spans.count - 1 {
                return (i, max(0, clamped - span.location))
            }
        }
        return (0, 0)
    }

    /// 计算矩形区域的逐行 NSRange（按行升序返回）
    public static func rectangularRanges(
        in ns: NSString,
        anchorLine: Int,
        anchorCol: Int,
        activeLine: Int,
        activeCol: Int
    ) -> [NSRange] {
        let spans = lineSpans(in: ns)
        guard !spans.isEmpty else { return [NSRange(location: 0, length: 0)] }
        let startLine = max(0, min(anchorLine, activeLine))
        let endLine = min(spans.count - 1, max(anchorLine, activeLine))
        let minCol = max(0, min(anchorCol, activeCol))
        let maxCol = max(0, max(anchorCol, activeCol))

        var ranges: [NSRange] = []
        ranges.reserveCapacity(endLine - startLine + 1)
        for lineIdx in startLine...endLine {
            let span = spans[lineIdx]
            let c0 = min(minCol, span.length)
            let c1 = min(maxCol, span.length)
            ranges.append(NSRange(location: span.location + c0, length: max(0, c1 - c0)))
        }
        return ranges
    }

    /// 计算对多个按升序排列的选区依次替换为 replacements 后的新多行光标位置
    public static func caretsAfterReplacing(ranges: [NSRange], replacements: [String]) -> [NSRange] {
        var delta = 0
        var carets: [NSRange] = []
        carets.reserveCapacity(ranges.count)
        for (range, rep) in zip(ranges, replacements) {
            let repLen = (rep as NSString).length
            let newLoc = max(0, range.location + delta + repLen)
            carets.append(NSRange(location: newLoc, length: 0))
            delta += repLen - range.length
        }
        return carets
    }
}
