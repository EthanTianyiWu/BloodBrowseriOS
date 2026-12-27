import SwiftUI

@main
struct BloodBrowserIOSApp: App {
    @StateObject private var store = IOSBrowserStore()

    var body: some Scene {
        WindowGroup {
            IOSContentView()
                .environmentObject(store)
        }
    }
}
