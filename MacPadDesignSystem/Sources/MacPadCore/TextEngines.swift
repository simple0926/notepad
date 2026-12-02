import Foundation

/// REQ-008: 文件编码支持（UTF-8 / GB18030(GBK) / UTF-16）
public enum TextEncodingKind: String, CaseIterable, Codable, Sendable {
    case utf8 = "UTF-8"
    case gbk = "GB18030 (GBK)"
    case utf16 = "UTF-16"

    public var nsEncoding: String.Encoding {
        switch self {
        case .utf8:
            return .utf8
        case .gbk:
            let cfEnc = CFStringEncodings.GB_18030_2000
            let nsEnc = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(cfEnc.rawValue))
            return String.Encoding(rawValue: nsEnc)
        case .utf16:
            return .utf16
        }
    }

    public static func decode(_ data: Data, preferred: TextEncodingKind? = nil) -> (text: String, encoding: TextEncodingKind)? {
        if let pref = preferred, let s = String(data: data, encoding: pref.nsEncoding) {
            return (s, pref)
        }
        // Auto-detect order: UTF-8 -> GB18030 -> UTF-16
        for candidate in [TextEncodingKind.utf8, .gbk, .utf16] {
            if let s = String(data: data, encoding: candidate.nsEncoding) {
                return (s, candidate)
            }
        }
        return nil
    }

    public func encode(_ text: String) -> Data? {
        text.data(using: nsEncoding, allowLossyConversion: false)
    }
}

/// REQ-005: 语言识别
public enum SyntaxLanguage: String, CaseIterable, Codable, Sendable {
    case plainText = "Plain Text"
    case json = "JSON"
    case sql = "SQL"
    case log = "Log"
    case markdown = "Markdown"
    case xml = "XML"
    case yaml = "YAML"
    case shell = "Shell"
    case swift = "Swift"
    case python = "Python"
    case javascript = "JavaScript"

    public static func detect(from filename: String) -> SyntaxLanguage {
        let ext = (filename as NSString).pathExtension.lowercased()
        switch ext {
        case "json": return .json
        case "sql": return .sql
        case "log": return .log
        case "md", "markdown": return .markdown
        case "xml", "html", "htm", "plist": return .xml
        case "yml", "yaml": return .yaml
        case "sh", "zsh", "bash": return .shell
        case "swift": return .swift
        case "py": return .python
        case "js", "ts", "jsx", "tsx": return .javascript
        default: return .plainText
        }
    }
}

/// REQ-009: 高频行处理算法（纯函数，便于单步 Undo 包装与单元测试）
public enum LineOperations {
    public static func deduplicate(_ text: String) -> String {
        var seen = Set<String>()
        var result: [String] = []
        for line in text.components(separatedBy: "\n") {
            if seen.insert(line).inserted {
                result.append(line)
            }
        }
        return result.joined(separator: "\n")
    }

    public static func removeEmptyLines(_ text: String) -> String {
        text.components(separatedBy: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .joined(separator: "\n")
    }

    public static func sortAscending(_ text: String) -> String {
        text.components(separatedBy: "\n")
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            .joined(separator: "\n")
    }

    public static func sortDescending(_ text: String) -> String {
        text.components(separatedBy: "\n")
            .sorted { $0.localizedStandardCompare($1) == .orderedDescending }
            .joined(separator: "\n")
    }
}

/// REQ-006 / REQ-007: 查找、正则与跨标签搜索核心引擎
public struct SearchMatch: Equatable, Sendable {
    public let range: NSRange
    public let lineNumber: Int
    public let linePreview: String
}

public enum SearchEngine {
    public static func buildRegex(
        query: String,
        matchCase: Bool,
        wholeWord: Bool,
        useRegex: Bool
    ) throws -> NSRegularExpression {
        var pattern = useRegex ? query : NSRegularExpression.escapedPattern(for: query)
        if wholeWord {
            pattern = "\\b(?:\(pattern))\\b"
        }
        var options: NSRegularExpression.Options = [.anchorsMatchLines]
        if !matchCase {
            options.insert(.caseInsensitive)
        }
        return try NSRegularExpression(pattern: pattern, options: options)
    }

    public static func findMatches(
        in text: String,
        query: String,
        matchCase: Bool,
        wholeWord: Bool,
        useRegex: Bool
    ) throws -> [SearchMatch] {
        guard !query.isEmpty else { return [] }
        let regex = try buildRegex(query: query, matchCase: matchCase, wholeWord: wholeWord, useRegex: useRegex)
        let nsText = text as NSString
        let fullRange = NSRange(location: 0, length: nsText.length)
        let rawMatches = regex.matches(in: text, options: [], range: fullRange)
        guard !rawMatches.isEmpty else { return [] }

        // Precompute line start offsets for O(log N) line lookup
        var lineStarts: [Int] = [0]
        var idx = 0
        while idx < nsText.length {
            let r = nsText.range(of: "\n", options: [], range: NSRange(location: idx, length: nsText.length - idx))
            if r.location == NSNotFound { break }
            lineStarts.append(r.location + 1)
            idx = r.location + 1
        }

        func lineInfo(for location: Int) -> (Int, String) {
            var lo = 0, hi = lineStarts.count - 1
            while lo < hi {
                let mid = (lo + hi + 1) / 2
                if lineStarts[mid] <= location { lo = mid } else { hi = mid - 1 }
            }
            let start = lineStarts[lo]
            let end = (lo + 1 < lineStarts.count) ? (lineStarts[lo + 1] - 1) : nsText.length
            let preview = nsText.substring(with: NSRange(location: start, length: max(0, end - start)))
            return (lo + 1, preview)
        }

        return rawMatches.compactMap { m in
            guard m.range.length > 0 else { return nil }
            let (ln, preview) = lineInfo(for: m.range.location)
            return SearchMatch(range: m.range, lineNumber: ln, linePreview: preview)
        }
    }

    public static func replaceAll(
        in text: String,
        query: String,
        replacement: String,
        matchCase: Bool,
        wholeWord: Bool,
        useRegex: Bool
    ) throws -> (result: String, count: Int) {
        guard !query.isEmpty else { return (text, 0) }
        let regex = try buildRegex(query: query, matchCase: matchCase, wholeWord: wholeWord, useRegex: useRegex)
        let nsText = text as NSString
        let fullRange = NSRange(location: 0, length: nsText.length)
        let count = regex.numberOfMatches(in: text, options: [], range: fullRange)
        guard count > 0 else { return (text, 0) }
        let template = useRegex ? replacement : NSRegularExpression.escapedTemplate(for: replacement)
        let replaced = regex.stringByReplacingMatches(in: text, options: [], range: fullRange, withTemplate: template)
        return (replaced, count)
    }
}
