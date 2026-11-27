import SwiftUI

// STUB: temporary placeholders so the app builds. The Payments owner replaces each type
// with the real screen (camera QR scan, text scan, Vytvořit QR kód, Převod mezi účty) and deletes this file.

enum TextScanMode: String, Identifiable {
    case iban, account, slip
    var id: String { rawValue }
}

struct TextScanResult {
    var account: String
    var amount: Decimal?
    var variableSymbol: String?
}

struct TextScanScreen: View {
    var mode: TextScanMode
    var onResult: (TextScanResult) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        StubScreen(title: "Načíst z fotoaparátu") { dismiss() }
    }
}

struct QRScannerScreen: View {
    var onScan: (SpaydPayment) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        StubScreen(title: "QR kód") { dismiss() }
    }
}

struct CreateQRView: View {
    var body: some View { Text("Vytvořit QR kód").font(.gTitle).foregroundStyle(Color.gTextPrimary) }
}

struct OwnTransferView: View {
    var body: some View { Text("Převod mezi účty").font(.gTitle).foregroundStyle(Color.gTextPrimary) }
}

private struct StubScreen: View {
    var title: String
    var close: () -> Void

    var body: some View {
        VStack(spacing: GSpacing.l) {
            Text(title).font(.gTitle).foregroundStyle(Color.gTextPrimary)
            GPrimaryButton(title: "Zavřít", action: close)
        }
        .padding(GSpacing.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.gBackground)
    }
}
