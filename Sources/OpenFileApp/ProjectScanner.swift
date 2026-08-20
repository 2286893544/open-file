import Foundation

struct ProjectScanner {
    private struct PendingDirectory {
        let url: URL
        let depth: Int
    }

    private static let markerPriority: [(String, ProjectKind)] = [
        ("Package.swift", .swift),
        ("project.yml", .xcode),
        ("package.json", .node),
        ("Cargo.toml", .rust),
        ("go.mod", .go),
        ("pyproject.toml", .python),
        ("requirements.txt", .python),
        ("pom.xml", .java),
        ("build.gradle", .java),
        ("build.gradle.kts", .java),
        ("Gemfile", .ruby),
        ("composer.json", .php),
        ("global.json", .dotnet),
        (".git", .git)
    ]

    private static let ignoredDirectoryNames: Set<String> = [
        ".build", ".cache", ".git", ".gradle", ".idea", ".next", ".swiftpm",
        ".venv", ".vscode", "Applications", "build", "DerivedData", "dist",
        "Library", "node_modules", "Pods", "target", "vendor"
    ]

    static func scan(
        roots: [URL],
        maximumDepth: Int = 4,
        maximumProjects: Int = 400,
        maximumDirectories: Int = 20_000
    ) async -> [Project] {
        await Task.detached(priority: .utility) {
            scanSynchronously(
                roots: roots,
                maximumDepth: maximumDepth,
                maximumProjects: maximumProjects,
                maximumDirectories: maximumDirectories
            )
        }.value
    }

    static func scanSynchronously(
        roots: [URL],
        maximumDepth: Int = 4,
        maximumProjects: Int = 400,
        maximumDirectories: Int = 20_000,
        fileManager: FileManager = .default
    ) -> [Project] {
        var queue = roots.map { PendingDirectory(url: $0.standardizedFileURL, depth: 0) }
        var nextDirectoryIndex = 0
        var visited = Set<String>()
        var projects: [Project] = []

        while nextDirectoryIndex < queue.count,
              projects.count < maximumProjects,
              visited.count < maximumDirectories {
            if Task.isCancelled { break }

            let current = queue[nextDirectoryIndex]
            nextDirectoryIndex += 1
            let path = current.url.standardizedFileURL.path
            guard visited.insert(path).inserted else { continue }

            var isDirectory: ObjCBool = false
            guard fileManager.fileExists(atPath: path, isDirectory: &isDirectory), isDirectory.boolValue else {
                continue
            }

            let children: [URL]
            do {
                children = try fileManager.contentsOfDirectory(
                    at: current.url,
                    includingPropertiesForKeys: [.isDirectoryKey, .isHiddenKey, .contentModificationDateKey],
                    options: []
                )
            } catch {
                continue
            }

            if let kind = detectProjectKind(in: children) {
                projects.append(makeProject(at: current.url, kind: kind))
                continue
            }

            guard current.depth < maximumDepth else { continue }

            for child in children {
                let name = child.lastPathComponent
                guard !ignoredDirectoryNames.contains(name), !name.hasPrefix(".") else { continue }

                let values = try? child.resourceValues(forKeys: [.isDirectoryKey, .isHiddenKey])
                guard values?.isDirectory == true, values?.isHidden != true else { continue }

                queue.append(PendingDirectory(url: child, depth: current.depth + 1))
            }
        }

        return projects
            .reduce(into: [String: Project]()) { result, project in
                result[project.path] = project
            }
            .values
            .sorted {
                if $0.lastModified == $1.lastModified {
                    return $0.name.localizedStandardCompare($1.name) == .orderedAscending
                }
                return $0.lastModified > $1.lastModified
            }
    }

    private static func detectProjectKind(in children: [URL]) -> ProjectKind? {
        let names = Set(children.map(\.lastPathComponent))

        if names.contains(where: { $0.hasSuffix(".xcodeproj") || $0.hasSuffix(".xcworkspace") }) {
            return .xcode
        }

        for (marker, kind) in markerPriority where names.contains(marker) {
            return kind
        }

        return nil
    }

    private static func makeProject(at url: URL, kind: ProjectKind) -> Project {
        let resourceValues = try? url.resourceValues(forKeys: [.contentModificationDateKey])
        return Project(
            name: url.lastPathComponent,
            path: url.standardizedFileURL.path,
            kind: kind,
            lastModified: resourceValues?.contentModificationDate ?? .distantPast,
            gitBranch: gitBranch(at: url)
        )
    }

    private static func gitBranch(at projectURL: URL) -> String? {
        let fileManager = FileManager.default
        let dotGitURL = projectURL.appendingPathComponent(".git")
        var headURL = dotGitURL.appendingPathComponent("HEAD")
        var isDirectory: ObjCBool = false

        if fileManager.fileExists(atPath: dotGitURL.path, isDirectory: &isDirectory), !isDirectory.boolValue,
           let gitFile = try? String(contentsOf: dotGitURL, encoding: .utf8),
           gitFile.hasPrefix("gitdir:") {
            let rawPath = gitFile.dropFirst("gitdir:".count).trimmingCharacters(in: .whitespacesAndNewlines)
            let gitDirectory = URL(fileURLWithPath: rawPath, relativeTo: projectURL).standardizedFileURL
            headURL = gitDirectory.appendingPathComponent("HEAD")
        }

        guard let head = try? String(contentsOf: headURL, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !head.isEmpty else {
            return nil
        }

        let prefix = "ref: refs/heads/"
        return head.hasPrefix(prefix) ? String(head.dropFirst(prefix.count)) : String(head.prefix(8))
    }
}
