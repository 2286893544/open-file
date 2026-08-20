import AppKit
import Foundation

struct CodeEditor: Identifiable, Hashable {
    let id: String
    let name: String
    let bundleIdentifier: String
    let systemImage: String
}

enum EditorCatalog {
    static let supported: [CodeEditor] = [
        CodeEditor(
            id: "vscode",
            name: "Visual Studio Code",
            bundleIdentifier: "com.microsoft.VSCode",
            systemImage: "chevron.left.forwardslash.chevron.right"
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
        supported.filter { editor in
            workspace.urlForApplication(withBundleIdentifier: editor.bundleIdentifier) != nil
        }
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
