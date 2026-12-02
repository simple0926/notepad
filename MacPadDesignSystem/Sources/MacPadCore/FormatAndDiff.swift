import Foundation

/// P1 (v0.2.0): JSON / XML 格式化与压缩引擎
public enum FormatError: LocalizedError, Equatable {
    case invalidJSON(String)
    case invalidXML(String)

    public var errorDescription: String? {
        switch self {
        case .invalidJSON(let msg): return "JSON 解析失败：\(msg)"
        case .invalidXML(let msg): return "XML 解析失败：\(msg)"
        }
    }
}

public enum TextFormatters {
    public static func prettyPrintJSON(_ text: String) throws -> String {
        guard let data = text.data(using: .utf8) else {
            throw FormatError.invalidJSON("无法读取 UTF-8 文本")
        }
        do {
            let obj = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
            let prettyData = try JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
            guard let result = String(data: prettyData, encoding: .utf8) else {
                throw FormatError.invalidJSON("输出编码失败")
            }
            return result
        } catch let err as FormatError {
            throw err
        } catch {
            throw FormatError.invalidJSON(error.localizedDescription)
        }
    }

    public static func minifyJSON(_ text: String) throws -> String {
        guard let data = text.data(using: .utf8) else {
            throw FormatError.invalidJSON("无法读取 UTF-8 文本")
        }
        do {
            let obj = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
            let compactData = try JSONSerialization.data(withJSONObject: obj, options: [.withoutEscapingSlashes])
            guard let result = String(data: compactData, encoding: .utf8) else {
                throw FormatError.invalidJSON("输出编码失败")
            }
            return result
        } catch let err as FormatError {
            throw err
        } catch {
            throw FormatError.invalidJSON(error.localizedDescription)
        }
    }

    public static func prettyPrintXML(_ text: String) throws -> String {
        do {
            let doc = try XMLDocument(xmlString: text, options: [.nodePreserveAll])
            let data = doc.xmlData(options: [.nodePrettyPrint])
            guard let result = String(data: data, encoding: .utf8) else {
                throw FormatError.invalidXML("输出编码失败")
            }
            return result.trimmingCharacters(in: .newlines)
        } catch {
            throw FormatError.invalidXML(error.localizedDescription)
        }
    }
}

/// P1 (v0.2.0): 双标签行级文本差异对比（Diff）引擎
public enum DiffLineKind: Equatable, Sendable {
    case unchanged
    case changed
    case added
    case removed
}

public struct DiffRow: Identifiable, Equatable, Sendable {
    public let id: Int
    public let leftLineNumber: Int?
    public let leftText: String
    public let rightLineNumber: Int?
    public let rightText: String
    public let kind: DiffLineKind
}

public enum LineDiffEngine {
    /// 基于 Swift 标准库 Collection.difference 的轻量行级 Diff（零第三方依赖）
    public static func diff(left: String, right: String) -> [DiffRow] {
        let leftLines = left.isEmpty ? [] : left.components(separatedBy: "\n")
        let rightLines = right.isEmpty ? [] : right.components(separatedBy: "\n")
        let changes = rightLines.difference(from: leftLines)

        var removedOffsets = Set<Int>()
        var insertedOffsets = Set<Int>()
        for change in changes {
            switch change {
            case .remove(let offset, _, _): removedOffsets.insert(offset)
            case .insert(let offset, _, _): insertedOffsets.insert(offset)
            }
        }

        var rows: [DiffRow] = []
        var i = 0
        var j = 0
        var rowId = 0

        while i < leftLines.count || j < rightLines.count {
            let lRemoved = i < leftLines.count && removedOffsets.contains(i)
            let rInserted = j < rightLines.count && insertedOffsets.contains(j)

            if lRemoved && rInserted {
                rows.append(DiffRow(id: rowId, leftLineNumber: i + 1, leftText: leftLines[i], rightLineNumber: j + 1, rightText: rightLines[j], kind: .changed))
                i += 1; j += 1; rowId += 1
            } else if lRemoved {
                rows.append(DiffRow(id: rowId, leftLineNumber: i + 1, leftText: leftLines[i], rightLineNumber: nil, rightText: "", kind: .removed))
                i += 1; rowId += 1
            } else if rInserted {
                rows.append(DiffRow(id: rowId, leftLineNumber: nil, leftText: "", rightLineNumber: j + 1, rightText: rightLines[j], kind: .added))
                j += 1; rowId += 1
            } else if i < leftLines.count && j < rightLines.count {
                rows.append(DiffRow(id: rowId, leftLineNumber: i + 1, leftText: leftLines[i], rightLineNumber: j + 1, rightText: rightLines[j], kind: .unchanged))
                i += 1; j += 1; rowId += 1
            } else if i < leftLines.count {
                rows.append(DiffRow(id: rowId, leftLineNumber: i + 1, leftText: leftLines[i], rightLineNumber: nil, rightText: "", kind: .removed))
                i += 1; rowId += 1
            } else {
                rows.append(DiffRow(id: rowId, leftLineNumber: nil, leftText: "", rightLineNumber: j + 1, rightText: rightLines[j], kind: .added))
                j += 1; rowId += 1
            }
        }
        return rows
    }
}
