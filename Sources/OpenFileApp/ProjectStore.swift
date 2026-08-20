import AppKit
import Foundation

@MainActor
final class ProjectStore: ObservableObject {
    @Published private(set) var projects: [Project] = []
    @Published private(set) var editors: [CodeEditor] = []
    @Published private(set) var rootPaths: [String] = []
    @Published var searchText = ""
    @Published var selectedEditorID = ""
    @Published private(set) var isScanning = false
    @Published var statusMessage: StatusMessage?

    private let defaults: UserDefaults
    private var scanTask: Task<Void, Never>?

    var filteredProjects: [Project] {
        ProjectSearch.filter(projects, query: searchText)
    }

    var selectedEditor: CodeEditor? {
        editors.first(where: { $0.id == selectedEditorID }) ?? editors.first
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        editors = EditorCatalog.installed()
        rootPaths = Self.loadRootPaths(defaults: defaults)

        let savedEditorID = defaults.string(forKey: DefaultsKey.selectedEditor)
        selectedEditorID = EditorCatalog.preferredEditorID(
            in: editors,
            savedEditorID: savedEditorID
        )

        refresh()
    }

    deinit {
        scanTask?.cancel()
    }

    func selectEditor(_ editor: CodeEditor) {
        selectedEditorID = editor.id
        defaults.set(editor.id, forKey: DefaultsKey.selectedEditor)
    }

    func addRoot(_ url: URL) {
        let path = url.standardizedFileURL.path
        guard !rootPaths.contains(path) else {
            statusMessage = StatusMessage(text: "这个目录已经在扫描列表中", kind: .info)
            return
        }

        rootPaths.append(path)
        persistRoots()
        refresh()
    }

    func removeRoot(_ path: String) {
        guard rootPaths.count > 1 else {
            statusMessage = StatusMessage(text: "至少保留一个扫描目录", kind: .warning)
            return
        }

        rootPaths.removeAll(where: { $0 == path })
        persistRoots()
        refresh()
    }

    func refresh() {
        scanTask?.cancel()
        reloadEditors()
        isScanning = true
        let roots = rootPaths.map { URL(fileURLWithPath: $0, isDirectory: true) }

        scanTask = Task { [weak self] in
            let projects = await ProjectScanner.scan(roots: roots)
            guard !Task.isCancelled, let self else { return }

            self.projects = projects
            self.isScanning = false
        }
    }

    private func reloadEditors() {
        editors = EditorCatalog.installed()
        guard !editors.contains(where: { $0.id == selectedEditorID }) else { return }

        let savedEditorID = defaults.string(forKey: DefaultsKey.selectedEditor)
        selectedEditorID = EditorCatalog.preferredEditorID(
            in: editors,
            savedEditorID: savedEditorID
        )
    }

    func open(
        _ project: Project,
        onSuccess: @escaping @MainActor () -> Void = {}
    ) {
        guard let editor = selectedEditor else {
            statusMessage = StatusMessage(text: "没有检测到可用的代码编辑器", kind: .warning)
            return
        }

        ProjectOpener.open(project, with: editor) { [weak self] result in
            Task { @MainActor in
                switch result {
                case .success:
                    self?.statusMessage = StatusMessage(
                        text: "已用 \(editor.name) 打开 \(project.name)",
                        kind: .success
                    )
                    onSuccess()
                case let .failure(error):
                    self?.statusMessage = StatusMessage(
                        text: error.localizedDescription,
                        kind: .warning
                    )
                }
            }
        }
    }

    private func persistRoots() {
        defaults.set(rootPaths, forKey: DefaultsKey.rootPaths)
    }

    private static func loadRootPaths(defaults: UserDefaults) -> [String] {
        if let savedPaths = defaults.stringArray(forKey: DefaultsKey.rootPaths), !savedPaths.isEmpty {
            return savedPaths
        }

        let fileManager = FileManager.default
        let home = fileManager.homeDirectoryForCurrentUser
        let candidates = ["Developer", "Projects", "Code", "Workspace", "Documents"]
            .map { home.appendingPathComponent($0, isDirectory: true).path }
            .filter { path in
                var isDirectory: ObjCBool = false
                return fileManager.fileExists(atPath: path, isDirectory: &isDirectory) && isDirectory.boolValue
            }

        return candidates.isEmpty ? [home.path] : candidates
    }
}

struct StatusMessage: Equatable {
    enum Kind {
        case success
        case warning
        case info
    }

    let text: String
    let kind: Kind
}

private enum DefaultsKey {
    static let rootPaths = "projectRootPaths"
    static let selectedEditor = "selectedEditor"
}
