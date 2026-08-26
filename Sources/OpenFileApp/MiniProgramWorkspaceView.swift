import AppKit
import SwiftUI

struct MiniProgramWorkspaceView: View {
    @ObservedObject var workspace: MiniProgramWorkspace
    let isCompact: Bool
    let onClose: () -> Void
    let onBranchSwitched: () -> Void
    @State private var copiedLogs = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

            if workspace.selectedProject == nil {
                selectionHint
            } else if let profile = workspace.profile {
                workflow(profile)
            } else {
                loadingState
            }
        }
        .padding(isCompact ? 16 : 15)
    }

    private var header: some View {
        HStack(spacing: 9) {
            Image(systemName: "hammer.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.accentColor)
                .frame(width: 30, height: 30)
                .background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 9, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text("小程序开发工作台")
                    .font(.system(size: 14, weight: .semibold))
                Text(workspace.selectedProject?.name ?? "选择项目后开始")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            if workspace.selectedProject != nil {
                Button(action: onClose) {
                    Image(systemName: isCompact ? "chevron.left" : "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .frame(width: 28, height: 28)
                        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isCompact ? "返回项目列表" : "关闭开发工作台")
            }
        }
    }

    private var selectionHint: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("选择一个项目")
                .font(.system(size: 13, weight: .semibold))
            Text("自动识别 Git 和可用开发脚本，并在这里完成分支、终端命令与服务控制。")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(13)
        .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    private var loadingState: some View {
        VStack(spacing: 10) {
            ProgressView()
                .controlSize(.small)
            Text("正在读取项目配置和 Git 状态…")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 170)
    }

    @ViewBuilder
    private func workflow(_ profile: MiniProgramProjectProfile) -> some View {
        statusCard(profile)
        branchSection(profile)
        runSection(profile)
        quickActions
        terminalSection
        logSection
    }

    private func statusCard(_ profile: MiniProgramProjectProfile) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                Image(systemName: workspace.phase.systemImage)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(workspace.phase.tint)
                Text(workspace.phase.title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(workspace.phase.tint)
                Spacer()
                Button(action: workspace.refresh) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 10, weight: .semibold))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("刷新项目开发状态")
            }

            HStack(spacing: 7) {
                StatusTag(text: profile.packageManager?.displayName ?? "未识别包管理器", tint: profile.packageManager == nil ? .orange : .blue)
                StatusTag(text: profile.isMiniProgram ? "Taro 小程序" : "Node 项目", tint: profile.isMiniProgram ? .green : .secondary)
                StatusTag(text: profile.gitState.label, tint: profile.gitState.hasConflicts ? .red : (profile.gitState.hasChanges ? .orange : .secondary))
            }

            if case let .failed(message) = workspace.phase {
                Text(message)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(workspace.phase.tint.opacity(0.22), lineWidth: 1)
        }
    }

    private func branchSection(_ profile: MiniProgramProjectProfile) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            sectionTitle("分支切换", systemImage: "arrow.triangle.branch")

            if profile.branches.isEmpty {
                Text("当前目录不是可用 Git 仓库，或尚未发现分支。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            } else {
                TextField("输入或搜索已有分支", text: $workspace.selectedBranchName)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11.5))

                let suggestions = workspace.branches(matching: workspace.selectedBranchName)
                if !suggestions.isEmpty {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 2) {
                            ForEach(suggestions) { branch in
                                Button {
                                    workspace.selectedBranchName = branch.displayName
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: branch.isRemote ? "icloud" : "arrow.triangle.branch")
                                            .font(.system(size: 9))
                                            .foregroundStyle(branch.isRemote ? .secondary : Color.accentColor)
                                        Text(branch.displayName)
                                            .font(.system(size: 10.5, weight: branch.isCurrent ? .semibold : .regular))
                                            .lineLimit(1)
                                        Spacer(minLength: 0)
                                        if branch.isCurrent {
                                            Text("当前")
                                                .font(.system(size: 9, weight: .medium))
                                                .foregroundStyle(Color.accentColor)
                                        } else if branch.isRemote {
                                            Text("远端")
                                                .font(.system(size: 9))
                                                .foregroundStyle(.tertiary)
                                        }
                                    }
                                    .padding(.horizontal, 8)
                                    .frame(height: 24)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .frame(maxHeight: 92)
                    .background(Color.black.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }

                Text("可直接输入已存在的本地或远端分支；仅切换，不会创建分支。")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)

                HStack(spacing: 8) {
                    Text("当前：\(profile.currentBranch ?? "未处于本地分支")")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Spacer()

                    Button("切换") {
                        workspace.switchToSelectedBranch(onSuccess: onBranchSwitched)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(workspace.selectedBranchName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || workspace.selectedBranchName == profile.currentBranch || workspace.phase.isBusy)
                }

                if profile.gitState.hasChanges || profile.gitState.hasConflicts {
                    Label("切换前会保护未提交改动和冲突，不会强制覆盖。", systemImage: "shield.lefthalf.filled")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .sectionCard()
    }

    private var terminalSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            sectionTitle("终端命令", systemImage: "terminal")

            HStack(spacing: 8) {
                ZStack(alignment: .leading) {
                    HStack(spacing: 0) {
                        Text(workspace.terminalCommand)
                            .foregroundStyle(.clear)
                        Text(workspace.terminalInlineCompletion)
                            .foregroundStyle(.tertiary)
                        Spacer(minLength: 0)
                    }
                    .font(.system(size: 11, design: .monospaced))
                    .padding(.horizontal, 9)
                    .allowsHitTesting(false)

                    TerminalCommandInput(
                        text: $workspace.terminalCommand,
                        placeholder: "输入命令，例如 git status",
                        onSubmit: workspace.runTerminalCommand,
                        onAcceptCompletion: workspace.acceptTerminalInlineCompletion
                    )
                    .padding(.horizontal, 9)
                }
                .frame(height: 27)
                .background(Color.black.opacity(0.14), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(Color.accentColor.opacity(0.48), lineWidth: 1)
                }

                Button("运行") {
                    workspace.runTerminalCommand()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(workspace.terminalCommand.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || workspace.phase.isBusy)
            }

            if let preview = workspace.terminalExecutionPreview {
                Text(preview)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(workspace.terminalCommand.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Color.secondary : Color.cyan)
                    .lineLimit(2)
                    .textSelection(.enabled)
                    .padding(.horizontal, 2)
            }

            if !workspace.terminalSuggestions.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    Text(workspace.terminalCommand.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "常用命令（点击填入）" : "你可能要输入（点击补全）")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(workspace.terminalSuggestions) { suggestion in
                                Button {
                                    workspace.terminalCommand = suggestion.command
                                } label: {
                                    Text(suggestion.command)
                                        .font(.system(size: 10, design: .monospaced))
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                            }
                        }
                        .padding(.horizontal, 3)
                        .padding(.vertical, 1)
                    }
                }
            }

            Text("按 Tab 接受灰色补全；点击建议或按 Tab 都不会执行，按回车或点击“运行”才会执行。")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .sectionCard()
    }

    private func runSection(_ profile: MiniProgramProjectProfile) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            sectionTitle("启动与中断", systemImage: "play.circle")

            if profile.scripts.isEmpty {
                Text("未发现 dev、start 或 setup 脚本。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            } else {
                Picker("开发脚本", selection: $workspace.selectedScriptName) {
                    ForEach(profile.scripts) { script in
                        Text(script.name).tag(script.name)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)

                if let script = workspace.selectedScript {
                    Text(script.command)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.tertiary)
                        .lineLimit(2)
                }

                HStack(spacing: 8) {
                    Button {
                        workspace.startDevelopmentServer()
                    } label: {
                        Label("新开服务", systemImage: "plus.circle.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(workspace.phase.isBusy)

                    Text("可重复点击以并行启动")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }

                if !workspace.developmentServices.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("运行中的服务（\(workspace.developmentServices.count)）")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.secondary)

                        ForEach(workspace.developmentServices) { service in
                            HStack(spacing: 7) {
                                Circle()
                                    .fill(.green)
                                    .frame(width: 6, height: 6)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(service.scriptName)
                                        .font(.system(size: 11, weight: .semibold))
                                    Text(service.command)
                                        .font(.system(size: 9.5, design: .monospaced))
                                        .foregroundStyle(.tertiary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 4)
                                Button("中断") {
                                    workspace.interruptDevelopmentServer(service)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                                Button("终止") {
                                    workspace.interruptDevelopmentServer(service, force: true)
                                }
                                .buttonStyle(.borderless)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.orange)
                            }
                            .padding(.vertical, 3)
                        }
                    }
                    .padding(.top, 2)

                    Text("若同一脚本占用固定端口，请为后续实例传入不同端口，否则该实例会自行退出并在日志中显示原因。")
                        .font(.system(size: 10))
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .sectionCard()
    }

    private var quickActions: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle("快捷操作", systemImage: "square.grid.2x2")

            CompactAction(title: "用微信开发者工具打开", image: "message") {
                workspace.openWeChatDevTools()
            }

            Text("会将当前项目目录交给已安装的微信开发者工具；不会安装依赖或启动开发服务。")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .sectionCard()
    }

    private var logSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                sectionTitle("运行日志", systemImage: "terminal")
                Spacer()
                Button {
                    guard workspace.copyLogsToClipboard() else { return }
                    copiedLogs = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        copiedLogs = false
                    }
                } label: {
                    Label(copiedLogs ? "已复制" : "复制日志", systemImage: copiedLogs ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 10, weight: .semibold))
                }
                .buttonStyle(.borderless)
                .disabled(workspace.logs.isEmpty)
                Button("清空") {
                    workspace.clearLogs()
                }
                .buttonStyle(.borderless)
                .font(.system(size: 10, weight: .semibold))
                .disabled(workspace.logs.isEmpty)
                Text("\(workspace.logs.count) 行")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }

            if workspace.logs.isEmpty {
                Text("操作输出会显示在这里。")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        ForEach(workspace.logs) { log in
                            Text(log.text)
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundStyle(log.kind.tint)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
                        }
                    }
                }
                .frame(minHeight: 70, maxHeight: isCompact ? 150 : 126)
            }
        }
        .sectionCard()
    }

    private func sectionTitle(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(.secondary)
    }
}

