import AppKit
import Combine
import Foundation

enum PackageManager: String, CaseIterable, Sendable {
    case pnpm
    case yarn
    case npm
    case bun

    var displayName: String { rawValue }

    static func detect(in directory: URL, fileManager: FileManager = .default) -> PackageManager? {
        let lockFiles: [(String, PackageManager)] = [
            ("pnpm-lock.yaml", .pnpm),
            ("yarn.lock", .yarn),
            ("package-lock.json", .npm),
            ("bun.lockb", .bun),
            ("bun.lock", .bun)
        ]

        return lockFiles.first(where: {
            fileManager.fileExists(atPath: directory.appendingPathComponent($0.0).path)
        })?.1
    }
}

struct PackageScript: Identifiable, Hashable, Sendable {
    let name: String
    let command: String

    var id: String { name }

    var isRecommendedDevelopmentScript: Bool {
        developmentPriority < 4
    }

    var developmentPriority: Int {
        switch name {
        case "dev:weapp": return 0
        case "dev": return 1
        case "start": return 2
        case "dev:h5": return 3
        default: return 10
        }
    }
}

struct GitBranch: Identifiable, Hashable, Sendable {
    let name: String
    let isRemote: Bool
    let isCurrent: Bool

    var id: String { name }

    var displayName: String {
        isRemote ? name.replacingOccurrences(of: "origin/", with: "") : name
    }

    static func resolve(_ input: String, in branches: [GitBranch]) -> GitBranch? {
        let target = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !target.isEmpty else { return nil }

        return branches.first(where: { $0.name == target })
            ?? branches.first(where: { $0.displayName == target })
    }
}

struct GitWorkingTreeState: Equatable, Sendable {
    let hasChanges: Bool
    let hasConflicts: Bool

    var label: String {
        if hasConflicts { return "存在冲突" }
        if hasChanges { return "有未提交改动" }
        return "工作区干净"
    }
}

struct MiniProgramProjectProfile: Equatable, Sendable {
    let project: Project
    let packageManager: PackageManager?
    let scripts: [PackageScript]
    let branches: [GitBranch]
    let gitCommands: [String]
    let currentBranch: String?
    let gitState: GitWorkingTreeState

    var isMiniProgram: Bool {
        scripts.contains(where: { $0.name.contains("weapp") })
    }
}

enum WorkspacePhase: Equatable {
    case idle
    case inspecting
    case ready
    case switchingBranch
    case runningCommand
    case startingServer
    case runningServer
    case stoppingServer
    case failed(String)

    var title: String {
        switch self {
        case .idle: return "等待选择项目"
        case .inspecting: return "正在识别项目"
        case .ready: return "开发就绪"
        case .switchingBranch: return "正在切换分支"
        case .runningCommand: return "正在执行命令"
        case .startingServer: return "正在启动开发服务"
        case .runningServer: return "开发服务运行中"
        case .stoppingServer: return "正在停止服务"
        case .failed: return "需要处理"
        }
    }

    var systemImage: String {
        switch self {
        case .idle, .ready: return "checkmark.circle"
        case .inspecting, .switchingBranch, .runningCommand, .startingServer, .stoppingServer:
            return "arrow.triangle.2.circlepath"
        case .runningServer: return "bolt.circle.fill"
        case .failed: return "exclamationmark.triangle.fill"
        }
    }
}

struct WorkflowLog: Identifiable, Equatable {
    enum Kind: Equatable {
        case command
        case output
        case success
        case warning
    }

    let id = UUID()
    let text: String
    let kind: Kind
}

struct TerminalCommandSuggestion: Identifiable, Hashable {
    let title: String
    let command: String

    var id: String { command }
}

struct DevelopmentService: Identifiable, Equatable {
    let id: UUID
    let scriptName: String
    let command: String
}

@MainActor
final class MiniProgramWorkspace: ObservableObject, Identifiable {
    let id = UUID()
    @Published private(set) var selectedProject: Project?
    @Published private(set) var profile: MiniProgramProjectProfile?
    @Published var selectedBranchName = ""
    @Published var selectedScriptName = ""
    @Published var terminalCommand = ""
    @Published private(set) var phase: WorkspacePhase = .idle
    @Published private(set) var logs: [WorkflowLog] = []
    @Published private(set) var terminalHistory: [String] = []
    @Published private(set) var developmentServices: [DevelopmentService] = []

