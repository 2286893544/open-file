import SwiftUI

public struct OpenFileRootView: View {
    @StateObject private var store = ProjectStore()
    private let preferredWidth: CGFloat?

    public init(preferredWidth: CGFloat? = nil) {
        self.preferredWidth = preferredWidth
    }

    public var body: some View {
        ProjectManagerView(preferredWidth: preferredWidth)
            .environmentObject(store)
            .preferredColorScheme(.dark)
    }
}
