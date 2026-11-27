import SwiftUI

/// Platba byla odeslána.
struct PaymentSuccessView: View {
    @Environment(PaymentFlow.self) private var flow
    @State private var drawn = false
    @State private var popped = false
    @State private var savedTemplate = false
    private let templates = PaymentTemplateStore.shared

    var body: some View {
        let r = flow.receipt
        VStack(spacing: GSpacing.l) {
            Spacer(minLength: GSpacing.xl)
            ZStack {
                Circle().fill(Color.gSuccessWeak).frame(width: 120, height: 120)
                    .scaleEffect(popped ? 1 : 0.6)
                Circle()
                    .trim(from: 0, to: drawn ? 1 : 0)
                    .stroke(Color.gSuccess, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 104, height: 104)
                CheckmarkShape()
                    .trim(from: 0, to: drawn ? 1 : 0)
                    .stroke(Color.gSuccess, style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
                    .frame(width: 46, height: 36)
            }
            .accessibilityHidden(true)

            VStack(spacing: GSpacing.s) {
                Text(title(r)).font(.gTitle).foregroundStyle(Color.gTextPrimary)
                    .multilineTextAlignment(.center)
                if let r {
                    GAmountText(value: r.amount, size: 34)
                    Text(r.recipientName.isEmpty ? r.recipientAccount : r.recipientName)
                        .font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                    Text(r.recipientAccount).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    Text(subtitle(r)).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, GSpacing.xs)
                }
            }
            .padding(.horizontal, GSpacing.xl)
            .opacity(popped ? 1 : 0)
            .offset(y: popped ? 0 : 12)

            Spacer()

            VStack(spacing: GSpacing.m) {
                GPrimaryButton(title: "Hotovo") { flow.close() }
                if let r {
                    ShareLink(item: r.shareText, subject: Text(r.isOwnTransfer ? "Potvrzení o převodu" : "Potvrzení o platbě")) {
                        Label("Sdílet potvrzení", systemImage: "square.and.arrow.up")
                            .font(.gButton).foregroundStyle(Color.gInteractive)
                            .frame(maxWidth: .infinity, minHeight: GSize.buttonLarge)
                            .overlay(Capsule().stroke(Color.gInteractive, lineWidth: 1.5))
                    }
                    .buttonStyle(GPressStyle())
                    if !r.isOwnTransfer {
                        Button { saveTemplate(r) } label: {
                            Label(savedTemplate || flow.draft.saveAsTemplate ? "Uloženo v šablonách" : "Uložit jako šablonu",
                                  systemImage: savedTemplate || flow.draft.saveAsTemplate ? "checkmark" : "star")
                                .font(.gButton)
                                .frame(maxWidth: .infinity, minHeight: GSize.buttonLarge)
                        }
                        .foregroundStyle(Color.gInteractive)
                        .disabled(savedTemplate || flow.draft.saveAsTemplate)
                    }
                }
            }
            .padding(.horizontal, GSpacing.l)
            .padding(.bottom, GSpacing.l)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.gSurface.ignoresSafeArea())
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            withAnimation(.spring(duration: 0.45, bounce: 0.4)) { popped = true }
            withAnimation(.easeOut(duration: 0.6).delay(0.15)) { drawn = true }
        }
    }

    private func title(_ r: PaymentReceipt?) -> String {
        guard let r else { return "Hotovo" }
        if r.isOwnTransfer { return "Převod byl proveden" }
        return "Platba byla odeslána"
    }

    private func subtitle(_ r: PaymentReceipt) -> String {
        if r.isOwnTransfer { return "Peníze jsou už na účtu \(r.recipientName)." }
        if r.isScheduled { return "Peníze odejdou \(r.dueDate.gShort). Platbu najdete v historii účtu \(r.fromAccountName)." }
        if r.instant { return "Okamžitá platba. Peníze budou u příjemce během několika sekund." }
        return "Peníze budou u příjemce nejpozději následující pracovní den."
    }

    private func saveTemplate(_ r: PaymentReceipt) {
        let d = flow.draft
        templates.add(templates.template(from: d, name: d.recipientName))
        withAnimation { savedTemplate = true }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

struct CheckmarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.minX + rect.width * 0.36, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        return p
    }
}