    private var inspectionTask: Task<Void, Never>?
    private var serverProcesses: [DevelopmentService.ID: Process] = [:]
    private var outputPipes: [DevelopmentService.ID: Pipe] = [:]
    private var errorPipes: [DevelopmentService.ID: Pipe] = [:]

    var hasRunningServer: Bool { !developmentServices.isEmpty }

    var selectedBranch: GitBranch? {
        guard let branches = profile?.branches else { return nil }
        return GitBranch.resolve(selectedBranchName, in: branches)
    }

    func branches(matching input: String) -> [GitBranch] {
        guard let branches = profile?.branches else { return [] }
        let query = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return Array(branches.prefix(6)) }

        return branches
            .filter { $0.name.localizedCaseInsensitiveContains(query) || $0.displayName.localizedCaseInsensitiveContains(query) }
            .prefix(6)
            .map { $0 }
    }

    var selectedScript: PackageScript? {
        profile?.scripts.first(where: { $0.name == selectedScriptName })
    }

    var logText: String {
        logs.map(\.text).joined(separator: "\n")
    }

    var terminalExecutionPreview: String? {
        guard let selectedProject else { return nil }
        let command = terminalCommand.trimmingCharacters(in: .whitespacesAndNewlines)
        let homeDirectory = FileManager.default.homeDirectoryForCurrentUser.path
        let directory = selectedProject.url.path.replacingOccurrences(of: homeDirectory, with: "~")
        return command.isEmpty
            ? "执行目录：\(directory)"
            : "将在 \(directory) 执行：$ \(command)"
    }

    var terminalInlineCompletion: String {
        let query = terminalCommand.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty,
              let suggestion = terminalSuggestions.first(where: {
                  $0.command.lowercased().hasPrefix(query.lowercased()) && $0.command.count > query.count
              }) else {
            return ""
        }

        return String(suggestion.command.dropFirst(query.count))
    }

    @discardableResult
    func acceptTerminalInlineCompletion() -> Bool {
        let completion = terminalInlineCompletion
        guard !completion.isEmpty else { return false }
        terminalCommand.append(completion)
        return true
    }

    var terminalSuggestions: [TerminalCommandSuggestion] {
        let manager = profile?.packageManager?.rawValue ?? "pnpm"
        let common = [
            TerminalCommandSuggestion(title: "查看 Git 状态", command: "git status"),
            TerminalCommandSuggestion(title: "查看当前分支", command: "git branch --show-current"),
            TerminalCommandSuggestion(title: "安装依赖", command: "\(manager) install"),
            TerminalCommandSuggestion(title: "启动小程序", command: "\(manager) run dev:weapp")
        ]
        let scripts = (profile?.scripts ?? []).map {
            TerminalCommandSuggestion(title: "项目脚本", command: "\(manager) run \($0.name)")
        }
        let query = terminalCommand.trimmingCharacters(in: .whitespacesAndNewlines)
        let history = terminalHistory.map { TerminalCommandSuggestion(title: "最近执行", command: $0) }
        guard !query.isEmpty else { return Array((history + common).prefix(6)) }

        let optionCompletions = Self.gitOptionCompletions(for: query)
        let gitCommands = query.lowercased().hasPrefix("git")
            ? (profile?.gitCommands ?? []).map { "git \($0)" } + optionCompletions
            : []
        let candidates = history + common + scripts + gitCommands.map { TerminalCommandSuggestion(title: "Git 命令", command: $0) }
        let matches = candidates.filter {
            $0.title.localizedCaseInsensitiveContains(query)
                || $0.command.localizedCaseInsensitiveContains(query)
                || Self.fuzzyMatches(query, candidate: $0.command)
        }

        var seenCommands = Set<String>()
        let unique = matches.filter { seenCommands.insert($0.command).inserted }
        return unique
            .enumerated()
            .sorted {
                let leftScore = Self.suggestionScore(query, candidate: $0.element.command)
                let rightScore = Self.suggestionScore(query, candidate: $1.element.command)
                return leftScore == rightScore ? $0.offset < $1.offset : leftScore < rightScore
            }
            .prefix(8)
            .map(\.element)
    }

    func select(_ project: Project) {
        guard selectedProject?.id != project.id else { return }
        guard !hasRunningServer else {
            append("开发服务仍在运行，请先停止 \(selectedProject?.name ?? "当前项目") 后再切换项目", kind: .warning)
            return
        }
        selectedProject = project
        profile = nil
        selectedBranchName = ""
        selectedScriptName = ""
        terminalCommand = ""
        logs = []
        inspectSelectedProject()
    }

    func clearSelection() {
        guard !hasRunningServer else {
            append("开发服务仍在运行，请先中断或终止后再返回项目列表", kind: .warning)
            return
        }
        inspectionTask?.cancel()
        selectedProject = nil
        profile = nil
        selectedBranchName = ""
        selectedScriptName = ""
        terminalCommand = ""
        phase = hasRunningServer ? .runningServer : .idle
        logs = []
    }

    func refresh() {
        inspectSelectedProject()
    }

    func switchToSelectedBranch(onSuccess: @escaping () -> Void) {
        guard let profile else { return }
        let input = selectedBranchName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else {
            fail(with: "请输入或从建议中选择目标分支")
            return
        }
        let branch = GitBranch.resolve(input, in: profile.branches)
            ?? GitBranch(name: input, isRemote: input.hasPrefix("origin/"), isCurrent: false)
        guard branch.name != profile.currentBranch else {
            append("已处于 \(branch.displayName)", kind: .output)
            return
        }

        phase = .switchingBranch
        append("准备切换到 \(branch.displayName)…", kind: .command)
        let projectURL = profile.project.url

        Task { [weak self] in
            let latestState = await Task.detached(priority: .userInitiated) {
                MiniProgramProjectInspector.gitState(at: projectURL)
            }.value

            guard let self else { return }
            if latestState.hasConflicts {
                self.fail(with: "检测到 Git 冲突，请先解决冲突后再切换分支")
                return
            }
            if latestState.hasChanges {
                self.fail(with: "工作区有未提交改动，请先提交或 stash；为避免丢失改动，未执行切换")
                return
            }

            self.performBranchSwitch(branch, projectURL: projectURL, onSuccess: onSuccess)
        }
    }

    func startDevelopmentServer() {
        guard let profile, let manager = profile.packageManager, let script = selectedScript else {
            fail(with: "未找到可启动的开发脚本")
            return
        }

        phase = .startingServer
        let command = packageCommand(manager, arguments: ["run", script.name], directory: profile.project.url)
        append("\(manager.displayName) run \(script.name)", kind: .command)
        startServer(command, scriptName: script.name)
    }

    func runTerminalCommand() {
        guard let project = selectedProject else { return }
        let command = terminalCommand.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !command.isEmpty else { return }

        phase = .runningCommand
        append("$ \(command)", kind: .command)
        terminalHistory.removeAll { $0 == command }
        terminalHistory.insert(command, at: 0)
        terminalHistory = Array(terminalHistory.prefix(20))
        terminalCommand = ""

        runCommand(.userCommand(command, directory: project.url)) { [weak self] result in
            guard let self else { return }
            if result.succeeded {
                self.append(result.combinedOutput.isEmpty ? "命令执行完成" : result.combinedOutput, kind: .success)
                self.phase = self.hasRunningServer ? .runningServer : .ready
            } else {
                self.fail(with: result.combinedOutput)
            }
        }
    }

    func interruptDevelopmentServer(_ service: DevelopmentService, force: Bool = false) {
        guard let serverProcess = serverProcesses[service.id], serverProcess.isRunning else {
            append("没有由 Open File 启动的开发服务", kind: .output)
            return
        }

        phase = .stoppingServer
        append("[\(service.scriptName)] \(force ? "正在终止开发服务…" : "正在中断开发服务…")", kind: .command)
        if force {
            serverProcess.terminate()
        } else {
            serverProcess.interrupt()
        }
    }

    func interruptDevelopmentServer(force: Bool = false) {
        guard let service = developmentServices.last else {
            append("没有由 Open File 启动的开发服务", kind: .output)
            return
        }
        interruptDevelopmentServer(service, force: force)
    }

    func clearLogs() {
        logs = []
    }

    @discardableResult
    func copyLogsToClipboard() -> Bool {
        let text = logText
        guard !text.isEmpty else { return false }

        NSPasteboard.general.clearContents()
        return NSPasteboard.general.setString(text, forType: .string)
    }

    func openWeChatDevTools() {
        guard let project = selectedProject else { return }
        guard let applicationURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.tencent.webplusdevtools") else {
            fail(with: "未检测到微信开发者工具")
            return
        }

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.open([project.url], withApplicationAt: applicationURL, configuration: configuration) { [weak self] _, error in
            Task { @MainActor in
                if let error {
                    self?.fail(with: error.localizedDescription)
                } else {
                    self?.append("已将当前项目目录交给微信开发者工具", kind: .success)
                }
            }
        }
    }

    private func inspectSelectedProject() {
        guard let selectedProject else { return }
        inspectionTask?.cancel()
        phase = .inspecting
        let project = selectedProject

        inspectionTask = Task { [weak self] in
            let inspected = await Task.detached(priority: .userInitiated) {
                MiniProgramProjectInspector.inspect(project)
            }.value

            guard let self, self.selectedProject?.id == project.id else { return }
            self.profile = inspected
            self.selectedBranchName = inspected.currentBranch ?? inspected.branches.first?.name ?? ""
            self.selectedScriptName = inspected.scripts.first(where: \.isRecommendedDevelopmentScript)?.name
                ?? inspected.scripts.first?.name
                ?? ""
            self.phase = self.hasRunningServer ? .runningServer : .ready
        }
    }

    private func performBranchSwitch(
        _ branch: GitBranch,
        projectURL: URL,
        onSuccess: @escaping () -> Void
    ) {
        if branch.isRemote {
            let localName = branch.displayName
            append("git switch \(localName)", kind: .command)
            runCommand(gitCommand(["switch", localName], directory: projectURL)) { [weak self] firstAttempt in
                guard let self else { return }
                if firstAttempt.succeeded {
                    self.finishBranchSwitch(onSuccess: onSuccess)
                    return
                }

                self.append("git switch --track -c \(localName) \(branch.name)", kind: .command)
                self.runCommand(self.gitCommand(["switch", "--track", "-c", localName, branch.name], directory: projectURL)) { [weak self] trackedAttempt in
                    guard let self else { return }
                    if trackedAttempt.succeeded {
                        self.finishBranchSwitch(onSuccess: onSuccess)
                    } else {
                        self.fail(with: trackedAttempt.combinedOutput)
                    }
                }
            }
        } else {
            append("git switch \(branch.name)", kind: .command)
            runCommand(gitCommand(["switch", branch.name], directory: projectURL)) { [weak self] result in
                guard let self else { return }
                if result.succeeded {
                    self.finishBranchSwitch(onSuccess: onSuccess)
                } else {
                    self.fail(with: result.combinedOutput)
                }
            }
        }
    }

    private func finishBranchSwitch(onSuccess: @escaping () -> Void) {
        append("分支切换完成", kind: .success)
        onSuccess()
        inspectSelectedProject()
    }

    private func startServer(_ command: ShellCommand, scriptName: String) {
        let service = DevelopmentService(
            id: UUID(),
            scriptName: scriptName,
            command: "\(command.executable) \(command.arguments.joined(separator: " "))"
        )
        let process = Process()
        let output = Pipe()
        let errorOutput = Pipe()
        process.executableURL = URL(fileURLWithPath: command.executable)
        process.arguments = command.arguments
        process.currentDirectoryURL = command.directory
        process.environment = ProcessInfo.processInfo.environment.merging(command.environment, uniquingKeysWith: { _, custom in custom })
        process.standardOutput = output
        process.standardError = errorOutput

        let appendOutput: (Data) -> Void = { [weak self] data in
            guard let text = String(data: data, encoding: .utf8), !text.isEmpty else { return }
            Task { @MainActor in
                self?.append("[\(service.scriptName)] \(text)", kind: .output)
            }
        }
        output.fileHandleForReading.readabilityHandler = { handle in appendOutput(handle.availableData) }
        errorOutput.fileHandleForReading.readabilityHandler = { handle in appendOutput(handle.availableData) }

        process.terminationHandler = { [weak self, weak output, weak errorOutput] finishedProcess in
            output?.fileHandleForReading.readabilityHandler = nil
            errorOutput?.fileHandleForReading.readabilityHandler = nil
            Task { @MainActor in
                guard let self else { return }
                self.serverProcesses[service.id] = nil
                self.outputPipes[service.id] = nil
                self.errorPipes[service.id] = nil
                self.developmentServices.removeAll { $0.id == service.id }
                self.phase = self.hasRunningServer ? .runningServer : .ready
                self.append("[\(service.scriptName)] 开发服务已结束，退出码 \(finishedProcess.terminationStatus)", kind: finishedProcess.terminationStatus == 0 ? .output : .warning)
            }
        }

        do {
            try process.run()
            serverProcesses[service.id] = process
            outputPipes[service.id] = output
            errorPipes[service.id] = errorOutput
            developmentServices.append(service)
            phase = .runningServer
            append("[\(service.scriptName)] 开发服务已启动，输出会显示在下方日志中", kind: .success)
        } catch {
            output.fileHandleForReading.readabilityHandler = nil
            errorOutput.fileHandleForReading.readabilityHandler = nil
            fail(with: error.localizedDescription)
        }
    }

    private func runCommand(_ command: ShellCommand, completion: @escaping (CommandResult) -> Void) {
        Task { [weak self] in
            let result = await Task.detached(priority: .userInitiated) {
                CommandRunner.run(command)
            }.value
            guard self != nil else { return }
            completion(result)
        }
    }

    private func packageCommand(
        _ manager: PackageManager,
        arguments: [String],
        directory: URL,
        environment: [String: String] = [:]
    ) -> ShellCommand {
        ShellCommand.package(manager: manager, arguments: arguments, directory: directory, environment: environment)
    }

    private func gitCommand(_ arguments: [String], directory: URL) -> ShellCommand {
        ShellCommand.git(arguments: arguments, directory: directory)
    }

    private func append(_ text: String, kind: WorkflowLog.Kind) {
        let lines = text
            .split(whereSeparator: \.isNewline)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let entries = lines.isEmpty ? [WorkflowLog(text: text, kind: kind)] : lines.map { WorkflowLog(text: $0, kind: kind) }
        logs.append(contentsOf: entries)
        if logs.count > 160 {
            logs.removeFirst(logs.count - 160)
        }
    }

    private func fail(with output: String) {
        let message = output.trimmingCharacters(in: .whitespacesAndNewlines)
        phase = .failed(message.isEmpty ? "操作未能完成" : message)
        append(message.isEmpty ? "操作未能完成" : message, kind: .warning)
    }

    private static func fuzzyMatches(_ query: String, candidate: String) -> Bool {
        let needle = query.lowercased().filter { !$0.isWhitespace }
        guard !needle.isEmpty else { return true }

        var searchStart = candidate.lowercased().startIndex
        let haystack = candidate.lowercased()
        for character in needle {
            guard let found = haystack[searchStart...].firstIndex(of: character) else { return false }
            searchStart = haystack.index(after: found)
        }
        return true
    }

    private static func suggestionScore(_ query: String, candidate: String) -> Int {
        let needle = query.lowercased().filter { !$0.isWhitespace }
        let haystack = candidate.lowercased().filter { !$0.isWhitespace }
        let commonPrefix = zip(needle, haystack).prefix { $0 == $1 }.count
        let exactPenalty = haystack.hasPrefix(needle) ? 0 : 100
        return exactPenalty + (needle.count - commonPrefix) * 10 + abs(haystack.count - needle.count)
    }

    private static func gitOptionCompletions(for query: String) -> [String] {
        let input = query.lowercased()
        if input.hasPrefix("git stash") {
            return [
                "git stash -u",
                "git stash --include-untracked",
                "git stash -a",
                "git stash --all",
                "git stash -p",
                "git stash --patch",
                "git stash -k",
                "git stash --keep-index",
                "git stash -S",
                "git stash --staged",
                "git stash -q",
                "git stash --quiet",
                "git stash -m \"\"",
                "git stash --message \"\"",
                "git stash push",
                "git stash list",
                "git stash show",
                "git stash apply",
                "git stash pop",
                "git stash drop",
                "git stash clear",
                "git stash branch"
            ]
        }
        if input.hasPrefix("git switch") {
            return [
                "git switch -c ",
                "git switch --create ",
                "git switch -t ",
                "git switch --track ",
                "git switch --detach ",
                "git switch --discard-changes"
            ]
        }
        if input.hasPrefix("git status") {
            return ["git status -s", "git status --short", "git status -b", "git status --branch"]
        }
        return []
    }
}

