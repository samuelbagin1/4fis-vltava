import SwiftUI
import EventKit
import EventKitUI

// Building blocks for the Kontakty screens. Prefixed so they never clash with other tabs.

/// White George card with rows stacked tightly.
struct KontaktyCard<Content: View>: View {
    var padding: CGFloat = GSpacing.l
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .padding(.horizontal, padding)
            .padding(.vertical, padding == 0 ? 0 : GSpacing.xs)
            .gCard(padding: 0)
    }
}

struct KontaktyDivider: View {
    var body: some View { Divider().overlay(Color.gDivider) }
}

/// Initials on a colored circle. Photo placeholder, no real photos.
struct KontaktyAvatar: View {
    var initials: String
    var accent: Color = .gIndigo
    var size: CGFloat = GSize.avatar
    var online = false

    var body: some View {
        Text(initials)
            .font(.inter(size * 0.38, .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(accent.gradient, in: Circle())
            .overlay(alignment: .bottomTrailing) {
                if online {
                    Circle().fill(Color.gSuccess)
                        .frame(width: size * 0.26, height: size * 0.26)
                        .overlay(Circle().stroke(Color.gSurface, lineWidth: 2))
                }
            }
            .accessibilityHidden(true)
    }
}

/// Red count bubble for unread messages.
struct KontaktyUnreadBadge: View {
    var count: Int
    var body: some View {
        Text("\(count)")
            .font(.gSmall)
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .frame(minWidth: 22, minHeight: 22)
            .background(Color.gError, in: Capsule())
            .accessibilityLabel("\(count) nepřečtené")
    }
}

/// Sheet scaffold for multi-step flows: grey background, inline title, close button, pinned footer.
struct KontaktySheet<Content: View, Footer: View>: View {
    var title: String
    var step: String? = nil
    var onBack: (() -> Void)? = nil
    @ViewBuilder var content: () -> Content
    @ViewBuilder var footer: () -> Footer
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: GSpacing.l) {
                    if let step {
                        Text(step).font(.gSmall).foregroundStyle(Color.gTextSecondary).textCase(.uppercase)
                    }
                    content()
                }
                .padding(GSpacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.gBackground.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                footer()
                    .padding(.horizontal, GSpacing.l)
                    .padding(.vertical, GSpacing.s)
                    .background(Color.gBackground.opacity(0.96))
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let onBack {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { onBack() } label: { Image(systemName: "chevron.left") }
                            .accessibilityLabel("Zpět")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Zavřít") { dismiss() }
                }
            }
        }
    }
}

/// Big option card with a radio mark (topics, meeting form, branch).
struct KontaktyOptionRow: View {
    var title: String
    var subtitle: String? = nil
    var trailing: String? = nil
    var icon: String? = nil
    var accent: Color = .gInteractive
    var selected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: GSpacing.m) {
                if let icon { GIconCircle(icon: icon, accent: accent, size: 44) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                    if let subtitle {
                        Text(subtitle).font(.gCaption).foregroundStyle(Color.gTextSecondary)
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: GSpacing.s)
                if let trailing {
                    Text(trailing).font(.gCaptionMedium).foregroundStyle(Color.gTextSecondary)
                }
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(selected ? Color.gInteractive : Color.gBorder)
            }
            .padding(GSpacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.gSurface, in: RoundedRectangle(cornerRadius: GRadius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: GRadius.card, style: .continuous)
                    .stroke(selected ? Color.gInteractive : Color.clear, lineWidth: 1.5)
            )
            .gCardShadow()
            .contentShape(Rectangle())
        }
        .buttonStyle(GPressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Selectable chip (filters).
struct KontaktyChip: View {
    var title: String
    var icon: String? = nil
    var selected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).font(.system(size: 13, weight: .semibold)) }
                Text(title).font(.gCaptionMedium)
            }
            .foregroundStyle(selected ? Color.white : Color.gInteractive)
            .padding(.horizontal, GSpacing.m + 2)
            .frame(height: GSize.button)
            .background(selected ? Color.gInteractive : Color.gSurface, in: Capsule())
            .overlay(Capsule().stroke(selected ? Color.clear : Color.gDivider, lineWidth: 1))
        }
        .buttonStyle(GPressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Short confirmation banner shown at the top of a screen.
struct KontaktyToast: View {
    var text: String
    var icon: String = "checkmark.circle.fill"
    var body: some View {
        HStack(spacing: GSpacing.s) {
            Image(systemName: icon).foregroundStyle(Color.gSuccess)
            Text(text).font(.gCaptionMedium).foregroundStyle(Color.gTextPrimary)
        }
        .padding(.horizontal, GSpacing.l)
        .padding(.vertical, GSpacing.m)
        .background(Color.gSurface, in: Capsule())
        .gCardShadow()
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}

extension View {
    /// Shows `KontaktyToast` while `text` is non-nil and clears it after two seconds.
    func kontaktyToast(_ text: Binding<String?>) -> some View {
        overlay(alignment: .top) {
            if let value = text.wrappedValue {
                KontaktyToast(text: value)
                    .padding(.top, GSpacing.s)
                    .task(id: value) {
                        try? await Task.sleep(for: .seconds(2))
                        withAnimation { text.wrappedValue = nil }
                    }
            }
        }
        .animation(.spring(duration: 0.35), value: text.wrappedValue)
    }
}

/// System "add event" screen. Runs out of process, so no calendar permission is needed.
struct KontaktyCalendarSheet: UIViewControllerRepresentable {
    var title: String
    var start: Date
    var end: Date
    var location: String?
    var notes: String?
    var onFinish: (Bool) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    func makeUIViewController(context: Context) -> EKEventEditViewController {
        let store = EKEventStore()
        let event = EKEvent(eventStore: store)
        event.title = title
        event.startDate = start
        event.endDate = end
        event.location = location
        event.notes = notes
        event.addAlarm(EKAlarm(relativeOffset: -3600))
        let controller = EKEventEditViewController()
        controller.eventStore = store
        controller.event = event
        controller.editViewDelegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: EKEventEditViewController, context: Context) {}

    final class Coordinator: NSObject, EKEventEditViewDelegate {
        let onFinish: (Bool) -> Void
        init(onFinish: @escaping (Bool) -> Void) { self.onFinish = onFinish }

        func eventEditViewController(_ controller: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction) {
            onFinish(action == .saved)
        }
    }
}
