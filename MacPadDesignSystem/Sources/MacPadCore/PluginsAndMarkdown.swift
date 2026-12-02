import Foundation

/// v0.6.0: 轻量本地脚本插件引擎（放一个 .sh / .py / .js 进 plugins/ 即可在 ⌘K 一键处理文本）
public struct ScriptPlugin: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let fileURL: URL
    public let kind: String // "Shell" / "Python" / "JavaScript" / "Script"

    public init(fileURL: URL) {
        self.id = fileURL.path
        self.fileURL = fileURL
        self.name = fileURL.deletingPathExtension().lastPathComponent
        switch fileURL.pathExtension.lowercased() {
        case "sh", "zsh", "bash": self.kind = "Shell"
        case "py": self.kind = "Python"
        case "js", "mjs": self.kind = "JavaScript"
        default: self.kind = "Script"
        }
    }
}

public enum ScriptPluginError: LocalizedError, Equatable {
    case executionFailed(Int32, String)
    case timeout
    case launchError(String)

    public var errorDescription: String? {
        switch self {
        case .executionFailed(let code, let err):
            let detail = err.trimmingCharacters(in: .whitespacesAndNewlines)
            return detail.isEmpty ? "脚本退出码 \(code)" : "脚本执行失败（退出码 \(code)）：\(detail)"
        case .timeout:
            return "脚本执行超过 5 秒已自动终止（请检查是否存在死循环）"
        case .launchError(let msg):
            return "无法启动脚本解释器：\(msg)"
        }
    }
}

public final class ScriptPluginManager {
    public let pluginsDirectory: URL
    private let fm = FileManager.default
    private static let supportedExts: Set<String> = ["sh", "zsh", "bash", "py", "js", "mjs"]

    public init(pluginsDirectory: URL? = nil, seedExamples: Bool = true) {
        if let dir = pluginsDirectory {
            self.pluginsDirectory = dir
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            self.pluginsDirectory = appSupport.appendingPathComponent("Spry/plugins", isDirectory: true)
        }
        try? fm.createDirectory(at: self.pluginsDirectory, withIntermediateDirectories: true)
        if seedExamples {
            seedDefaultExamplesIfEmpty()
        }
    }

    private func seedDefaultExamplesIfEmpty() {
        let existing = (try? fm.contentsOfDirectory(at: pluginsDirectory, includingPropertiesForKeys: nil)) ?? []
        guard existing.isEmpty else { return }

        let pySample = """
        #!/usr/bin/env python3
        # 示例插件：从选中文本/全文中提取所有邮箱地址并去重
        import re, sys
        text = sys.stdin.read()
        emails = sorted(set(re.findall(r'[\\w.+-]+@[\\w-]+\\.[\\w.-]+', text)))
        sys.stdout.write('\\n'.join(emails))
        """
        let shSample = """
        #!/bin/zsh
        # 示例插件：按行倒序排列（适合倒看日志）
        tail -r
        """
        try? pySample.write(to: pluginsDirectory.appendingPathComponent("提取邮箱并去重.py"), atomically: true, encoding: .utf8)
        try? shSample.write(to: pluginsDirectory.appendingPathComponent("按行倒序排列.sh"), atomically: true, encoding: .utf8)
    }

    public func discoverPlugins() -> [ScriptPlugin] {
        guard let urls = try? fm.contentsOfDirectory(at: pluginsDirectory, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles]) else {
            return []
        }
        return urls
            .filter { url in
                let ext = url.pathExtension.lowercased()
                return Self.supportedExts.contains(ext) || fm.isExecutableFile(atPath: url.path)
            }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            .map { ScriptPlugin(fileURL: $0) }
    }

    /// 将输入文本通过 stdin 传给本地脚本，返回 stdout 结果（5 秒超时保护）
    public func run(_ plugin: ScriptPlugin, input: String, timeoutSeconds: TimeInterval = 5.0) throws -> String {
        let proc = Process()
        let ext = plugin.fileURL.pathExtension.lowercased()
        switch ext {
        case "sh", "zsh", "bash":
            proc.executableURL = URL(fileURLWithPath: "/bin/zsh")
            proc.arguments = [plugin.fileURL.path]
        case "py":
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            proc.arguments = ["python3", plugin.fileURL.path]
        case "js", "mjs":
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            proc.arguments = ["node", plugin.fileURL.path]
        default:
            proc.executableURL = plugin.fileURL
            proc.arguments = []
        }

        let stdinPipe = Pipe()
        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        proc.standardInput = stdinPipe
        proc.standardOutput = stdoutPipe
        proc.standardError = stderrPipe

        do {
            try proc.run()
        } catch {
            throw ScriptPluginError.launchError(error.localizedDescription)
        }

        if let data = input.data(using: .utf8) {
            stdinPipe.fileHandleForWriting.write(data)
        }
        try? stdinPipe.fileHandleForWriting.close()

        let deadline = Date().addingTimeInterval(timeoutSeconds)
        while proc.isRunning && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.01)
        }
        if proc.isRunning {
            proc.terminate()
            throw ScriptPluginError.timeout
        }

        let outData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
        let errData = stderrPipe.fileHandleForReading.readDataToEndOfFile()

        if proc.terminationStatus != 0 {
            let errStr = String(data: errData, encoding: .utf8) ?? ""
            throw ScriptPluginError.executionFailed(proc.terminationStatus, errStr)
        }
        return String(data: outData, encoding: .utf8) ?? ""
    }
}

