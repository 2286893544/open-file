import Foundation
import XCTest
@testable import OpenFileApp

final class ProjectScannerTests: XCTestCase {
    private var temporaryDirectory: URL!

    override func setUpWithError() throws {
        temporaryDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("OpenFileTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(
            at: temporaryDirectory,
            withIntermediateDirectories: true
        )
    }

    override func tearDownWithError() throws {
        if let temporaryDirectory {
            try? FileManager.default.removeItem(at: temporaryDirectory)
        }
    }

    func testScannerFindsProjectsAndSkipsDependencyFolders() throws {
        let webProject = temporaryDirectory.appendingPathComponent("dashboard", isDirectory: true)
        let swiftProject = temporaryDirectory.appendingPathComponent("menubar", isDirectory: true)
        let ignoredProject = temporaryDirectory
            .appendingPathComponent("node_modules", isDirectory: true)
            .appendingPathComponent("ignored", isDirectory: true)

        try createMarker("package.json", in: webProject)
        try createMarker("Package.swift", in: swiftProject)
        try createMarker("package.json", in: ignoredProject)

        let projects = ProjectScanner.scanSynchronously(roots: [temporaryDirectory])

        XCTAssertEqual(Set(projects.map(\.name)), Set(["dashboard", "menubar"]))
        XCTAssertEqual(projects.first(where: { $0.name == "dashboard" })?.kind, .node)
        XCTAssertEqual(projects.first(where: { $0.name == "menubar" })?.kind, .swift)
    }

    func testScannerHonorsMaximumDepth() throws {
        let shallow = temporaryDirectory.appendingPathComponent("one", isDirectory: true)
        let deep = shallow
            .appendingPathComponent("two", isDirectory: true)
            .appendingPathComponent("three", isDirectory: true)
        try createMarker("go.mod", in: deep)

        let projects = ProjectScanner.scanSynchronously(
            roots: [temporaryDirectory],
            maximumDepth: 1
        )

        XCTAssertTrue(projects.isEmpty)
    }

    func testSearchMatchesNamePathKindAndBranch() {
        let projects = [
            Project(
                name: "payment-console",
                path: "/Users/demo/Projects/payment-console",
                kind: .node,
                lastModified: Date(),
                gitBranch: "feature/checkout"
            ),
            Project(
                name: "menu-helper",
                path: "/Users/demo/Swift/menu-helper",
                kind: .swift,
                lastModified: Date(),
                gitBranch: "main"
            )
        ]

        XCTAssertEqual(ProjectSearch.filter(projects, query: "checkout").map(\.name), ["payment-console"])
        XCTAssertEqual(ProjectSearch.filter(projects, query: "Swift").map(\.name), ["menu-helper"])
        XCTAssertEqual(ProjectSearch.filter(projects, query: "Node").map(\.name), ["payment-console"])
    }

    func testEditorCatalogDetectsNewlySupportedEditors() {
        let installedBundleIdentifiers: Set<String> = [
            "cn.trae.app",
            "com.aliyun.lingma.ide",
            "com.google.android.studio"
        ]

        let editors = EditorCatalog.installed { bundleIdentifier in
            installedBundleIdentifiers.contains(bundleIdentifier)
                ? URL(fileURLWithPath: "/Applications/Editor.app")
                : nil
        }

        XCTAssertEqual(editors.map(\.name), ["Trae CN", "Qoder CN", "Android Studio"])
    }

    func testTraeCNIsTheDefaultEditorButSavedSelectionWins() {
        let editors = EditorCatalog.supported.filter { editor in
            ["vscode", "trae-cn", "qoder"].contains(editor.id)
        }

        XCTAssertEqual(
            EditorCatalog.preferredEditorID(in: editors, savedEditorID: nil),
            "trae-cn"
        )
        XCTAssertEqual(
            EditorCatalog.preferredEditorID(in: editors, savedEditorID: "qoder"),
            "qoder"
        )
    }

    func testDefaultEditorFallsBackWhenTraeCNIsNotInstalled() {
        let editors = EditorCatalog.supported.filter { $0.id == "vscode" }

        XCTAssertEqual(
            EditorCatalog.preferredEditorID(in: editors, savedEditorID: nil),
            "vscode"
        )
    }

    private func createMarker(_ name: String, in directory: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent(name)
        try Data("{}".utf8).write(to: file)
    }
}
