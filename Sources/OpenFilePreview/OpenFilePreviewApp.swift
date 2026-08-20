import OpenFileApp
import SwiftUI

@main
struct OpenFilePreviewApp: App {
    private let isCompact = CommandLine.arguments.contains("--compact")

    var body: some Scene {
        WindowGroup("Open File") {
            OpenFileRootView(preferredWidth: isCompact ? 600 : 920)
        }
        .defaultSize(width: isCompact ? 600 : 920, height: 610)
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
    }
}