private struct ShellCommand: Sendable {
    let executable: String
    let arguments: [String]
    let directory: URL
    let environment: [String: String]

    static func package(
        manager: PackageManager,
        arguments: [String],
        directory: URL,
        environment: [String: String]
    ) -> ShellCommand {
        let components = [manager.rawValue] + arguments
        return shell(components: components, directory: directory, environment: environment)
    }

    static func git(arguments: [String], directory: URL) -> ShellCommand {
        shell(components: ["/usr/bin/git"] + arguments, directory: directory, environment: [:])
    }

    static func userCommand(_ command: String, directory: URL) -> ShellCommand {
        let script = "if [ -s \"$HOME/.nvm/nvm.sh\" ]; then . \"$HOME/.nvm/nvm.sh\"; fi; \(command)"
        return ShellCommand(executable: "/bin/zsh", arguments: ["-lc", script], directory: directory, environment: [:])
    }

    private static func shell(
        components: [String],
        directory: URL,
        environment: [String: String]
    ) -> ShellCommand {
        let command = components.map(shellQuote).joined(separator: " ")
        let script = "if [ -s \"$HOME/.nvm/nvm.sh\" ]; then . \"$HOME/.nvm/nvm.sh\"; fi; exec \(command)"
        return ShellCommand(executable: "/bin/zsh", arguments: ["-lc", script], directory: directory, environment: environment)
    }

