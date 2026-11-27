import SwiftUI
import MapKit
import CoreLocation

/// When-in-use location, only to sort branches by distance. Falls back to a mock Prague position.
@MainActor
@Observable
final class KontaktyLocation: NSObject, CLLocationManagerDelegate {
    static let shared = KontaktyLocation()

    var location: CLLocation?
    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func request() {
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways: manager.requestLocation()
        default: break
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        if status == .authorizedWhenInUse || status == .authorizedAlways { manager.requestLocation() }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        Task { @MainActor in self.location = last }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}

/// Pobočky a bankomaty: map with pins, filter chips, search and a list sorted by distance.
struct KontaktyBranchesView: View {
    enum Filter: String, CaseIterable, Identifiable {
        case all = "Vše", branch = "Pobočky", atm = "Bankomaty", open = "Otevřeno nyní"
        var id: String { rawValue }
    }

    var initialFilter: Filter = .all

    @State private var filter: Filter = .all
    @State private var query = ""
    @State private var position: MapCameraPosition = .region(MKCoordinateRegion(
        center: KontaktyStore.shared.mockOrigin.coordinate,
        span: MKCoordinateSpan(latitudeDelta: 0.06, longitudeDelta: 0.06)))
    @State private var selection: String?
    @State private var detail: KontaktyPlace?
    @State private var didApplyInitial = false

    private var kontakty: KontaktyStore { .shared }
    private var locator: KontaktyLocation { .shared }
    private var origin: CLLocation { kontakty.origin(locator.location) }
    private var usesRealLocation: Bool { origin !== kontakty.mockOrigin }

    private var filtered: [KontaktyPlace] {
        let q = query.kontaktyFolded
        let items = kontakty.places.filter { p in
            switch filter {
            case .all: true
            case .branch: p.kind == .branch
            case .atm: p.kind == .atm
            case .open: p.isOpen()
            }
        }.filter { p in
            q.isEmpty || "\(p.name) \(p.address) \(p.services.joined(separator: " "))".kontaktyFolded.contains(q)
        }
        return kontakty.sorted(items, from: origin)
    }

