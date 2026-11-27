import SwiftUI

// Small building blocks shared by the payment screens.

/// White card with an optional section title.
struct PayCard<Content: View>: View {
    var title: String? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: GSpacing.m) {
            if let title {
                Text(title).font(.gSection).foregroundStyle(Color.gTextPrimary)
            }
            content()
        }
        .gCard()
    }
}

/// Labeled input with a rounded field and an error or hint line below.
struct PayField<Content: View>: View {
    var label: String
    var error: String? = nil
    var hint: String? = nil
    var counter: String? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                Spacer()
                if let counter { Text(counter).font(.gSmall).foregroundStyle(Color.gTextSecondary) }
            }
            content()
                .font(.gBody)
                .foregroundStyle(Color.gTextPrimary)
                .padding(.horizontal, GSpacing.m)
                .frame(minHeight: 46)
                .background(Color.gBackground.opacity(0.55), in: RoundedRectangle(cornerRadius: GRadius.large, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: GRadius.large, style: .continuous)
                        .stroke(error == nil ? Color.gDivider : Color.gError, lineWidth: error == nil ? 1 : 1.5)
                )
            if let error, !error.isEmpty {
                Label(error, systemImage: "exclamationmark.circle.fill")
                    .font(.gSmall).foregroundStyle(Color.gError)
                    .transition(.opacity)
            } else if let hint {
                Text(hint).font(.gSmall).foregroundStyle(Color.gTextSecondary)
            }
        }
        .animation(.easeOut(duration: 0.15), value: error)
    }
}

/// One account line: tinted icon, name, number, balance.
struct PayAccountRow: View {
    var account: Account
    var showsBalance = true

    var body: some View {
        HStack(spacing: GSpacing.m) {
            GIconCircle(icon: Self.icon(account.kind), accent: .gAccent(account.accent))
            VStack(alignment: .leading, spacing: 2) {
                Text(account.name).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary).lineLimit(1)
                Text(account.number).font(.gCaption).foregroundStyle(Color.gTextSecondary).lineLimit(1)
            }
            Spacer(minLength: GSpacing.s)
            if showsBalance {
                GAmountText(value: account.balance, currency: account.currency, size: 16)
            }
        }
    }

    static func icon(_ kind: Account.Kind) -> String {
        switch kind {
        case .current: return "creditcard.fill"
        case .savings: return "banknote.fill"
        case .credit: return "creditcard.and.123"
        case .pension: return "leaf.fill"
        case .investment: return "chart.line.uptrend.xyaxis"
        }
    }
}

/// Tappable account picker (Menu) used for Z účtu / Na účet.
struct PayAccountPicker: View {
    var label: String
    var accounts: [Account]
    @Binding var selection: String

    var body: some View {
        VStack(alignment: .leading, spacing: GSpacing.s) {
            Text(label).font(.gCaption).foregroundStyle(Color.gTextSecondary)
            Menu {
                ForEach(accounts) { acc in
                    Button {
                        selection = acc.id
                    } label: {
                        if acc.id == selection {
                            Label("\(acc.name) · \(Money.format(acc.balance, currency: acc.currency))", systemImage: "checkmark")
                        } else {
                            Text("\(acc.name) · \(Money.format(acc.balance, currency: acc.currency))")
                        }
                    }
                }
            } label: {
                HStack(spacing: GSpacing.s) {
                    if let acc = accounts.first(where: { $0.id == selection }) {
                        PayAccountRow(account: acc)
                    } else {
                        Text("Vyberte účet").font(.gBody).foregroundStyle(Color.gTextSecondary)
                        Spacer()
                    }
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.gInteractive)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}

/// Big centered amount entry with "Kč".
struct PayAmountField: View {
    @Binding var text: String
    var error: String? = nil
    var focus: FocusState<Bool>.Binding

    var body: some View {
        VStack(spacing: GSpacing.s) {
            HStack(alignment: .firstTextBaseline, spacing: GSpacing.s) {
                TextField("0", text: $text)
                    .keyboardType(.decimalPad)
                    .font(.inter(44, .semibold))
                    .foregroundStyle(error == nil ? Color.gTextPrimary : Color.gError)
                    .multilineTextAlignment(.trailing)
                    .fixedSize()
                    .focused(focus)
                    .onChange(of: text) { _, new in
                        let s = AmountInput.sanitize(new)
                        if s != new { text = s }
                    }
                    .accessibilityLabel("Částka")
                Text("Kč").font(.inter(30, .semibold)).foregroundStyle(Color.gTextSecondary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .onTapGesture { focus.wrappedValue = true }
            if let error {
                Label(error, systemImage: "exclamationmark.circle.fill")
                    .font(.gSmall).foregroundStyle(Color.gError)
            }
        }
        .padding(.vertical, GSpacing.s)
    }
}

/// Summary line used on Shrnutí and success screens.
struct PaySummaryRow: View {
    var label: String
    var value: String
    var emphasized = false

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(.gCaption).foregroundStyle(Color.gTextSecondary)
            Spacer(minLength: GSpacing.l)
            Text(value)
                .font(emphasized ? .gBodyMedium : .gCallout)
                .foregroundStyle(emphasized ? Color.gSuccess : Color.gTextPrimary)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 6)
    }
}

/// Initials avatar for people (no photos).
struct PayInitialsAvatar: View {
    var name: String
    var size: CGFloat = 44

    var body: some View {
        let initials = name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined()
        Text(initials.isEmpty ? "?" : initials.uppercased())
            .font(.inter(size * 0.36, .semibold))
            .foregroundStyle(Color.gInteractive)
            .frame(width: size, height: size)
            .background(Color.gInteractiveWeak, in: Circle())
    }
}

extension View {
    /// Grey George background for sheet screens.
    func payBackground() -> some View {
        background(Color.gBackground.ignoresSafeArea())
    }
}
