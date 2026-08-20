import AppKit
import Foundation

struct CodeEditor: Identifiable, Hashable {
    let id: String
    let name: String
    let bundleIdentifier: String
    let systemImage: String
}

enum EditorCatalog {
    static let defaultEditorID = "trae-cn"

    static let supported: [CodeEditor] = [
        CodeEditor(
            id: "vscode",
            name: "Visual Studio Code",
            bundleIdentifier: "com.microsoft.VSCode",
            systemImage: "chevron.left.forwardslash.chevron.right"
        ),
        CodeEditor(
            id: "trae-cn",
            name: "Trae CN",
            bundleIdentifier: "cn.trae.app",
            systemImage: "sparkles"
        ),
        CodeEditor(
            id: "qoder-cn",
            name: "Qoder CN",
            bundleIdentifier: "com.aliyun.lingma.ide",
            systemImage: "wand.and.stars"
        ),
        CodeEditor(
            id: "qoder",
            name: "Qoder",
            bundleIdentifier: "com.qoder.ide",
            systemImage: "wand.and.stars"
        ),
        CodeEditor(
            id: "cursor",
            name: "Cursor",
            bundleIdentifier: "com.todesktop.230313mzl4w4u92",
            systemImage: "cursorarrow.rays"
        ),
        CodeEditor(
            id: "windsurf",
            name: "Windsurf",
            bundleIdentifier: "com.codeium.windsurf",
            systemImage: "wind"
        ),
        CodeEditor(
            id: "zed",
            name: "Zed",
            bundleIdentifier: "dev.zed.Zed",
            systemImage: "bolt.fill"
        ),
        CodeEditor(
            id: "sublime",
            name: "Sublime Text",
            bundleIdentifier: "com.sublimetext.4",
            systemImage: "text.alignleft"
        ),
        CodeEditor(
            id: "xcode",
            name: "Xcode",
            bundleIdentifier: "com.apple.dt.Xcode",
            systemImage: "hammer.fill"
        ),
        CodeEditor(
            id: "android-studio",
            name: "Android Studio",
            bundleIdentifier: "com.google.android.studio",
            systemImage: "apps.iphone"
        ),
        CodeEditor(
            id: "wechat-devtools",
            name: "微信开发者工具",
            bundleIdentifier: "com.tencent.webplusdevtools",
            systemImage: "message"
        ),
        CodeEditor(
            id: "webstorm",
            name: "WebStorm",
            bundleIdentifier: "com.jetbrains.WebStorm",
            systemImage: "network"
        ),
        CodeEditor(
            id: "idea",
            name: "IntelliJ IDEA",
            bundleIdentifier: "com.jetbrains.intellij",
            systemImage: "square.stack.3d.up"
        )
    ]

    static func installed(workspace: NSWorkspace = .shared) -> [CodeEditor] {
        installed { bundleIdentifier in
            workspace.urlForApplication(withBundleIdentifier: bundleIdentifier)
        }
    }

    static func installed(
        applicationURLForBundleIdentifier: (String) -> URL?
    ) -> [CodeEditor] {
        supported.filter { editor in
            applicationURLForBundleIdentifier(editor.bundleIdentifier) != nil
        }
    }

    static func preferredEditorID(
        in editors: [CodeEditor],
        savedEditorID: String?
    ) -> String {
        if let savedEditorID,
           editors.contains(where: { $0.id == savedEditorID }) {
            return savedEditorID
        }

        return editors.first(where: { $0.id == defaultEditorID })?.id
            ?? editors.first?.id
            ?? ""
    }
}

enum ProjectOpener {
    static func open(
        _ project: Project,
        with editor: CodeEditor,
        workspace: NSWorkspace = .shared,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let applicationURL = workspace.urlForApplication(withBundleIdentifier: editor.bundleIdentifier) else {
            completion(.failure(ProjectOpenError.editorNotInstalled(editor.name)))
            return
        }

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        configuration.addsToRecentItems = true

        workspace.open(
            [project.url],
            withApplicationAt: applicationURL,
            configuration: configuration
        ) { _, error in
            if let error {
                completion(.failure(error))
            } else {
                completion(.success(()))
            }
        }
    }
}

enum ProjectOpenError: LocalizedError {
    case editorNotInstalled(String)

    var errorDescription: String? {
        switch self {
        case let .editorNotInstalled(name):
            return "未检测到 \(name)"
        }
    }
}