/// v0.6.0: 零外部依赖的轻量 Markdown → HTML 渲染器（配合分屏「MD 预览」开关，平时默认关闭）
public enum MarkdownHTMLRenderer {
    public static func renderDocument(markdown: String, isDark: Bool) -> String {
        let bodyHTML = renderBody(markdown)
        let bg = isDark ? "#1E1F22" : "#FFFFFF"
        let fg = isDark ? "#E6E6EA" : "#1D1D1F"
        let muted = isDark ? "#8E8E93" : "#6E6E73"
        let codeBg = isDark ? "#26282E" : "#F4F5F7"
        let border = isDark ? "rgba(255,255,255,0.12)" : "rgba(0,0,0,0.10)"
        let accent = isDark ? "#0A84FF" : "#007AFF"

        return """
        <!DOCTYPE html>
        <html lang="zh-CN">
        <head>
        <meta charset="UTF-8">
        <style>
          body {
            margin: 0; padding: 20px 26px;
            background: \(bg); color: \(fg);
            font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", "PingFang SC", sans-serif;
            font-size: 14px; line-height: 1.72;
            -webkit-font-smoothing: antialiased;
          }
          h1, h2, h3, h4 { margin: 1.2em 0 0.5em; font-weight: 600; line-height: 1.3; }
          h1 { font-size: 1.65em; border-bottom: 1px solid \(border); padding-bottom: 0.3em; }
          h2 { font-size: 1.35em; border-bottom: 1px solid \(border); padding-bottom: 0.25em; }
          h3 { font-size: 1.15em; }
          p { margin: 0.6em 0; }
          a { color: \(accent); text-decoration: none; }
          code {
            font-family: "SF Mono", ui-monospace, Menlo, monospace;
            font-size: 0.9em; background: \(codeBg);
            padding: 2px 5px; border-radius: 4px;
          }
          pre {
            background: \(codeBg); padding: 12px 14px; border-radius: 8px;
            overflow-x: auto; border: 1px solid \(border);
          }
          pre code { background: none; padding: 0; }
          blockquote {
            margin: 0.8em 0; padding: 4px 14px;
            border-left: 3px solid \(accent); color: \(muted);
          }
          ul, ol { padding-left: 22px; margin: 0.5em 0; }
          hr { border: none; border-top: 1px solid \(border); margin: 1.2em 0; }
          table { border-collapse: collapse; width: 100%; margin: 0.8em 0; font-size: 13px; }
          th, td { border: 1px solid \(border); padding: 6px 10px; text-align: left; }
          th { background: \(codeBg); font-weight: 600; }
        </style>
        </head>
        <body>\(bodyHTML)</body>
        </html>
        """
    }