    var body: some View {
        let places = filtered
        VStack(spacing: 0) {
            Map(position: $position, selection: $selection) {
                if usesRealLocation {
                    UserAnnotation()
                } else {
                    Annotation("Vaše poloha", coordinate: kontakty.mockOrigin.coordinate) {
                        Circle().fill(Color.gInteractive)
                            .frame(width: 16, height: 16)
                            .overlay(Circle().stroke(.white, lineWidth: 3))
                            .gCardShadow()
                    }
                }
                ForEach(places) { p in
                    Marker(p.name, systemImage: p.icon, coordinate: p.coordinate)
                        .tint(p.kind == .branch ? Color.gInteractive : Color.gTeal)
                        .tag(p.id)
                }
            }
            .mapStyle(.standard(pointsOfInterest: .excludingAll))
            .mapControls {
                MapUserLocationButton()
                MapCompass()
            }
            .frame(height: 280)

            ScrollView {
                VStack(alignment: .leading, spacing: GSpacing.m) {
                    ScrollView(.horizontal) {
                        HStack(spacing: GSpacing.s) {
                            ForEach(Filter.allCases) { f in
                                KontaktyChip(title: f.rawValue, selected: filter == f) { withAnimation(.snappy) { filter = f } }
                            }
                        }
                        .padding(.horizontal, GSpacing.l)
                        .padding(.vertical, GSpacing.xxs)
                    }
                    .scrollIndicators(.hidden)
                    .padding(.horizontal, -GSpacing.l)

                    Text(places.isEmpty ? "Nic jsme nenašli" : countTitle(places.count))
                        .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                        .padding(.horizontal, GSpacing.xs)

                    if places.isEmpty {
                        VStack(spacing: GSpacing.s) {
                            Image(systemName: "mappin.slash").font(.system(size: 28)).foregroundStyle(Color.gBorder)
                            Text("Zkuste jiný název, ulici nebo městskou část.")
                                .font(.gCallout).foregroundStyle(Color.gTextSecondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .gCard(padding: GSpacing.xl)
                    } else {
                        KontaktyCard {
                            ForEach(Array(places.enumerated()), id: \.element.id) { index, p in
                                if index > 0 { KontaktyDivider() }
                                Button { focus(p) } label: { KontaktyPlaceRow(place: p, origin: origin) }
                                    .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(GSpacing.l)
                .padding(.bottom, 100)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Color.gBackground.ignoresSafeArea())
        .navigationTitle("Pobočky a bankomaty")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Hledat pobočku, ulici nebo službu")
        .onAppear {
            locator.request()
            if !didApplyInitial { filter = initialFilter; didApplyInitial = true }
        }
        .onChange(of: selection) {
            if let id = selection, let p = kontakty.place(id) { detail = p }
        }
        .sheet(item: $detail, onDismiss: { selection = nil }) { p in
            KontaktyPlaceDetail(place: p, origin: origin)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    private func countTitle(_ n: Int) -> String {
        switch n {
        case 1: return "1 místo, seřazeno podle vzdálenosti"
        case 2...4: return "\(n) místa, seřazeno podle vzdálenosti"
        default: return "\(n) míst, seřazeno podle vzdálenosti"
        }
    }

    private func focus(_ p: KontaktyPlace) {
        withAnimation(.easeInOut(duration: 0.4)) {
            position = .region(MKCoordinateRegion(center: p.coordinate,
                                                  span: MKCoordinateSpan(latitudeDelta: 0.012, longitudeDelta: 0.012)))
        }
        detail = p
    }
}

struct KontaktyPlaceRow: View {
    var place: KontaktyPlace
    var origin: CLLocation

    var body: some View {
        HStack(spacing: GSpacing.m) {
            GIconCircle(icon: place.icon, accent: place.kind == .branch ? .gInteractive : .gTeal)
            VStack(alignment: .leading, spacing: 2) {
                Text(place.name).font(.gBodyMedium).foregroundStyle(Color.gTextPrimary).lineLimit(1)
                Text(place.street).font(.gCaption).foregroundStyle(Color.gTextSecondary).lineLimit(1)
                Text(place.status())
                    .font(.gSmall)
                    .foregroundStyle(place.isOpen() ? Color.gSuccess : Color.gError)
            }
            Spacer(minLength: GSpacing.s)
            Text(KontaktyDistance.format(place.location.distance(from: origin)))
                .font(.gCaptionMedium).foregroundStyle(Color.gTextSecondary)
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gBorder)
        }
        .padding(.vertical, GSpacing.m)
        .contentShape(Rectangle())
    }
}

/// Detail of one branch or ATM: status, actions, address, opening hours, services.
struct KontaktyPlaceDetail: View {
    var place: KontaktyPlace
    var origin: CLLocation
    @Environment(\.openURL) private var openURL
    @State private var booking = false
    private var kontakty: KontaktyStore { .shared }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: GSpacing.l) {
                    HStack(spacing: GSpacing.m) {
                        GIconCircle(icon: place.icon, accent: place.kind == .branch ? .gInteractive : .gTeal, size: 52)
                        VStack(alignment: .leading, spacing: GSpacing.xs) {
                            Text(place.name).font(.gHeadline).foregroundStyle(Color.gTextPrimary)
                            HStack(spacing: GSpacing.s) {
                                GStatusBadge(text: place.status(), kind: place.isOpen() ? .ok : .alert)
                                Text("\(place.kindTitle) · \(KontaktyDistance.format(place.location.distance(from: origin)))")
                                    .font(.gCaption).foregroundStyle(Color.gTextSecondary)
                            }
                        }
                    }

                    HStack(spacing: GSpacing.s) {
                        Spacer()
                        GRoundAction(title: "Navigovat", icon: "arrow.triangle.turn.up.right.diamond.fill") { navigate() }
                        Spacer()
                        if place.kind == .branch {
                            GRoundAction(title: "Zavolat", icon: "phone.fill") { KontaktyLines.call("800207207", openURL) }
                            Spacer()
                            GRoundAction(title: "Schůzka", icon: "calendar.badge.plus") { booking = true }
                            Spacer()
                        }
                    }

                    KontaktyCard {
                        GInfoRow(label: "Adresa", value: "\(place.street)\n\(place.city)", copyable: true)
                        if place.id == kontakty.banker.branchId {
                            KontaktyDivider()
                            GInfoRow(label: "Vaše bankéřka", value: kontakty.banker.name)
                        }
                    }

                    GSectionHeader(title: "Otevírací doba")
                    KontaktyCard {
                        let todayIndex = Calendar.current.component(.weekday, from: Date())
                        let order = [2, 3, 4, 5, 6, 7, 1]
                        ForEach(Array(place.weekRows.enumerated()), id: \.offset) { index, row in
                            if index > 0 { KontaktyDivider() }
                            let isToday = order[index] == todayIndex
                            HStack {
                                Text(row.day).font(isToday ? .gBodyMedium : .gBody)
                                Spacer()
                                Text(row.hours).font(isToday ? .gBodyMedium : .gCallout)
                            }
                            .foregroundStyle(isToday ? Color.gTextPrimary : Color.gTextSecondary)
                            .padding(.vertical, GSpacing.s + 2)
                        }
                    }

                    GSectionHeader(title: place.kind == .branch ? "Služby" : "Funkce bankomatu")
                    KontaktyCard {
                        ForEach(Array(place.services.enumerated()), id: \.offset) { index, s in
                            if index > 0 { KontaktyDivider() }
                            HStack(spacing: GSpacing.m) {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.gSuccess)
                                Text(s).font(.gBody).foregroundStyle(Color.gTextPrimary)
                                Spacer()
                            }
                            .padding(.vertical, GSpacing.s + 2)
                        }
                    }
                }
                .padding(GSpacing.l)
            }
            .background(Color.gBackground.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
        }
        .sheet(isPresented: $booking) { KontaktyAppointmentFlow(branchId: place.id) }
    }

    private func navigate() {
        if let url = URL(string: "https://maps.apple.com/?daddr=\(place.latitude),\(place.longitude)&dirflg=w") {
            openURL(url)
        }
    }
}

extension String {
    /// Lowercased, no diacritics. "Náměstí Míru" becomes "namesti miru".
    var kontaktyFolded: String {
        folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "cs_CZ"))
            .trimmingCharacters(in: .whitespaces)
    }
}
