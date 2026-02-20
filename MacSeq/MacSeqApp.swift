import SwiftUI

@main
struct MacSeqApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .commands {
            // No "New" command — this is a player, not a document editor
            CommandGroup(replacing: .newItem) {}
        }
    }
}
