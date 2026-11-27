import SwiftUI

/// In-app inbox of notifications George sent.
struct OznameniView: View {
    @Environment(ProfilStore.self) private var profil
    @State private var filter = Filter.all
    @State private var selected: ProfilInboxItem?

    enum Filter: String, CaseIterable { case all = "Vše", unread = "Nepřečtené" }

    private var items: [ProfilInboxItem] {
        filter == .all ? profil.data.inbox : profil.data.inbox.filter(\.unread)
    }

    var body: some View {
        List {
            Section {
                Picker("Filtr", selection: $filter) {
                    ForEach(Filter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            if items.isEmpty {
                Section {
                    VStack(spacing: GSpacing.s) {
                        Image(systemName: "tray").font(.system(size: 34)).foregroundStyle(Color.gBorder)
                        Text(filter == .unread ? "Vše máte přečtené" : "Žádná oznámení")
                            .font(.gBodyMedium).foregroundStyle(Color.gTextPrimary)
                        Text("Nová oznámení se objeví tady.").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, GSpacing.xxl)
                    .listRowBackground(Color.clear)
                }
            } else {
                ForEach(grouped, id: \.0) { day, rows in
                    Section {
                        ForEach(rows) { item in
                            Button { open(item) } label: { row(item) }
                                .buttonStyle(.plain)
                                .listRowBackground(Color.gSurface)
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) {
                                        withAnimation { profil.deleteInbox(item.id) }
                                    } label: { Label("Smazat", systemImage: "trash") }
                                }
                                .swipeActions(edge: .leading) {
                                    Button { profil.toggleRead(item.id) } label: {
                                        Label(item.unread ? "Přečteno" : "Nepřečteno",
                                              systemImage: item.unread ? "envelope.open" : "envelope.badge")
                                    }
                                    .tint(.gInteractive)
                                }
                        }
                    } header: {
                        Text(day).font(.gSection).foregroundStyle(Color.gTextPrimary).textCase(nil)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.gBackground.ignoresSafeArea())
        .navigationTitle("Oznámení")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Přečíst vše") { withAnimation { profil.markAllRead() } }
                    .disabled(profil.unreadCount == 0)
            }
        }
        .sheet(item: $selected) { item in OznameniDetailSheet(item: item) }
    }

    private var grouped: [(String, [ProfilInboxItem])] {
        var order: [String] = []
        var map: [String: [ProfilInboxItem]] = [:]
        for item in items {
            let key = item.date.gDayTitle
            if map[key] == nil { order.append(key) }
            map[key, default: []].append(item)
        }
        return order.map { ($0, map[$0] ?? []) }
    }

    private func row(_ item: ProfilInboxItem) -> some View {
        HStack(alignment: .top, spacing: GSpacing.m) {
            GIconCircle(icon: item.kind.icon, accent: item.kind.accent, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(item.title).font(item.unread ? .gBodyMedium : .gBody).foregroundStyle(Color.gTextPrimary)
                    Spacer()
                    Text(item.date.gTime).font(.gSmall).foregroundStyle(Color.gTextSecondary)
                }
                Text(item.body).font(.gCaption).foregroundStyle(Color.gTextSecondary).lineLimit(2)
            }
            Circle().fill(item.unread ? Color.gInteractive : Color.clear).frame(width: 8, height: 8).padding(.top, 6)
        }
        .padding(.vertical, GSpacing.xs)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityValue(item.unread ? "Nepřečteno" : "")
    }

    private func open(_ item: ProfilInboxItem) {
        profil.markRead(item.id)
        selected = item
    }
}

struct OznameniDetailSheet: View {
    var item: ProfilInboxItem
    @Environment(ProfilStore.self) private var profil
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: GSpacing.l) {
            HStack {
                GIconCircle(icon: item.kind.icon, accent: item.kind.accent, size: 48)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color.gInteractive)
                        .frame(width: 32, height: 32).background(Color.gInteractiveWeak, in: Circle())
                }
                .accessibilityLabel("Zavřít")
            }
            Text(item.title).font(.gTitle).foregroundStyle(Color.gTextPrimary)
            Text("\(item.date.gDayTitle), \(item.date.gTime) · \(item.kind.title)")
                .font(.gCaption).foregroundStyle(Color.gTextSecondary)
            Text(item.body).font(.gBody).foregroundStyle(Color.gTextPrimary)
            Spacer()
            GSecondaryButton(title: "Smazat oznámení") {
                profil.deleteInbox(item.id)
                dismiss()
            }
        }
        .padding(GSpacing.xl)
        .background(Color.gBackground.ignoresSafeArea())
        .presentationDetents([.medium])
    }
}
