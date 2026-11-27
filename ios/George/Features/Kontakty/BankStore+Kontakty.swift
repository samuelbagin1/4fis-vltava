import Foundation

// Kontakty additions to the shared store. Additive only.
extension BankStore {
    func unreadCount(from sender: String) -> Int {
        messages.filter { $0.from == sender && $0.unread }.count
    }

    var unreadMessagesCount: Int { messages.filter(\.unread).count }

    func markMessagesRead(from sender: String) {
        for i in messages.indices where messages[i].from == sender && messages[i].unread {
            messages[i].unread = false
        }
    }

    func receiveKontaktyMessage(from sender: String, text: String, unread: Bool) {
        messages.append(BankerMessage(id: "m-\(UUID().uuidString.prefix(8))", from: sender, text: text,
                                      date: Date(), unread: unread))
    }
}
