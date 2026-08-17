import SwiftUI

@main
struct DreamFigureApp: App {
    @StateObject private var manager = ChatManager()

    var body: some Scene {
        WindowGroup {
            ContentView(manager: manager)
                .frame(minWidth: 920, minHeight: 660)
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            SidebarCommands()
        }
    }
}