    public static func renderBody(_ markdown: String) -> String {
        let lines = markdown.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var out: [String] = []
        var inCode = false
        var codeLines: [String] = []
        var inList = false
        var listTag = "ul"

        func closeListIfNeeded() {
            if inList {
                out.append("</\(listTag)>")
                inList = false
            }
        }

        var i = 0
        while i < lines.count {
            let line = lines[i]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.hasPrefix("```") {
                closeListIfNeeded()
                if inCode {
                    out.append("<pre><code>\(escape(codeLines.joined(separator: "\n")))</code></pre>")
                    codeLines.removeAll()
                    inCode = false
                } else {
                    inCode = true
                }
                i += 1
                continue
            }
            if inCode {
                codeLines.append(line)
                i += 1
                continue
            }

            if trimmed.isEmpty {
                closeListIfNeeded()
                i += 1
                continue
            }

            // Horizontal rule
            if trimmed == "---" || trimmed == "***" || trimmed == "___" {
                closeListIfNeeded()
                out.append("<hr/>")
                i += 1
                continue
            }

            // Headings H1-H6
            if let hMatch = line.range(of: "^(#{1,6})\\s+(.+)$", options: .regularExpression) {
                closeListIfNeeded()
                let sub = String(line[hMatch])
                let hashes = sub.prefix(while: { $0 == "#" }).count
                let title = String(sub.dropFirst(hashes)).trimmingCharacters(in: .whitespaces)
                out.append("<h\(hashes)>\(formatInline(title))</h\(hashes)>")
                i += 1
                continue
            }

            // Blockquote
            if trimmed.hasPrefix(">") {
                closeListIfNeeded()
                let content = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces)
                out.append("<blockquote><p>\(formatInline(content))</p></blockquote>")
                i += 1
                continue
            }

            // Simple Pipe Table
            if trimmed.hasPrefix("|") && i + 1 < lines.count && lines[i + 1].trimmingCharacters(in: .whitespaces).hasPrefix("|") && lines[i + 1].contains("---") {
                closeListIfNeeded()
                let headers = parseTableRow(trimmed)
                var tableHTML = "<table><thead><tr>" + headers.map { "<th>\(formatInline($0))</th>" }.joined() + "</tr></thead><tbody>"
                i += 2
                while i < lines.count {
                    let rowLine = lines[i].trimmingCharacters(in: .whitespaces)
                    if !rowLine.hasPrefix("|") { break }
                    let cols = parseTableRow(rowLine)
                    tableHTML += "<tr>" + cols.map { "<td>\(formatInline($0))</td>" }.joined() + "</tr>"
                    i += 1
                }
                tableHTML += "</tbody></table>"
                out.append(tableHTML)
                continue
            }

            // Unordered list
            if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
                if !inList || listTag != "ul" {
                    closeListIfNeeded()
                    listTag = "ul"
                    out.append("<ul>")
                    inList = true
                }
                out.append("<li>\(formatInline(String(trimmed.dropFirst(2))))</li>")
                i += 1
                continue
            }

            // Ordered list
            if let dotRange = trimmed.range(of: "^\\d+\\.\\s+", options: .regularExpression) {
                if !inList || listTag != "ol" {
                    closeListIfNeeded()
                    listTag = "ol"
                    out.append("<ol>")
                    inList = true
                }
                let itemText = String(trimmed[dotRange.upperBound...])
                out.append("<li>\(formatInline(itemText))</li>")
                i += 1
                continue
            }

            closeListIfNeeded()
            out.append("<p>\(formatInline(line))</p>")
            i += 1
        }

        closeListIfNeeded()
        if inCode {
            out.append("<pre><code>\(escape(codeLines.joined(separator: "\n")))</code></pre>")
        }
        return out.joined(separator: "\n")
    }

    private static func parseTableRow(_ line: String) -> [String] {
        var s = line.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("|") { s.removeFirst() }
        if s.hasSuffix("|") { s.removeLast() }
        return s.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    private static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
         .replacingOccurrences(of: "<", with: "&lt;")
         .replacingOccurrences(of: ">", with: "&gt;")
    }

    private static func formatInline(_ s: String) -> String {
        var html = escape(s)
        // Inline code
        html = replaceRegex(html, pattern: "`([^`]+)`", template: "<code>$1</code>")
        // Bold
        html = replaceRegex(html, pattern: "\\*\\*([^*]+)\\*\\*", template: "<strong>$1</strong>")
        // Italic
        html = replaceRegex(html, pattern: "\\*([^*]+)\\*", template: "<em>$1</em>")
        // Strikethrough
        html = replaceRegex(html, pattern: "~~([^~]+)~~", template: "<del>$1</del>")
        // Links [label](url)
        html = replaceRegex(html, pattern: "\\[([^\\]]+)\\]\\(([^)]+)\\)", template: "<a href=\"$2\">$1</a>")
        return html
    }

    private static func replaceRegex(_ text: String, pattern: String, template: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        let ns = text as NSString
        return regex.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: ns.length), withTemplate: template)
    }
}
