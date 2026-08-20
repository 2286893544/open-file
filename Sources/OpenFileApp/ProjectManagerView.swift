import AppKit
import SwiftUI

struct ProjectManagerView: View {
    @EnvironmentObject private var store: ProjectStore
    @Environment(\.dismiss) private var dismiss
    let preferredWidth: CGFloat?

    init(preferredWidth: CGFloat? = nil) {
        self.preferredWidth = preferredWidth
    }

    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                header(isCompact: proxy.size.width < 720)
                Divider().opacity(0.45)

                if proxy.size.width >= 720 {
                    HStack(spacing: 0) {
                        projectList
                        Divider().opacity(0.45)
                        sidebar
                            .frame(width: 282)
                    }
                } else {
                    VStack(spacing: 0) {
                        compactEditorBar
                        Divider().opacity(0.45)
                        projectList
                    }
                }
            }
            .overlay(alignment: .bottom) {
                statusToast
            }
        }
        .frame(
            width: preferredWidth
                ?? min(920, max(520, (NSScreen.main?.visibleFrame.width ?? 960) - 40)),
            height: min(610, max(500, (NSScreen.main?.visibleFrame.height ?? 650) - 40))
        )
        .background(.regularMaterial)
        .tint(Color(red: 0.05, green: 0.52, blue: 0.98))
        .task {
            if store.projects.isEmpty, !store.isScanning {
                store.refresh()
            }
        }
    }

    private func header(isCompact: Bool) -> some View {
        HStack(spacing: isCompact ? 10 : 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.accentColor.opacity(0.18))
                Image(systemName: "folder.badge.gearshape")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
            }
            .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 2) {
                Text("Open File")
                    .font(.system(size: 16, weight: .semibold))

                if !isCompact {
                    Text("\(store.projects.count) 个项目")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
            .layoutPriority(1)

            Spacer(minLength: 10)

            searchField(placeholder: isCompact ? "搜索项目" : "搜索项目名称、路径、类型或分支")
                .frame(maxWidth: isCompact ? 240 : 360)

            IconButton(
                systemImage: "arrow.clockwise",
                accessibilityLabel: "重新扫描项目",
                isSpinning: store.isScanning,
                action: store.refresh
            )

            IconButton(
                systemImage: "power",
                accessibilityLabel: "退出 Open File"
            ) {
                NSApplication.shared.terminate(nil)
            }
        }
        .padding(.horizontal, isCompact ? 12 : 16)
        .padding(.vertical, 13)
    }

    private func searchField(placeholder: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)

            TextField(placeholder, text: $store.searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 13))

            if !store.searchText.isEmpty {
                Button {
                    store.searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清空搜索")
            }
        }
        .padding(.horizontal, 11)
        .frame(height: 34)
        .background(Color.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        }
    }

    private var projectList: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(store.searchText.isEmpty ? "全部项目" : "搜索结果")
                    .font(.system(size: 13, weight: .semibold))

                Spacer()

                Text("\(store.filteredProjects.count) 项")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            if store.isScanning, store.projects.isEmpty {
                scanningState
            } else if store.filteredProjects.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(store.filteredProjects) { project in
                            ProjectRow(
                                project: project,
                                editorName: store.selectedEditor?.name ?? "编辑器",
                                onOpen: {
                                    store.open(project) {
                                        dismiss()
                                    }
                                }
                            )
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 14)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var sidebar: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                editorSection
                rootsSection
                summarySection
            }
            .padding(15)
        }
        .background(Color.black.opacity(0.08))
    }

    private var compactEditorBar: some View {
        HStack(spacing: 10) {
            Label("打开方式", systemImage: "app.badge")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)

            Spacer()

            if store.editors.isEmpty {
                Text("未检测到编辑器")
                    .font(.system(size: 12))
                    .foregroundStyle(.orange)
            } else {
                Picker("编辑器", selection: Binding(
                    get: { store.selectedEditorID },
                    set: { newValue in
                        if let editor = store.editors.first(where: { $0.id == newValue }) {
                            store.selectEditor(editor)
                        }
                    }
                )) {
                    ForEach(store.editors) { editor in
                        Text(editor.name).tag(editor.id)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 220)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 48)
        .background(Color.black.opacity(0.08))
    }

    private var editorSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "打开方式", systemImage: "app.badge")

            if store.editors.isEmpty {
                Label("未检测到支持的代码编辑器", systemImage: "exclamationmark.triangle")
                    .font(.system(size: 12))
                    .foregroundStyle(.orange)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
            } else {
                VStack(spacing: 6) {
                    ForEach(store.editors) { editor in
                        EditorOption(
                            editor: editor,
                            isSelected: store.selectedEditorID == editor.id,
                            action: { store.selectEditor(editor) }
                        )
                    }
                }
            }
        }
    }

    private var rootsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionTitle(title: "扫描位置", systemImage: "folder.badge.questionmark")
                Spacer()
                Button(action: chooseRoot) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .bold))
                        .frame(width: 24, height: 24)
                        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 7))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("添加扫描目录")
            }

            VStack(spacing: 6) {
                ForEach(store.rootPaths, id: \.self) { path in
                    RootRow(path: path, onRemove: { store.removeRoot(path) })
                }
            }
        }
    }

    private var summarySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "概览", systemImage: "chart.bar")

            HStack(spacing: 8) {
                SummaryCard(value: "\(store.projects.count)", label: "项目")
                SummaryCard(value: "\(store.editors.count)", label: "编辑器")
                SummaryCard(value: "\(store.rootPaths.count)", label: "目录")
            }
        }
    }

    @ViewBuilder
    private var statusToast: some View {
        if let status = store.statusMessage {
            HStack(spacing: 8) {
                Image(systemName: status.kind.systemImage)
                Text(status.text)
                    .lineLimit(1)
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(status.kind.foregroundColor)
            .padding(.horizontal, 13)
            .frame(height: 36)
            .background(.thickMaterial, in: Capsule())
            .overlay {
                Capsule().stroke(Color.white.opacity(0.12), lineWidth: 1)
            }
            .shadow(color: Color.black.opacity(0.24), radius: 12, y: 5)
            .padding(.bottom, 14)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .task(id: status) {
                try? await Task.sleep(for: .seconds(2.6))
                if store.statusMessage == status {
                    withAnimation(.easeOut(duration: 0.2)) {
                        store.statusMessage = nil
                    }
                }
            }
        }
    }

    private var scanningState: some View {
        VStack(spacing: 12) {
            ProgressView()
                .controlSize(.small)
            Text("正在扫描项目…")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: store.searchText.isEmpty ? "folder.badge.questionmark" : "magnifyingglass")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(.tertiary)

            Text(store.searchText.isEmpty ? "还没有发现项目" : "没有匹配的项目")
                .font(.system(size: 14, weight: .semibold))

            Text(store.searchText.isEmpty ? "添加一个包含代码项目的目录后重新扫描" : "换个关键词，或按名称、路径、类型和分支搜索")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)

            if store.searchText.isEmpty {
                Button("添加扫描目录", action: chooseRoot)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(30)
    }

    private func chooseRoot() {
        let panel = NSOpenPanel()
        panel.title = "选择项目扫描目录"
        panel.prompt = "添加目录"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false

        if panel.runModal() == .OK, let url = panel.url {
            store.addRoot(url)
        }
    }
}

