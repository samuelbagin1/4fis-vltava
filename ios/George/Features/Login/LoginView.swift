import SwiftUI

// STUB: replaced by the feature owner. Keep the type name and init signature.
struct LoginView: View {
    var onUnlock: () -> Void

    var body: some View {
        Button("Přihlásit") { onUnlock() }
    }
}
