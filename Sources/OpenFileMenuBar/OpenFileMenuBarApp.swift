import OpenFileApp
import SwiftUI

@main
struct OpenFileMenuBarApp: App {
    var body: some Scene {
        MenuBarExtra {
            OpenFileRootView()
        } label: {
            Label("Open File", systemImage: "folder.badge.gearshape")
        }
        .menuBarExtraStyle(.window)
    }
}