private struct ProjectRow: View {
    let project: Project
    let editorName: String
    let onOpen: () -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(project.kind.tint.opacity(0.14))
                Image(systemName: project.kind.systemImage)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(project.kind.tint)
            }
            .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 7) {
                    Text(project.name)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)

                    Text(project.kind.rawValue)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(project.kind.tint)
                        .padding(.horizontal, 6)
                        .frame(height: 18)
                        .background(project.kind.tint.opacity(0.1), in: Capsule())

                    if let branch = project.gitBranch {
                        Label(branch, systemImage: "arrow.triangle.branch")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                }

                Text(project.path.abbreviatingHomeDirectory)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 8)

            Text(project.lastModified, format: .relative(presentation: .named))
                .font(.system(size: 10.5))
                .foregroundStyle(.tertiary)
                .frame(width: 72, alignment: .trailing)

            Button(action: onOpen) {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.up.forward.app")
                    Text("打开")
                }
                .font(.system(size: 11, weight: .semibold))
                .padding(.horizontal, 10)
                .frame(height: 30)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .help("用 \(editorName) 打开")
        }
        .padding(.horizontal, 11)
        .frame(minHeight: 64)
        .background(
            Color.white.opacity(isHovered ? 0.085 : 0.045),
            in: RoundedRectangle(cornerRadius: 11, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(Color.white.opacity(isHovered ? 0.13 : 0.065), lineWidth: 1)
        }
        .contentShape(Rectangle())
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.16)) {
                isHovered = hovering
            }
        }
        .onTapGesture(count: 2, perform: onOpen)
    }
}

