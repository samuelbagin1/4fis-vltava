import SwiftUI

/// "Upravit přehled": drag to reorder products and quick actions, show or hide products.
struct PrehledEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(BankStore.self) private var store
    var prefs: PrehledPreferences
    @State private var confirmReset = false

    var body: some View {
        let products = prefs.ordered(store.accounts)
        NavigationStack {
            List {
                Section {
                    ForEach(products) { account in
                        let hidden = prefs.hidden.contains(account.id)
                        HStack(spacing: GSpacing.m) {
                            GIconCircle(icon: account.kind.prehledIcon, accent: .gAccent(prefs.accent(account)), size: 36)
                                .opacity(hidden ? 0.4 : 1)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(prefs.displayName(account)).font(.gBodyMedium)
                                    .foregroundStyle(hidden ? Color.gTextSecondary : Color.gTextPrimary)
                                Text(hidden ? "Skryto z přehledu" : Money.format(account.balance, currency: account.currency))
                                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                            }
                            Spacer()
                            Button {
                                withAnimation(.snappy) { prefs.setHidden(!hidden, account.id) }
                            } label: {
                                Image(systemName: hidden ? "eye.slash" : "eye")
                                    .font(.system(size: 17, weight: .medium))
                                    .foregroundStyle(hidden ? Color.gTextSecondary : Color.gInteractive)
                                    .frame(width: 36, height: 36)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel(hidden ? "Zobrazit na přehledu" : "Skrýt z přehledu")
                        }
                    }
                    .onMove { from, to in
                        var ids = products.map(\.id)
                        ids.move(fromOffsets: from, toOffset: to)
                        prefs.order = ids
                    }
                } header: {
                    Text("Vaše produkty")
                } footer: {
                    Text("Pořadí změníte přetažením. Skryté produkty se nezapočítávají do přehledu, ale dál fungují.")
                }

                Section {
                    ForEach(prefs.quickActions) { action in
                        HStack(spacing: GSpacing.m) {
                            Image(systemName: action.icon)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(Color.gInteractive)
                                .frame(width: 36, height: 36)
                                .background(Color.gInteractiveWeak, in: Circle())
                            Text(action.title).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                        }
                    }
                    .onMove { from, to in prefs.quickActions.move(fromOffsets: from, toOffset: to) }
                } header: {
                    Text("Rychlé volby")
                }

                Section {
                    Button("Obnovit výchozí přehled", role: .destructive) { confirmReset = true }
                        .font(.gBodyMedium)
                }
            }
            .environment(\.editMode, .constant(.active))
            .scrollContentBackground(.hidden)
            .background(Color.gBackground)
            .navigationTitle("Upravit přehled")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Hotovo") { dismiss() } } }
            .confirmationDialog("Obnovit výchozí přehled?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Obnovit", role: .destructive) { withAnimation { prefs.resetLayout() } }
                Button("Zrušit", role: .cancel) {}
            } message: {
                Text("Vrátí původní názvy, barvy, pořadí produktů a skryté tipy.")
            }
        }
    }
}
