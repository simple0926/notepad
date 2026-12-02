import Foundation

/// v0.6.3: 访达右键「快速操作 / 服务」一键安装器（新建 TXT 文件并自动用记事本打开）
public enum FinderQuickActionInstaller {
    public static let quickActionFolderName = "新建 TXT 文件.workflow"
    public static let desktopServiceName = "在桌面或当前窗口新建 TXT.workflow"

    public static var defaultServicesDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Services", isDirectory: true)
    }

    public static func shellScript(openApp: Bool = true) -> String {
        let openLine = openApp
            ? """
            if [ -d "/Applications/Notepad.app" ]; then
                open -a "/Applications/Notepad.app" "$TARGET"
            else
                open -b com.bugaixuqiu.notepad "$TARGET" 2>/dev/null || open "$TARGET"
            fi
            """
            : "echo \"$TARGET\""

        return """
        DIR=""
        if [ $# -gt 0 ] && [ -n "$1" ]; then
            if [ -d "$1" ]; then
                DIR="$1"
            else
                DIR="$(dirname "$1")"
            fi
        else
            DIR="$(osascript -e 'tell application "Finder" to if (count of windows) > 0 then POSIX path of (target of front window as alias) else POSIX path of (path to desktop folder)' 2>/dev/null || echo "$HOME/Desktop")"
        fi
        [ -z "$DIR" ] && DIR="$HOME/Desktop"
        DIR="${DIR%/}"
        TARGET="$DIR/新建文本文档.txt"
        N=2
        while [ -e "$TARGET" ]; do
            TARGET="$DIR/新建文本文档 $N.txt"
            N=$((N + 1))
        done
        : > "$TARGET"
        \(openLine)
        """
    }

    /// 安装两项访达快速操作/服务：
    /// 1) 右键任意文件夹或文件 → 快速操作 →「新建 TXT 文件」
    /// 2) 桌面空白处或任意窗口 → 访达菜单栏「服务」→「在桌面或当前窗口新建 TXT」（可绑定快捷键）
    @discardableResult
    public static func install(into servicesDir: URL = defaultServicesDirectory, refreshPBS: Bool = true) throws -> [URL] {
        let fm = FileManager.default
        try fm.createDirectory(at: servicesDir, withIntermediateDirectories: true)

        let script = shellScript(openApp: true)
        let folderWorkflow = servicesDir.appendingPathComponent(quickActionFolderName, isDirectory: true)
        let desktopWorkflow = servicesDir.appendingPathComponent(desktopServiceName, isDirectory: true)

        try writeWorkflowBundle(
            at: folderWorkflow,
            menuTitle: "新建 TXT 文件",
            acceptsFiles: true,
            script: script
        )
        try writeWorkflowBundle(
            at: desktopWorkflow,
            menuTitle: "在桌面或当前窗口新建 TXT",
            acceptsFiles: false,
            script: script
        )

        if refreshPBS {
            refreshServicesCache()
        }
        return [folderWorkflow, desktopWorkflow]
    }

    public static func uninstall(from servicesDir: URL = defaultServicesDirectory, refreshPBS: Bool = true) throws {
        let fm = FileManager.default
        for name in [quickActionFolderName, desktopServiceName] {
            let url = servicesDir.appendingPathComponent(name, isDirectory: true)
            if fm.fileExists(atPath: url.path) {
                try fm.removeItem(at: url)
            }
        }
        if refreshPBS {
            refreshServicesCache()
        }
    }

    public static func isInstalled(in servicesDir: URL = defaultServicesDirectory) -> Bool {
        let fm = FileManager.default
        return fm.fileExists(atPath: servicesDir.appendingPathComponent(quickActionFolderName).path)
    }

    private static func refreshServicesCache() {
        let pbs = Process()
        pbs.executableURL = URL(fileURLWithPath: "/System/Library/CoreServices/pbs")
        pbs.arguments = ["-update"]
        try? pbs.run()
    }

    private static func writeWorkflowBundle(at bundleURL: URL, menuTitle: String, acceptsFiles: Bool, script: String) throws {
        let fm = FileManager.default
        if fm.fileExists(atPath: bundleURL.path) {
            try fm.removeItem(at: bundleURL)
        }
        let contentsDir = bundleURL.appendingPathComponent("Contents", isDirectory: true)
        try fm.createDirectory(at: contentsDir, withIntermediateDirectories: true)

        let infoPlist = buildInfoPlist(menuTitle: menuTitle, acceptsFiles: acceptsFiles)
        let infoData = try PropertyListSerialization.data(fromPropertyList: infoPlist, format: .xml, options: 0)
        try infoData.write(to: contentsDir.appendingPathComponent("Info.plist"), options: .atomic)

        let docWflow = buildDocumentWflow(acceptsFiles: acceptsFiles, script: script)
        let wflowData = try PropertyListSerialization.data(fromPropertyList: docWflow, format: .xml, options: 0)
        try wflowData.write(to: contentsDir.appendingPathComponent("document.wflow"), options: .atomic)
    }

    private static func buildInfoPlist(menuTitle: String, acceptsFiles: Bool) -> [String: Any] {
        var service: [String: Any] = [
            "NSMenuItem": ["default": menuTitle],
            "NSMessage": "runWorkflowAsService",
            "NSRequiredContext": [
                "NSApplicationIdentifier": "com.apple.finder"
            ]
        ]
        if acceptsFiles {
            service["NSSendFileTypes"] = ["public.item"]
        }
        return [
            "NSServices": [service]
        ]
    }

    private static func buildDocumentWflow(acceptsFiles: Bool, script: String) -> [String: Any] {
        let actionUUID = UUID().uuidString
        let inputUUID = UUID().uuidString
        let outputUUID = UUID().uuidString

        let action: [String: Any] = [
            "action": [
                "AMAccepts": [
                    "Container": "List",
                    "Optional": true,
                    "Types": ["com.apple.cocoa.string"]
                ],
                "AMActionVersion": "2.0.3",
                "AMApplication": ["Automator"],
                "AMParameterProperties": [
                    "COMMAND_STRING": [:],
                    "CheckedForUserDefaultShell": [:],
                    "inputMethod": [:],
                    "shell": [:],
                    "source": [:]
                ],
                "AMProvides": [
                    "Container": "List",
                    "Types": ["com.apple.cocoa.string"]
                ],
                "ActionBundlePath": "/System/Library/Automator/Run Shell Script.action",
                "ActionName": "Run Shell Script",
                "ActionParameters": [
                    "COMMAND_STRING": script,
                    "CheckedForUserDefaultShell": true,
                    "inputMethod": 1,
                    "shell": "/bin/zsh",
                    "source": ""
                ],
                "BundleIdentifier": "com.apple.RunShellScript",
                "CFBundleVersion": "2.0.3",
                "CanShowSelectedItemsWhenRun": false,
                "CanShowWhenRun": false,
                "Category": ["AMCategoryUtilities"],
                "Class Name": "RunShellScriptAction",
                "InputUUID": inputUUID,
                "Keywords": ["Shell", "Script", "Command", "Run", "Unix"],
                "OutputUUID": outputUUID,
                "UUID": actionUUID,
                "UnlocalizedApplications": ["Automator"],
                "arguments": [
                    "0": ["default value": 1, "name": "inputMethod", "required": "0", "type": "0", "uuid": "0"],
                    "1": ["default value": "", "name": "source", "required": "0", "type": "0", "uuid": "1"],
                    "2": ["default value": false, "name": "CheckedForUserDefaultShell", "required": "0", "type": "0", "uuid": "2"],
                    "3": ["default value": "", "name": "COMMAND_STRING", "required": "0", "type": "0", "uuid": "3"],
                    "4": ["default value": "/bin/zsh", "name": "shell", "required": "0", "type": "0", "uuid": "4"]
                ],
                "isViewVisible": true
            ],
            "isViewVisible": true
        ]

        let meta: [String: Any] = [
            "applicationBundleID": "com.apple.finder",
            "applicationBundleIDsByPath": [
                "/System/Library/CoreServices/Finder.app": "com.apple.finder"
            ],
            "applicationPath": "/System/Library/CoreServices/Finder.app",
            "applicationPaths": ["/System/Library/CoreServices/Finder.app"],
            "inputTypeIdentifier": acceptsFiles ? "com.apple.Automator.fileSystemObject" : "com.apple.Automator.nothing",
            "outputTypeIdentifier": "com.apple.Automator.nothing",
            "presentationMode": 15,
            "processesInput": false,
            "serviceApplicationBundleID": "com.apple.finder",
            "serviceApplicationPath": "/System/Library/CoreServices/Finder.app",
            "serviceInputTypeIdentifier": acceptsFiles ? "com.apple.Automator.fileSystemObject" : "com.apple.Automator.nothing",
            "serviceOutputTypeIdentifier": "com.apple.Automator.nothing",
            "serviceProcessesInput": false,
            "systemImageName": "NSActionTemplate",
            "useAutomaticInputType": false,
            "workflowTypeIdentifier": "com.apple.Automator.servicesMenu"
        ]

        return [
            "AMApplicationBuild": "523",
            "AMApplicationVersion": "2.10",
            "AMDocumentVersion": "2",
            "actions": [action],
            "connectors": [:],
            "workflowMetaData": meta
        ]
    }
}
