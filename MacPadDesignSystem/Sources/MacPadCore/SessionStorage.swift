import Foundation

/// REQ-001 / REQ-002: 会话与未保存草稿快照持久化（500ms 防抖 + Cmd+Q 立即落盘）
public struct PersistedTabMeta: Codable, Equatable, Sendable {
    public let id: UUID
    public var title: String
    public var filePath: String?
    public var stateRaw: String
    public var languageRaw: String
    public var encodingRaw: String
    public var eol: String
    public var cursorLocation: Int
    public var hasSnapshotFile: Bool

    public init(
        id: UUID,
        title: String,
        filePath: String?,
        stateRaw: String,
        languageRaw: String,
        encodingRaw: String,
        eol: String,
        cursorLocation: Int,
        hasSnapshotFile: Bool
    ) {
        self.id = id
        self.title = title
        self.filePath = filePath
        self.stateRaw = stateRaw
        self.languageRaw = languageRaw
        self.encodingRaw = encodingRaw
        self.eol = eol
        self.cursorLocation = cursorLocation
        self.hasSnapshotFile = hasSnapshotFile
    }
}

public struct PersistedSession: Codable, Equatable, Sendable {
    public var activeTabId: UUID?
    public var nextNewCounter: Int
    public var tabs: [PersistedTabMeta]

    public init(activeTabId: UUID?, nextNewCounter: Int, tabs: [PersistedTabMeta]) {
        self.activeTabId = activeTabId
        self.nextNewCounter = nextNewCounter
        self.tabs = tabs
    }
}

public final class SessionStorage {
    public let baseDirectory: URL
    private let fm = FileManager.default

    public init(baseDirectory: URL? = nil) {
        if let dir = baseDirectory {
            self.baseDirectory = dir
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            self.baseDirectory = appSupport.appendingPathComponent("Spry/sessions", isDirectory: true)
        }
        try? fm.createDirectory(at: self.baseDirectory, withIntermediateDirectories: true)
    }

    private var sessionFileURL: URL {
        baseDirectory.appendingPathComponent("session.json")
    }

    public func snapshotURL(for id: UUID) -> URL {
        baseDirectory.appendingPathComponent("\(id.uuidString).txt")
    }

    public func saveSnapshot(tabId: UUID, content: String) throws {
        try fm.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
        try content.write(to: snapshotURL(for: tabId), atomically: true, encoding: .utf8)
    }

    public func loadSnapshot(tabId: UUID) -> String? {
        try? String(contentsOf: snapshotURL(for: tabId), encoding: .utf8)
    }

    public func removeSnapshot(tabId: UUID) {
        try? fm.removeItem(at: snapshotURL(for: tabId))
    }

    public func saveSession(_ session: PersistedSession) throws {
        try fm.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(session)
        try data.write(to: sessionFileURL, options: .atomic)
    }

    public func loadSession() -> PersistedSession? {
        guard let data = try? Data(contentsOf: sessionFileURL) else { return nil }
        return try? JSONDecoder().decode(PersistedSession.self, from: data)
    }
}
