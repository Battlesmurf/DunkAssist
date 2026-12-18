import SwiftUI

@main
struct DunkAssistApp: App {
    var body: some Scene {
        WindowGroup("DunkAssist") {
            ContentView()
                .frame(minWidth: 1280, minHeight: 760)
        }
        .windowResizability(.contentMinSize)
    }
}