private struct StatusTag: View {
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .font(.system(size: 9.5, weight: .semibold))
            .foregroundStyle(tint)
            .lineLimit(1)
            .padding(.horizontal, 7)
            .frame(height: 20)
            .background(tint.opacity(0.12), in: Capsule())
    }
}

private struct CompactAction: View {
    let title: String
    let image: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: image)
                    .font(.system(size: 13, weight: .semibold))
                Text(title)
                    .font(.system(size: 10.5, weight: .medium))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct TerminalCommandInput: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let onSubmit: () -> Void
    let onAcceptCompletion: () -> Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text, onSubmit: onSubmit, onAcceptCompletion: onAcceptCompletion)
    }

    func makeNSView(context: Context) -> CompletionTextField {
        let textField = CompletionTextField()
        textField.delegate = context.coordinator
        textField.stringValue = text
        textField.placeholderString = placeholder
        textField.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        textField.textColor = .labelColor
        textField.isBezeled = false
        textField.drawsBackground = false
        textField.focusRingType = .none
        textField.lineBreakMode = .byTruncatingTail
        textField.onTab = onAcceptCompletion
        return textField
    }

    func updateNSView(_ textField: CompletionTextField, context: Context) {
        if textField.stringValue != text {
            textField.stringValue = text
        }
        textField.placeholderString = placeholder
        textField.onTab = onAcceptCompletion
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        @Binding private var text: String
        private let onSubmit: () -> Void
        private let onAcceptCompletion: () -> Bool

        init(text: Binding<String>, onSubmit: @escaping () -> Void, onAcceptCompletion: @escaping () -> Bool) {
            _text = text
            self.onSubmit = onSubmit
            self.onAcceptCompletion = onAcceptCompletion
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            text = field.stringValue
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSResponder.insertTab(_:)), onAcceptCompletion() {
                return true
            }
            if commandSelector == #selector(NSResponder.insertNewline(_:)) {
                onSubmit()
                return true
            }
            return false
        }
    }

    final class CompletionTextField: NSTextField {
        var onTab: (() -> Bool)?

        override func keyDown(with event: NSEvent) {
            if event.keyCode == 48, onTab?() == true {
                return
            }
            super.keyDown(with: event)
        }
    }
}

private extension WorkspacePhase {
    var tint: Color {
        switch self {
        case .idle, .ready:
            return .secondary
        case .inspecting, .switchingBranch, .runningCommand, .startingServer, .stoppingServer:
            return .blue
        case .runningServer:
            return .green
        case .failed:
            return .orange
        }
    }

    var isBusy: Bool {
        switch self {
        case .inspecting, .switchingBranch, .runningCommand, .startingServer, .stoppingServer:
            return true
        default:
            return false
        }
    }
}

private extension WorkflowLog.Kind {
    var tint: Color {
        switch self {
        case .command: return .cyan
        case .output: return .secondary
        case .success: return .green
        case .warning: return .orange
        }
    }
}

private extension View {
    func sectionCard() -> some View {
        padding(11)
            .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(Color.white.opacity(0.055), lineWidth: 1)
            }
    }
}
