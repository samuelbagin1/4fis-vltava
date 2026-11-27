import SwiftUI

/// PIN or Face ID step before an assistant payment is sent. Reuses the George card PIN pad.
struct AssistantPinSheet: View {
    var confirmation: AssistantConfirmation
    var onSuccess: () -> Void

    var body: some View {
        CardsSheetChrome(title: "Potvrzení platby") {
            VStack(spacing: GSpacing.xl) {
                if let amount = confirmation.amount {
                    VStack(spacing: GSpacing.xs) {
                        GAmountText(value: amount, size: 30)
                        if let recipient = confirmation.rows.first {
                            Text("\(recipient.label): \(recipient.value)")
                                .font(.gCaption)
                                .foregroundStyle(Color.gTextSecondary)
                        }
                    }
                    .padding(.top, GSpacing.l)
                }
                CardsAuthStep(title: "Potvrďte platbu", subtitle: "Zadejte PIN k aplikaci George",
                              reason: "Potvrzení platby", onSuccess: onSuccess)
            }
            .frame(maxWidth: .infinity)
        }
        .presentationDetents([.large])
    }
}
