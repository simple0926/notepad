import Foundation

/// v0.4.0: 文件夹全局搜索（Find in Files）核心引擎
public struct FolderSearchHit: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let filePath: String
    public let fileName: String
    public let lineNumber: Int
    public let linePreview: String

    public init(id: UUID = UUID(), filePath: String, fileName: String, lineNumber: Int, linePreview: String) {
        self.id = id
        self.filePath = filePath
        self.fileName = fileName
        self.lineNumber = lineNumber
        self.linePreview = linePreview
    }
}

public enum FolderSearchEngine {
    private static let ignoredDirs: Set<String> = [
        ".git", ".svn", ".hg", "node_modules", ".build", "DerivedData", "Pods", ".venv", "__pycache__", "dist", "build"
    ]

    public static func search(
        directory: URL,
        query: String,
        extensionsFilter: String = "",
        matchCase: Bool = false,
        useRegex: Bool = false,
        maxHits: Int = 500
    ) throws -> (hits: [FolderSearchHit], scannedFiles: Int) {
        guard !query.isEmpty else { return ([], 0) }
        let regex = try SearchEngine.buildRegex(query: query, matchCase: matchCase, wholeWord: false, useRegex: useRegex)
        let allowedExts: Set<String> = Set(
            extensionsFilter
                .components(separatedBy: CharacterSet(charactersIn: ",; "))
                .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ".* ")).lowercased() }
                .filter { !$0.isEmpty }
        )

        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: directory,
            includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey],
            options: [.skipsPackageDescendants]
        ) else {
            return ([], 0)
        }

        var hits: [FolderSearchHit] = []
        var scannedFiles = 0

        for case let fileURL as URL in enumerator {
            let name = fileURL.lastPathComponent
            let values = try? fileURL.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey])
            if values?.isDirectory == true {
                if ignoredDirs.contains(name) {
                    enumerator.skipDescendants()
                }
                continue
            }

            if !allowedExts.isEmpty {
                let ext = fileURL.pathExtension.lowercased()
                if !allowedExts.contains(ext) { continue }
            }

            // Skip files > 10MB to keep directory scans instantaneous
            if let size = values?.fileSize, size > 10 * 1024 * 1024 { continue }

            guard let data = try? Data(contentsOf: fileURL) else { continue }
            // Quick binary check: skip files containing NUL bytes in first 2KB
            if data.prefix(2048).contains(0) { continue }
            guard let decoded = TextEncodingKind.decode(data) else { continue }

            scannedFiles += 1
            let lines = decoded.text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
            for (idx, line) in lines.enumerated() {
                let ns = line as NSString
                if regex.firstMatch(in: line, options: [], range: NSRange(location: 0, length: ns.length)) != nil {
                    hits.append(FolderSearchHit(
                        filePath: fileURL.path,
                        fileName: name,
                        lineNumber: idx + 1,
                        linePreview: line.trimmingCharacters(in: .whitespaces)
                    ))
                    if hits.count >= maxHits {
                        return (hits, scannedFiles)
                    }
                }
            }
        }
        return (hits, scannedFiles)
    }
}

/// v0.4.0: 开发/运维常用编解码瑞士军刀（Base64 / URL / Unix 时间戳 / JSON 转义）
public enum TransformError: LocalizedError, Equatable {
    case invalidBase64
    case invalidURLEncoding
    case invalidTimestamp
    case invalidJSONString

    public var errorDescription: String? {
        switch self {
        case .invalidBase64: return "输入不是有效的 Base64 字符串"
        case .invalidURLEncoding: return "URL 解码失败"
        case .invalidTimestamp: return "未找到合法的 10 位(秒)或 13 位(毫秒) Unix 时间戳"
        case .invalidJSONString: return "JSON 字符串反转义失败"
        }
    }
}

public enum DevTransformations {
    public static func base64Encode(_ text: String) -> String {
        Data(text.utf8).base64EncodedString()
    }

    public static func base64Decode(_ text: String) throws -> String {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let data = Data(base64Encoded: cleaned, options: [.ignoreUnknownCharacters]),
              let decoded = String(data: data, encoding: .utf8) else {
            throw TransformError.invalidBase64
        }
        return decoded
    }

    public static func urlEncode(_ text: String) -> String {
        text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? text
    }

    public static func urlDecode(_ text: String) throws -> String {
        let plusFixed = text.replacingOccurrences(of: "+", with: " ")
        guard let decoded = plusFixed.removingPercentEncoding else {
            throw TransformError.invalidURLEncoding
        }
        return decoded
    }

    public static func escapeJSONString(_ text: String) -> String {
        if let data = try? JSONSerialization.data(withJSONObject: [text], options: [.withoutEscapingSlashes]),
           let arr = String(data: data, encoding: .utf8),
           arr.count >= 4 {
            // Strip outer [" and "]
            let start = arr.index(arr.startIndex, offsetBy: 2)
            let end = arr.index(arr.endIndex, offsetBy: -2)
            return String(arr[start..<end])
        }
        return text
    }

    public static func unescapeJSONString(_ text: String) throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let wrapped = (trimmed.hasPrefix("\"") && trimmed.hasSuffix("\"")) ? trimmed : "\"\(trimmed)\""
        guard let data = wrapped.data(using: .utf8),
              let result = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) as? String else {
            throw TransformError.invalidJSONString
        }
        return result
    }

    /// 将单条或文中的 10 位(秒)/13 位(毫秒) Unix 时间戳转换为本地可读时间
    public static func convertUnixTimestamps(_ text: String, timeZone: TimeZone = .current) throws -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        formatter.timeZone = timeZone

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Case 1: entire text is a single 10-digit or 13-digit timestamp
        if trimmed.range(of: "^\\d{10}(\\d{3})?$", options: .regularExpression) != nil,
           let raw = Double(trimmed) {
            let seconds = trimmed.count == 13 ? raw / 1000.0 : raw
            return formatter.string(from: Date(timeIntervalSince1970: seconds))
        }

        // Case 2: annotate embedded timestamps inline
        let regex = try NSRegularExpression(pattern: "\\b(1[0-9]{9}(?:[0-9]{3})?)\\b")
        let ns = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { throw TransformError.invalidTimestamp }

        let mutable = NSMutableString(string: text)
        for m in matches.reversed() {
            let token = ns.substring(with: m.range)
            if let raw = Double(token) {
                let seconds = token.count == 13 ? raw / 1000.0 : raw
                let formatted = formatter.string(from: Date(timeIntervalSince1970: seconds))
                mutable.replaceCharacters(in: m.range, with: "\(token) (\(formatted))")
            }
        }
        return mutable as String
    }
}
