import SwiftUI

public struct OpenFileRootView: View {
    @StateObject private var store = ProjectStore()
    @StateObject private var miniProgramWorkspaces = MiniProgramWorkspaceTabs()
    private let preferredWidth: CGFloat?
    private let onDismiss: (() -> Void)?

    public init(preferredWidth: CGFloat? = nil, onDismiss: (() -> Void)? = nil) {
        self.preferredWidth = preferredWidth
        self.onDismiss = onDismiss
    }

    public var body: some View {
        ProjectManagerView(preferredWidth: preferredWidth, onDismiss: onDismiss)
            .environmentObject(store)
            .environmentObject(miniProgramWorkspaces)
            .preferredColorScheme(.dark)
    }
}
