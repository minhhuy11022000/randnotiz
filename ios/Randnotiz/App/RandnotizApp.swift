import SwiftUI

@main
struct RandnotizApp: App {
    @State private var services = AppServices.mock()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(\.services, services)
        }
    }
}
