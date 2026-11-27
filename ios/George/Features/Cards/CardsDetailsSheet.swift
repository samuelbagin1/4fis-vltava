import SwiftUI

/// "Zobrazit údaje karty": full number, expiry and CVV behind Face ID / PIN, with copy buttons. Hides itself after 60 s.
struct CardsDetailsSheet: View {
    var cardId: String

    @Environment(BankStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var extras = CardsExtras.shared
    @State private var unlocked = false
    @State private var copied: String?
    @State private var left = 60

    var body: some View {
        CardsSheetChrome(title: "Údaje karty") {
            if !unlocked {
                CardsAuthStep(subtitle: "Pro zobrazení údajů karty se ověřte", reason: "Zobrazení údajů karty") {
                    withAnimation(.spring) { unlocked = true }
                }
                .padding(.top, GSpacing.l)
            } else if let card = store.card(cardId) {
                details(card)
            }
        }
    }

    private func details(_ card: PaymentCard) -> some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            CardsCardArt(card: card, status: extras.status(card), oneTime: extras.isOneTime(card),
                         revealedNumber: CardsFormat.fullNumber(card))
                .transition(.scale.combined(with: .opacity))
            VStack(spacing: 0) {
                field("Číslo karty", CardsFormat.fullNumber(card), copy: CardsFormat.fullNumber(card).replacingOccurrences(of: " ", with: ""))
                Divider().overlay(Color.gDivider)
                field("Platnost do", card.expiry, copy: card.expiry)
                Divider().overlay(Color.gDivider)
                field("CVV / CVC", CardsFormat.cvv(card), copy: CardsFormat.cvv(card))
                Divider().overlay(Color.gDivider)
                field("Jméno na kartě", card.holder, copy: card.holder)
            }
            .gCard()
            Label("Údaje se skryjí za \(left) s. Nikomu je neposílejte, banka je po vás nikdy nebude chtít.", systemImage: "eye.slash")
                .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                .contentTransition(.numericText(countsDown: true))
            GSecondaryButton(title: "Skrýt údaje") { dismiss() }
        }
        .overlay(alignment: .bottom) {
            if let copied {
                Text("\(copied) zkopírováno").font(.gCaptionMedium).foregroundStyle(.white)
                    .padding(.horizontal, GSpacing.l).padding(.vertical, GSpacing.m)
                    .background(Color.gNavy, in: Capsule())
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .offset(y: GSpacing.xl)
            }
        }
        .task {
            while left > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }
                withAnimation { left -= 1 }
            }
            dismiss()
        }
    }

    private func field(_ label: String, _ value: String, copy: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                Text(value).font(.inter(17, .semibold)).foregroundStyle(Color.gTextPrimary).monospacedDigit()
            }
            Spacer()
            Button {
                UIPasteboard.general.string = copy
                withAnimation(.spring) { copied = label }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { withAnimation { if copied == label { copied = nil } } }
            } label: {
                Image(systemName: copied == label ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 15, weight: .medium)).foregroundStyle(Color.gInteractive)
                    .frame(width: 36, height: 36).background(Color.gInteractiveWeak, in: Circle())
            }
            .buttonStyle(GPressStyle())
            .accessibilityLabel("Kopírovat \(label)")
        }
        .padding(.vertical, GSpacing.s)
    }
}
