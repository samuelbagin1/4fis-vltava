import SwiftUI
import Observation

/// Push destinations. Use `NavigationLink(value: Route.account(id))` from any tab.
enum Route: Hashable {
    case account(String)
    case transaction(String)
    case card(String)
    case cards
}

/// Sheets presented from RootView. Set `router.sheet = .newPayment(accountId)` from anywhere.
enum SheetRoute: Identifiable, Hashable {
    case newPayment(accountId: String?)
    case profil
    case assistant
    case search

    var id: String {
        switch self {
        case .newPayment(let a): return "pay-\(a ?? "")"
        case .profil: return "profil"
        case .assistant: return "assistant"
        case .search: return "search"
        }
    }
}

enum AppTab: Hashable { case prehled, fit, investice, extra, kontakty }

@Observable
final class Router {
    var tab: AppTab = .prehled
    var sheet: SheetRoute?
    var isUnlocked = false
}

extension View {
    /// Attach once per NavigationStack so every Route resolves to the right screen.
    func gRouteDestinations() -> some View {
        navigationDestination(for: Route.self) { route in
            switch route {
            case .account(let id): AccountDetailView(accountId: id)
            case .transaction(let id): TransactionDetailView(transactionId: id)
            case .card(let id): CardDetailView(cardId: id)
            case .cards: CardsListView()
            }
        }
    }
}
