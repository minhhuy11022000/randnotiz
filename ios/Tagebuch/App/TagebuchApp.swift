import SwiftUI

@main
struct TagebuchApp: App {
    @State private var services = AppServices.mock()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(\.services, services)
        }
    }
}
