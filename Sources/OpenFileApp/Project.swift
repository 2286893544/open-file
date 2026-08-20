import Foundation

struct Project: Identifiable, Hashable, Sendable {
    let name: String
    let path: String
    let kind: ProjectKind
    let lastModified: Date
    let gitBranch: String?

    var id: String { path }

    var url: URL {
        URL(fileURLWithPath: path, isDirectory: true)
    }
}

enum ProjectKind: String, CaseIterable, Sendable {
    case node = "Node.js"
    case swift = "Swift"
    case xcode = "Xcode"
    case rust = "Rust"
    case go = "Go"
    case python = "Python"
    case java = "Java"
    case ruby = "Ruby"
    case php = "PHP"
    case dotnet = ".NET"
    case git = "Git"
    case generic = "项目"

    var systemImage: String {
        switch self {
        case .swift, .xcode:
            return "swift"
        case .node:
            return "shippingbox"
        case .rust:
            return "gearshape.2"
        case .go:
            return "bolt.horizontal"
        case .python:
            return "chevron.left.forwardslash.chevron.right"
        case .java:
            return "cup.and.saucer"
        case .ruby:
            return "diamond"
        case .php, .dotnet:
            return "curlybraces"
        case .git:
            return "arrow.triangle.branch"
        case .generic:
            return "folder"
        }
    }
}

enum ProjectSearch {
    static func filter(_ projects: [Project], query: String) -> [Project] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return projects }

        return projects.filter { project in
            project.name.localizedStandardContains(needle)
                || project.path.localizedStandardContains(needle)
                || project.kind.rawValue.localizedStandardContains(needle)
                || (project.gitBranch?.localizedStandardContains(needle) ?? false)
        }
    }
}
