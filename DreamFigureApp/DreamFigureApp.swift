import SwiftUI

@main
struct DreamFigureApp: App {
    @StateObject private var chatManager = ChatManager()
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(chatManager)
                .frame(minWidth: 800, minHeight: 600)
        }
    }
}