    private static func shellQuote(_ value: String) -> String {
        "'\(value.replacingOccurrences(of: "'", with: "'\\\"'\\\"'"))'"
    }
}

private struct CommandResult: Sendable {
    let status: Int32
    let output: String
    let error: String

    var succeeded: Bool { status == 0 }
    var combinedOutput: String {
        [output, error]
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .joined(separator: "\n")
    }
}

private enum CommandRunner {
    static func run(_ command: ShellCommand) -> CommandResult {
        let process = Process()
        let output = Pipe()
        let error = Pipe()
        process.executableURL = URL(fileURLWithPath: command.executable)
        process.arguments = command.arguments
        process.currentDirectoryURL = command.directory
        process.environment = ProcessInfo.processInfo.environment.merging(command.environment, uniquingKeysWith: { _, custom in custom })
        process.standardOutput = output
        process.standardError = error

        do {
            try process.run()
            process.waitUntilExit()
            return CommandResult(
                status: process.terminationStatus,
                output: String(data: output.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? "",
                error: String(data: error.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            )
        } catch {
            return CommandResult(status: 1, output: "", error: error.localizedDescription)
        }
    }
}

@MainActor
final class MiniProgramWorkspaceTabs: ObservableObject {
    @Published private(set) var workspaces: [MiniProgramWorkspace] = []
    @Published private(set) var activeWorkspaceID: MiniProgramWorkspace.ID?

    var activeWorkspace: MiniProgramWorkspace? {
        workspaces.first(where: { $0.id == activeWorkspaceID })
    }

    func open(_ project: Project) {
        if let existing = workspaces.first(where: { $0.selectedProject?.id == project.id }) {
            activeWorkspaceID = existing.id
            return
        }

        let workspace = MiniProgramWorkspace()
        workspace.select(project)
        workspaces.append(workspace)
        activeWorkspaceID = workspace.id
    }

    func activate(_ workspace: MiniProgramWorkspace) {
        guard workspaces.contains(where: { $0.id == workspace.id }) else { return }
        activeWorkspaceID = workspace.id
    }

    func close(_ workspace: MiniProgramWorkspace) {
        guard workspaces.contains(where: { $0.id == workspace.id }) else { return }
        guard !workspace.hasRunningServer else { return }

        let wasActive = activeWorkspaceID == workspace.id
        workspace.clearSelection()
        workspaces.removeAll { $0.id == workspace.id }
        if wasActive {
            activeWorkspaceID = workspaces.last?.id
        }
    }

    func isActive(for project: Project) -> Bool {
        activeWorkspace?.selectedProject?.id == project.id
    }
}

enum MiniProgramProjectInspector {
    private struct PackageFile: Decodable {
        let scripts: [String: String]?
    }

    static func inspect(_ project: Project) -> MiniProgramProjectProfile {
        let packageManager = PackageManager.detect(in: project.url)
        let scripts = loadScripts(from: project.url)
        let currentBranch = gitOutput(["branch", "--show-current"], at: project.url).trimmingCharacters(in: .whitespacesAndNewlines)
        let branches = loadBranches(at: project.url, currentBranch: currentBranch)
        let gitCommands = loadGitCommands(at: project.url)

        return MiniProgramProjectProfile(
            project: project,
            packageManager: packageManager,
            scripts: scripts,
            branches: branches,
            gitCommands: gitCommands,
            currentBranch: currentBranch.isEmpty ? nil : currentBranch,
            gitState: gitState(at: project.url)
        )
    }

    static func gitState(at directory: URL) -> GitWorkingTreeState {
        let changes = gitOutput(["status", "--porcelain"], at: directory)
        let conflicts = gitOutput(["diff", "--name-only", "--diff-filter=U"], at: directory)
        return GitWorkingTreeState(
            hasChanges: !changes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            hasConflicts: !conflicts.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        )
    }

    private static func loadScripts(from directory: URL) -> [PackageScript] {
        let packageURL = directory.appendingPathComponent("package.json")
        guard let data = try? Data(contentsOf: packageURL),
              let package = try? JSONDecoder().decode(PackageFile.self, from: data) else {
            return []
        }

        return (package.scripts ?? [:])
            .map { PackageScript(name: $0.key, command: $0.value) }
            .filter { $0.name == "dev" || $0.name == "start" || $0.name.hasPrefix("dev:") || $0.name == "setup" }
            .sorted { lhs, rhs in
                if lhs.developmentPriority != rhs.developmentPriority {
                    return lhs.developmentPriority < rhs.developmentPriority
                }
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }
    }

    private static func loadBranches(at directory: URL, currentBranch: String) -> [GitBranch] {
        let output = gitOutput(["for-each-ref", "--format=%(refname:short)|%(HEAD)", "refs/heads", "refs/remotes/origin"], at: directory)
        return output
            .split(whereSeparator: \.isNewline)
            .compactMap { line -> GitBranch? in
                let values = line.split(separator: "|", maxSplits: 1).map(String.init)
                guard let name = values.first, !name.contains("HEAD") else { return nil }
                let isRemote = name.hasPrefix("origin/")
                return GitBranch(name: name, isRemote: isRemote, isCurrent: name == currentBranch)
            }
            .sorted { lhs, rhs in
                if lhs.isCurrent != rhs.isCurrent { return lhs.isCurrent }
                if lhs.isRemote != rhs.isRemote { return !lhs.isRemote }
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }
    }

    private static func loadGitCommands(at directory: URL) -> [String] {
        gitOutput(["--list-cmds=main,others,alias,nohelpers"], at: directory)
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
            .sorted()
    }

    private static func gitOutput(_ arguments: [String], at directory: URL) -> String {
        CommandRunner.run(.git(arguments: arguments, directory: directory)).output
    }
}
