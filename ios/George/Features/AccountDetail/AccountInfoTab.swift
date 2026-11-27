import SwiftUI

/// "Info" tab: account facts, each one copyable.
struct AccountInfoTab: View {
    var account: Account
    @Binding var toast: String?

    var body: some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            GSectionHeader(title: "Identifikace účtu")
            AccountCardList {
                let ids = identification
                ForEach(Array(ids.enumerated()), id: \.offset) { index, item in
                    copyRow(item.0, item.1)
                    if index < ids.count - 1 { Divider().overlay(Color.gDivider) }
                }
            }
            GSectionHeader(title: "O produktu")
            AccountCardList {
                let facts = product
                ForEach(Array(facts.enumerated()), id: \.offset) { index, item in
                    copyRow(item.0, item.1)
                    if index < facts.count - 1 { Divider().overlay(Color.gDivider) }
                }
            }
            if account.hasIBAN {
                ShareLink(item: "\(account.owner)\nČíslo účtu: \(account.number)\nIBAN: \(account.iban)\nBIC: \(account.bic)") {
                    Label("Sdílet údaje o účtu", systemImage: "square.and.arrow.up")
                        .font(.gButton)
                        .foregroundStyle(Color.gInteractive)
                        .frame(maxWidth: .infinity, minHeight: GSize.buttonLarge)
                        .background(Color.gInteractiveWeak, in: Capsule())
                }
                .buttonStyle(GPressStyle())
            }
        }
    }

    private var identification: [(String, String)] {
        var rows: [(String, String)] = [("Číslo účtu", account.number)]
        if account.hasIBAN {
            rows.append(("IBAN", account.iban))
            rows.append(("BIC / SWIFT", account.bic))
        }
        rows.append(("Majitel účtu", account.owner))
        return rows
    }

    private var product: [(String, String)] {
        [("Produkt", account.product),
         ("Typ", account.kindTitle),
         ("Měna", account.currency),
         ("Datum založení", account.openedDate.gShort),
         ("Úroková sazba", account.interestRate)]
    }

    private func copyRow(_ label: String, _ value: String) -> some View {
        Button {
            UIPasteboard.general.string = value
            toast = "\(label) zkopírováno"
        } label: {
            HStack(alignment: .center, spacing: GSpacing.m) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(label).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    Text(value).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary).textSelection(.enabled)
                }
                Spacer()
                Image(systemName: "doc.on.doc").font(.system(size: 15)).foregroundStyle(Color.gInteractive)
            }
            .padding(.vertical, GSpacing.m)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Zkopíruje hodnotu")
    }
}

// MARK: QR payment request (SPAYD)

struct AccountQRSheet: View {
    var account: Account
    @Environment(\.dismiss) private var dismiss
    @State private var amountText = ""
    @State private var vs = ""
    @State private var message = ""
    @FocusState private var focused: Bool

    private var amount: Decimal? { FormAmount.parse(amountText) }
    private var amountInvalid: Bool { !amountText.isEmpty && amount == nil }
    private var payload: String {
        SpaydQR.payload(iban: account.ibanCompact, amount: amount, currency: account.currency, variableSymbol: vs, message: message)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: GSpacing.l) {
                    VStack(spacing: GSpacing.m) {
                        if let image = SpaydQR.image(for: payload) {
                            Image(uiImage: image)
                                .interpolation(.none)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 220, height: 220)
                                .accessibilityLabel("QR platba")
                        }
                        Text(account.name).font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                        Text(account.number).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        if let amount, amount > 0 {
                            GAmountText(value: amount, currency: account.currency, size: 24)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .gCard(padding: GSpacing.xl)

                    VStack(alignment: .leading, spacing: GSpacing.m) {
                        field("Částka", text: $amountText, prompt: "Nepovinné", keyboard: .decimalPad, suffix: "Kč")
                        if amountInvalid { Text("Zadejte částku číslem").font(.gCaption).foregroundStyle(Color.gError) }
                        field("Variabilní symbol", text: $vs, prompt: "Nepovinné", keyboard: .numberPad)
                        field("Zpráva pro příjemce", text: $message, prompt: "Např. Obědy", keyboard: .default)
                    }
                    .gCard()

                    Text("Kdo QR kód naskenuje ve svém bankovnictví, má platbu hned vyplněnou.")
                        .font(.gCaption).foregroundStyle(Color.gTextSecondary).multilineTextAlignment(.center)

                    if let image = SpaydQR.image(for: payload) {
                        ShareLink(item: Image(uiImage: image), preview: SharePreview("QR platba", image: Image(uiImage: image))) {
                            Label("Sdílet QR kód", systemImage: "square.and.arrow.up")
                                .font(.gButton).foregroundStyle(.white)
                                .frame(maxWidth: .infinity, minHeight: GSize.buttonLarge)
                                .background(Color.gInteractive, in: Capsule())
                        }
                        .buttonStyle(GPressStyle())
                    }
                }
                .padding(GSpacing.l)
            }
            .background(Color.gBackground)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("QR platba")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zavřít") { dismiss() } }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Hotovo") { focused = false }
                }
            }
        }
    }

    private func field(_ label: String, text: Binding<String>, prompt: String, keyboard: UIKeyboardType, suffix: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: GSpacing.xs) {
            Text(label).font(.gCaption).foregroundStyle(Color.gTextSecondary)
            HStack {
                TextField(prompt, text: text)
                    .font(.gBody)
                    .keyboardType(keyboard)
                    .focused($focused)
                if let suffix { Text(suffix).font(.gBody).foregroundStyle(Color.gTextSecondary) }
            }
            .padding(.horizontal, GSpacing.m)
            .frame(height: 44)
            .background(Color.gBackground, in: RoundedRectangle(cornerRadius: GRadius.medium, style: .continuous))
        }
    }
}