private struct EditorOption: View {
    let editor: CodeEditor
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: editor.systemImage)
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 26, height: 26)
                    .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 7))

                Text(editor.name)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)

                Spacer()

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary.opacity(0.55))
            }
            .padding(.horizontal, 9)
            .frame(height: 39)
            .background(
                isSelected ? Color.accentColor.opacity(0.12) : Color.white.opacity(0.035),
                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(isSelected ? Color.accentColor.opacity(0.35) : Color.white.opacity(0.055), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
    }
}

private struct RootRow: View {
    let path: String
    let onRemove: () -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "folder")
                .foregroundStyle(.secondary)

            Text(path.abbreviatingHomeDirectory)
                .font(.system(size: 10.5, weight: .medium))
                .lineLimit(1)
                .truncationMode(.middle)

            Spacer(minLength: 4)

            if isHovered {
                Button(action: onRemove) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("移除 \(path)")
            }
        }
        .padding(.horizontal, 9)
        .frame(height: 34)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 8))
        .onHover { isHovered = $0 }
    }
}

private struct SummaryCard: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
            Text(label)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 54)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 9))
    }
}

private struct SectionTitle: View {
    let title: String
    let systemImage: String

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
    }
}

private struct IconButton: View {
    let systemImage: String
    let accessibilityLabel: String
    var isSpinning = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .semibold))
                .rotationEffect(isSpinning ? .degrees(360) : .zero)
                .animation(isSpinning ? .linear(duration: 0.9).repeatForever(autoreverses: false) : .default, value: isSpinning)
                .frame(width: 32, height: 32)
                .background(Color.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }
}

private extension String {
    var abbreviatingHomeDirectory: String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        guard hasPrefix(home) else { return self }
        return "~" + dropFirst(home.count)
    }
}

private extension ProjectKind {
    var tint: Color {
        switch self {
        case .swift, .xcode:
            return .orange
        case .node:
            return .green
        case .rust:
            return .brown
        case .go:
            return .cyan
        case .python:
            return .yellow
        case .java:
            return .red
        case .ruby:
            return .pink
        case .php, .dotnet:
            return .purple
        case .git:
            return Color(red: 0.95, green: 0.35, blue: 0.22)
        case .generic:
            return .blue
        }
    }
}

private extension StatusMessage.Kind {
    var systemImage: String {
        switch self {
        case .success:
            return "checkmark.circle.fill"
        case .warning:
            return "exclamationmark.triangle.fill"
        case .info:
            return "info.circle.fill"
        }
    }

    var foregroundColor: Color {
        switch self {
        case .success:
            return .green
        case .warning:
            return .orange
        case .info:
            return .primary
        }
    }
}
