# Účtenky v George

**Zaplaťte kartou. Účtenku už máte.**

Team Vltava · 4FIS Hackathon 2026 · Česká spořitelna challenge *„Za hranicemi bankovní aplikace“*

You tap your card at the shop terminal and the receipt lands in the banking app, with every item, price, VAT and warranty, right next to the payment. No paper, no extra app, no loyalty card. From those receipts the app shows what you spend on and where the same items are cheaper.

This repo holds a native iPhone prototype (SwiftUI) that looks and feels like a banking app, filled with mock data, with the receipt feature built in.

> Hackathon prototype. Not affiliated with or endorsed by Česká spořitelna. No real logos, fonts, customer data or credentials. The card payment at the terminal is simulated.

## The problem

- Paper receipts end up in the bin before you leave the shop.
- Three weeks later the new T-shirt tears and the receipt is gone.
- The bank only sees "Lidl −547,90 Kč". It never knows what you bought.

## What the prototype does

| Where | What you see |
|---|---|
| **Přehled → Zaplatit u terminálu** | Simulated contactless payment: tap the card, "Probíhá platba…", then "Zaplaceno · Účtenka přijata · 6 položek". "Zobrazit účtenku" opens it. |
| **Transaction detail** | The receipt (Účtenka): store, every item with quantity × unit price, total, VAT recap, card, terminal, receipt number, share button. |
| **Warranty and claims** | Goods with a warranty get a "Záruka do …" badge and a **Reklamovat** button: pick the item, describe the defect, the receipt is attached. |
| **Account history** | "S účtenkou" filter, receipt hint in rows ("Potraviny · účtenka, 7 položek"), search also finds item names ("banány"). |
| **Extra → Co nakupujete** | Purchase analysis from receipts: spending by group (bakery, dairy, eating out, drugstore…), tips, "Kde nakoupíte levněji" price comparison between shops, frequent items, VAT, paper saved. |
| **Consent "Účtenky z terminálu"** | The client switches receipts on and off. Off hides all receipts and the analysis. Data stays in the bank and is never used to rate the client. |

The rest of the app is a full mock banking app: login (any 5 digits or Face ID), Přehled, accounts and history, payments (form, sign, QR scan, QR create, own-account transfer), cards, FIT, Investice, Extra, Kontakty, Profil and an offline assistant.

### Demo click path (about 90 s)

1. Přehled → **Zaplatit u terminálu** → **Přiložit kartu k terminálu**
2. "Zaplaceno · Účtenka přijata" → **Zobrazit účtenku**
3. Přehled → Plus účet → **Decathlon** → warranty badge → **Reklamovat**
4. Extra → **Co nakupujete** → **Kde nakoupíte levněji**
5. Any receipt → **Nastavení účtenek** → switch off → the receipt is hidden → switch on again

## How it would work in real life

The card payment itself carries no line items. Only the shop's cash register knows them, so the register sends the receipt together with the payment reference, and the bank matches it to the card payment (with the client's consent).

- **Czechia:** EET 2.0 (Act No. 180/2026 Sb., from 1. 1. 2027) sends the state only totals, so items must come from the merchant: through a digital-receipt network (as Mastercard and Visa partners already run abroad) or a retailer's API. No terminal changes needed.
- **Slovakia:** every eKasa register already sends each receipt, with items, to the Financial Administration and gets a receipt ID. The register passes the card payment's RRN together with that ID through the acquirer, and the bank uses the RRN to find the payment and the ID to fetch the receipt.
- **Already live abroad:** Barclays (UK), Nordea (Finland), U.S. Bank (USA), Sicredi (Brazil).

Details, sources and answers for the jury are in [PITCH.md](PITCH.md).

## Run it

Requirements: a Mac with Xcode (iOS 17+), [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
git clone https://github.com/samuelbagin1/4fis-vltava.git
cd 4fis-vltava && git checkout ios-app
cd ios && xcodegen generate
open George.xcodeproj
```

Pick the `George` scheme and any iPhone simulator, then Run. Log in with any 5 digits.
On your own iPhone: target George → Signing & Capabilities → choose your Team.

Command-line build check:

```sh
cd ios && xcodegen generate && xcodebuild -project George.xcodeproj -scheme George \
  -destination 'generic/platform=iOS Simulator' build | tail -3
```

## Project map

| Path | What lives there |
|---|---|
| `ios/project.yml` | XcodeGen project (source of truth, never hand-edit `project.pbxproj`) |
| `ios/George/DesignSystem/` | Colors, fonts, spacing and reusable components |
| `ios/George/Models/` | Accounts, transactions, cards, `Receipt` and `ReceiptItem`, Czech money formatting |
| `ios/George/Data/` | `MockData.json` (all fake data, 11 receipts) and `BankStore` |
| `ios/George/Features/TransactionDetail/` | Receipt, warranty claim, consent screen |
| `ios/George/Features/Prehled/` | Home tab and the terminal payment demo |
| `ios/George/Features/Extra/` | Purchase analysis "Co nakupujete" |
| `ios/George/Features/…` | All other tabs and flows |

## Team docs

- [PLAN.md](PLAN.md) – the shared plan: goal, deadlines, ownership board, decisions and change log
- [MODELS.md](MODELS.md) – rules for every teammate and AI model working on the repo
- [PITCH.md](PITCH.md) – pitch script, jury Q&A, legal and technical background with sources
