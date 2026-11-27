import SwiftUI

struct RootView: View {
    @Environment(Router.self) private var router

    var body: some View {
        @Bindable var router = router
        ZStack {
            if router.isUnlocked {
                MainTabView()
                    .transition(.opacity)
            } else {
                LoginView { withAnimation(.easeInOut(duration: 0.3)) { router.isUnlocked = true } }
                    .transition(.opacity)
            }
        }
        .sheet(item: $router.sheet) { sheet in
            switch sheet {
            case .newPayment(let accountId): NewPaymentSheet(accountId: accountId)
            case .profil: ProfilView()
            case .assistant: AssistantSheet()
            case .search: SearchView()
            }
        }
        .gLaunchAndLock()
    }
}

struct MainTabView: View {
    @Environment(Router.self) private var router

    var body: some View {
        @Bindable var router = router
        ZStack(alignment: .bottomTrailing) {
            TabView(selection: $router.tab) {
                NavigationStack { PrehledView().gRouteDestinations() }
                    .tabItem { Label("Přehled", systemImage: "g.circle.fill") }
                    .tag(AppTab.prehled)
                NavigationStack { FitView().gRouteDestinations() }
                    .tabItem { Label("FIT", systemImage: "heart.text.square") }
                    .tag(AppTab.fit)
                NavigationStack { InvesticeView().gRouteDestinations() }
                    .tabItem { Label("Investice", systemImage: "chart.line.uptrend.xyaxis") }
                    .tag(AppTab.investice)
                NavigationStack { ExtraView().gRouteDestinations() }
                    .tabItem { Label("Extra", systemImage: "square.grid.2x2") }
                    .tag(AppTab.extra)
                NavigationStack { KontaktyView().gRouteDestinations() }
                    .tabItem { Label("Kontakty", systemImage: "bubble.left.and.bubble.right") }
                    .tag(AppTab.kontakty)
            }
            AssistantButton()
                .padding(.trailing, GSpacing.l)
                .padding(.bottom, 96)
        }
    }
}
