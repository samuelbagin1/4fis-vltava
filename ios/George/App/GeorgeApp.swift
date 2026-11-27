import SwiftUI

@main
struct GeorgeApp: App {
    @State private var store = BankStore()
    @State private var router = Router()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(router)
                .tint(.gInteractive)
        }
    }
}
