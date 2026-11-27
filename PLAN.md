# PLAN.md (team Vltava, 4FIS Hackathon 2026)

This is the one shared plan. Every teammate and every AI model reads it before working and updates it after.
Rules for how to edit it are in [MODELS.md](MODELS.md). Read that once.

## 1. Goal

- Challenge: Česká spořitelna, "Za hranicemi bankovní aplikace".
- Base: a native iPhone app (SwiftUI) that looks and feels like the George app, filled with mock data.
- Then: we vibecode our challenge feature into this base, so the demo looks like it lives inside the real bank app.
- Challenge feature: TBD (write it in section 7 once decided).

## 2. Deadlines

| When | What |
|---|---|
| Sat 28. 11. 10:00 | Feature freeze. Only bug fixes after this. |
| Sat 28. 11. 11:15 | Hard freeze. Nothing merges. |
| Sat 28. 11. 12:00 | Submission |
| Sat 28. 11. 13:00 | Pitch |

## 3. How to run

1. `git clone https://github.com/samuelbagin1/4fis-vltava.git && cd 4fis-vltava && git checkout ios-app`
2. Open `ios/George.xcodeproj` in Xcode.
3. Pick the `George` scheme and a simulator (any iPhone) and press Run.
4. On your own iPhone: Xcode > target George > Signing & Capabilities > pick your own Team.
   If the bundle id clashes, change `cz.vltava.george` to `cz.vltava.george.<yourname>` locally and do not commit that change.
5. Login: type any 5 digits, or tap Face ID.

After adding or removing files run `cd ios && xcodegen generate` (install with `brew install xcodegen`).
Never hand-edit `George.xcodeproj/project.pbxproj`. The source of truth is `ios/project.yml`.

Command-line build check:

```sh
cd ios && xcodegen generate && xcodebuild -project George.xcodeproj -scheme George \
  -destination 'generic/platform=iOS Simulator' build | tail -3
```

## 4. Project map (`ios/George/`)

| Folder | What lives there |
|---|---|
| `App/` | App entry, root view (login gate, then tab bar), global app state |
| `DesignSystem/` | Colors, fonts, spacing, radii, shadows and reusable components. Use these everywhere |
| `Models/` | `Account`, `Transaction`, `Card`, `Money` formatting (Czech style `1 249,00 Kč`) |
| `Data/` | `MockData.json` (all fake data) and `BankStore` (the single in-memory store) |
| `Features/Login` | PIN pad and Face ID |
| `Features/Prehled` | Home tab: blue header, summary cards, product cards |
| `Features/AccountDetail` | Account balance, history grouped by day, search and filter |
| `Features/TransactionDetail` | One transaction |
| `Features/Payments` | Nová platba, form, summary, confirm, success, QR scan and QR create |
| `Features/Cards` | Card detail, block, limits, PIN |
| `Features/Fit`, `Investice`, `Extra`, `Kontakty` | The other tabs |
| `Features/Profil` | Profile sheet from the top-right avatar |
| `Features/Assistant` | Floating AI button and its sheet. Good place for our feature |
| `Resources/` | Inter font, asset catalog, Info.plist |

### Design tokens cheat sheet

Use `Color.g*`, `Font.g*`, `GSpacing`, `GRadius` from `DesignSystem/`. Never type hex values or font names in a feature view.

| Token | Light | Use |
|---|---|---|
| `gBrand` | #2870ED | Blue header, login, splash |
| `gInteractive` | #135EE2 | Buttons, links, icons |
| `gInteractiveWeak` | #EEF4FE | Pill button fill |
| `gTextPrimary` | #0A285C | Titles, amounts |
| `gTextSecondary` | #537090 | Labels |
| `gSurface` | #FFFFFF | Cards |
| `gBackground` | #EEF0F4 | Screen background |
| `gSuccess` / `gError` / `gWarning` | #057F19 / #CF2A1E / #F2A91E | States, income in green |

Font: Inter. Card radius 20, pill buttons, side margin 16. Dark mode values are in `DesignSystem/Colors.swift`.

## 5. Ownership board

Claim a row before you start. One owner per row. If you need a file in someone else's row, ask them first.

| Area (folders) | Owner | Status | Branch |
|---|---|---|---|
| Base app, DesignSystem, Models, Data | Lukas | doing | ios-app |
| Login, Prehled, AccountDetail, TransactionDetail | Lukas | doing | ios-app |
| Payments | Lukas | doing | ios-app |
| Cards, Fit, Investice, Extra, Kontakty, Profil, Assistant | Lukas | doing | ios-app |
| Challenge feature | | todo | |
| Features/Receipts, Features/TransactionDetail (taken over from Lukas, approved by the human), receipt fields in Models/Data | sefkuchar | done (built and run on Mac + iPhone, merged into ios-app) | sefkuchar/receipts |
| Features/Prehled, Features/AccountDetail (receipt integration: terminal payment demo on Přehled, "S účtenkou" filter and receipt hint in history rows) | sefkuchar | done (built and run on Mac + iPhone, merged into ios-app) | sefkuchar/prehled-receipts |
| Features/Extra (receipt analysis "Analýza nákupů": entry card + `ReceiptAnalysisView`, all inside ExtraView.swift), more receipts in Data/MockData.json | sefkuchar | done (built and run on Mac + iPhone, merged into ios-app) | sefkuchar/prehled-receipts |
| Receipt extras: consent screen "Účtenky z terminálu", warranty badge + "Reklamovat", paper-saving insight (TransactionDetail, Extra, Prehled terminal sheet, optional `warrantyMonths` on ReceiptItem) | sefkuchar | done (merged into ios-app) | sefkuchar/receipt-extras |
| Receipt exit barcode (Code 128 under the receipt, full-screen "Kód pro odchod" for self-checkout gates): TransactionDetail, Prehled terminal sheet | sefkuchar | doing | sefkuchar/receipt-barcode |

## 6. Git workflow

- Base branch is `ios-app` until we merge into `main`.
- Make your own branch from `ios-app`: `git checkout ios-app && git pull && git checkout -b <name>/<feature>`.
- Pull often. Small commits. Commit subject in Conventional Commits style, short (`feat: add receipt view`).
- Stage explicit paths. Never commit `xcuserdata/`, `DerivedData/` or `.DS_Store` (already in `.gitignore`).
- Before you merge back: the build passes and you added your change-log entry below.
- `project.pbxproj` merge conflict: take either side, then run `xcodegen generate`. It rebuilds the file from `project.yml`.

## 7. Decisions and open questions

| Date time | Who | Decision or question |
|---|---|---|
| 2026-11-27 19:00 | Lukas | Native SwiftUI, iOS 17+, XcodeGen, no third-party packages |
| 2026-11-27 19:00 | Lukas | Look copied from George (tokens from the public George web stylesheet and App Store screenshots). No real ČS logos, icons or fonts in the repo. Brand mark is our own "G" placeholder |
| 2026-11-27 19:00 | Lukas | All data is fake and lives in `MockData.json`. Login accepts any PIN |
| open | | Which challenge feature do we build? |
| 2026-11-27 19:05 | sefkuchar | Demo feature: digital receipt from the card terminal. You tap your card, the terminal sends the line items, and tapping the card payment in the app shows the receipt (Účtenka): every item, quantity, unit price, total, VAT summary |
| 2026-11-27 19:05 | sefkuchar | Receipts are stored on `Transaction` as optional `receipt: Receipt?` (default nil) and come from `MockData.json`. Only card payments get one |
| 2026-11-27 19:05 | sefkuchar | sefkuchar owns `Features/TransactionDetail` from now on (Lukas: please do not replace `TransactionDetailView`, ask first) |

## 8. Change log (newest on top)

Format and rules: see MODELS.md. Append only, never delete someone else's entry.

### 2026-11-27 23:30 sefkuchar: exit barcode on the receipt ("Kód pro odchod")
- What: the barcode from the bottom of a paper receipt, so people can open the exit gate at self-checkouts without paper.
  1. `ReceiptCard` shows a black-on-white Code 128 barcode with its digits under the receipt details, label "Kód pro odchod · zvětšit".
  2. Tap opens `ReceiptBarcodeSheet`: big barcode, "Přiložte displej ke čtečce u východu ze samoobslužných pokladen", store, time, total.
     Screen brightness goes to max while it is open and back when it closes.
  3. Terminal demo on Přehled: after "Zaplaceno" there is a "Kód pro odchod" pill that opens the same sheet (only when receipts are ON).
- Barcode value (demo): purchase time yyMMddHHmm + last 10 digits of receipt number and terminal id (`ReceiptBarcode.value`). Generated on device with
  CoreImage `CIFilter.code128BarcodeGenerator`, no packages. Always black on white, also in dark mode, so scanners read it.
- Files: ios/George/Features/TransactionDetail/TransactionDetailView.swift (`ReceiptBarcode`, `ReceiptBarcodeView`, `ReceiptBarcodeSheet`, button in `ReceiptCard`),
  ios/George/Features/Prehled/PrehledSections.swift (pill in the paid step + sheet). No new Swift files, no model or data change.
- How to test: any receipt (e.g. Přehled > Plus účet > Albert) > scroll to the barcode > tap. Or Přehled > Zaplatit u terminálu > after payment "Kód pro odchod".
- Pitch line: real gates read the store's own receipt code; in production the shop would send that exact code with the receipt.
- Half done: NOT built yet. Build on the Mac, then merge into ios-app.

### 2026-11-27 22:00 sefkuchar: receipt extras (consent, warranty and claim, paper saved)
- What:
  1. Consent "Účtenky z terminálu" (`ReceiptConsentSheet`): what the service does (only you see it, data stays in the bank, we do not rate you by purchases,
     analysis only for you, switch off any time, paper receipt always on request) + toggle. Stored in AppStorage key `receipts.terminal.enabled`
     (`ReceiptSettings.enabledKey`), default ON because the seed data already has receipts.
     Opened from: the receipt ("Vidíte jen vy · Nastavení účtenek"), Extra > Co nakupujete (gear in the nav bar), the terminal sheet on Přehled when off.
     When OFF: TransactionDetail shows "Účtenky z terminálu jsou vypnuté" + "Zapnout účtenky" instead of the receipt, the analysis shows only that card,
     the terminal sheet says "Zobrazit platbu" and shows the switch-on link instead of "Účtenka přijata".
  2. Warranty: optional `warrantyMonths: Int?` on `ReceiptItem` (default nil) + `warrantyEnd(purchasedAt:)`. Decathlon (tx-030) items have 24 months.
     Receipt rows show a green badge "Záruka do d. M. yyyy". Receipts with warranty items get a "Reklamovat" button next to "Sdílet účtenku" that opens
     `ReceiptClaimSheet` (pick the item, describe the defect, "Odeslat reklamaci" -> "Reklamace odeslána", receipt attached). Demo only, nothing is sent.
  3. Paper insight: first insight in the analysis "Nevytiskli jste 11 účtenek · zhruba 1,5 m termopapíru". Estimate = 10 cm per receipt + 0.8 cm per item.
- Why: answers jury questions "who controls the data" and "what is in it for the client" right in the demo.
- Files: ios/George/Features/TransactionDetail/TransactionDetailView.swift (consent sheet, claim sheet, warranty badge, off state),
  ios/George/Features/Extra/ExtraView.swift (paper insight, off state, gear button), ios/George/Features/Prehled/PrehledSections.swift (terminal sheet off state),
  ios/George/Models/Models.swift (`warrantyMonths`, `warrantyEnd`), ios/George/Data/MockData.json (warrantyMonths on tx-030 items).
- No new Swift files, project.pbxproj untouched.
- How to test: Přehled > Plus účet > Decathlon > badge "Záruka do …" > Reklamovat. Any receipt > "Nastavení účtenek" > switch off > receipt is hidden,
  Extra > Co nakupujete shows the off card > switch on again. Extra > Co nakupujete > Postřehy starts with "Nevytiskli jste…".
- Demo tip: leave receipts ON before the pitch (the switch survives app restarts).
- Half done: NOT built yet. Build on the Mac, then merge into ios-app.

### 2026-11-27 21:20 Lukas: George asistent merged
- What: floating sparkle button + chat sheet (`Features/Assistant`). Works offline on BankStore: balances, spending donut, "Pošli mámě 500 Kč" with PIN, block or unblock card, investments. Taps open the real detail screens.
- Dictation: mic and speech usage texts added to `ios/project.yml`, so the mic button shows.
- Remote brain is off unless `GEORGE_ASSISTANT_URL` is set. No keys in the repo.
- Whole app builds on Mac and is installed on Lukas's iPhone. Not yet clicked through on device.

### 2026-11-27 21:15 sefkuchar: PITCH.md (pitch script and jury Q&A)
- What: new file PITCH.md in the repo root (Slovak). 4-minute pitch script with the demo click path, answers to likely jury questions
  (where the data comes from, how in Czechia, POS changes, legal limits, why Lidl, business model), a "do not say" table and sources.
- Key facts in it: EET 2.0 from 1. 1. 2027 sends only totals to the state (no line items), so items must come from the merchant's cash register.
  Existing networks: Mastercard Ethoca Digital Receipts, ReceiptHero (Visa + Mastercard partner). ČS acquiring = Global Payments s.r.o. (Erste 49 %).
- Decision for the team: never pitch "selling data" or "risk scoring by alcohol" (GDPR special category data, bank secrecy). See PITCH.md section 4.
- Files: PITCH.md. No code touched.

### 2026-11-27 21:00 Lukas: all features merged, build green on Mac
- What: merged every feature area into `ios-app` and `main`. Login + search, Přehled, AccountDetail, Payments (form, summary, sign, success, templates, QR scan, text scan, Vytvořit QR kód, převod mezi vlastními účty), Cards, FIT, Investice (chart, buy, sell, recurring plan, dotazník), Extra, Kontakty (bankéř chat, Sjednat schůzku, pobočky map, linky, FAQ), Profil.
- sefkuchar: `sefkuchar/receipts` and `sefkuchar/prehled-receipts` are merged and COMPILE on Xcode with zero errors (terminal demo, "S účtenkou" filter, Analýza nákupů). Click-through on device still to do.
- Fix while merging: AccountDetail had its own `AmountInput` and `CzechAccountNumber` that clashed with Payments. Renamed in AccountDetail to `FormAmount` and `FormAccount`. Use the Payments ones (`Features/Payments/AccountValidation.swift`, `PaymentModels.swift`) in new code.
- Still running: George asistent chat UI (`Features/Assistant`), the floating button is still a stub until it lands.
- Free to take: Přehled and AccountDetail polish (claim the row first, receipts parts belong to sefkuchar).
- How to test: `cd ios && xcodegen generate`, open George.xcodeproj, run. Any 5 digit PIN logs in.

### 2026-11-27 20:45 sefkuchar: receipt analysis in Extra ("Analýza nákupů")
- What: Extra tab starts with a new section "Analýza nákupů" with the card "Co nakupujete" (badge Nové, last 30 days summary, stacked color bar by group).
  It pushes `ReceiptAnalysisView`:
  1. Header: total spent on receipts, number of receipts and items, average basket. Period chips 7 dní / 30 dní / Vše.
  2. "Na co utrácíte": every receipt item is put into a group by keywords in its name (Pečivo, Mléčné výrobky a vejce, Ovoce a zelenina, Maso a uzeniny,
     Trvanlivé potraviny, Nealko nápoje, Alkohol, Sladkosti a snacky, Jídlo a káva venku, Drogerie a hygiena, Domácnost, Sport a oblečení, Ostatní).
     Amount, percent and bar per group. Tap a group to expand its items (quantity and amount).
  3. "Postřehy z vašich účtenek": computed tips: top group, "Ušetřete až X Kč" (cheaper shop for the same item), food and coffee outside (visits, average),
     sweets and alcohol share of food, fruit and veg share of food, VAT paid.
  4. "Kde nakoupíte levněji": items bought in 2+ shops with different latest unit price, cheapest shop in green, saving badge, total "Mohli jste ušetřit".
  5. "Kupujete pravidelně" (items on 2+ receipts), "Nejvíc utraceno za" (top 5 items), "DPH" per rate, list of all receipts (tap opens TransactionDetailView).
- Why: second demo moment. The bank does not only show the receipt, it understands what you buy and tells you where to save.
- Files: ios/George/Features/Extra/ExtraView.swift (section at the top of `ExtraView` + new types at the bottom of the file: `ReceiptGroup`,
  `ReceiptAnalysisPeriod`, `ReceiptAnalysis` (all the math, pure, no UI), `ReceiptAnalysisEntryCard`, `ReceiptGroupStrip`, `ReceiptAnalysisView`).
  ios/George/Data/MockData.json: receipts added to tx-021 Albert, tx-024 Lidl, tx-026 Rossmann so the same items (milk, rohlík, banány, jogurt, Pilsner,
  chléb, zubní pasta, šampon, máslo) appear in several shops with different prices. Now 11 receipts, every one adds up to its transaction amount.
- Shared code touched: none besides the mock data. No new Swift files on purpose (no xcodegen needed, project.pbxproj untouched).
- New item names: add a keyword in `ReceiptGroup.keywords` or the item lands in "Ostatní". With current data no item is in Ostatní (checked by script).
- Expected numbers with the seed data, period Vše: 11 receipts, 48 items, 3 924,00 Kč, top group Sport a oblečení 33 %, possible saving about 118 Kč
  (biggest: Jogurt bílý, Lidl 9,90 vs Albert 12,90). Simulated terminal payments from Přehled show up here too.
- How to test: Extra > "Co nakupujete" > switch 7 dní / 30 dní / Vše, tap "Mléčné výrobky a vejce", scroll to "Kde nakoupíte levněji", tap a receipt.
- Half done: NOT built yet (written on Windows, no Xcode). First person on a Mac: build, click through, write any fix here.

### 2026-11-27 20:00 sefkuchar: receipts on Přehled and in account history (terminal payment demo)
- What:
  1. Přehled has a new card "Účtenky z terminálu" (below the quick actions) with "Zaplatit u terminálu". It opens `PrehledTerminalSheet`:
     shop + "K úhradě" amount, pulsing contactless icon, "Přiložit kartu k terminálu" -> 1.6 s "Probíhá platba… Terminál posílá účtenku do George" ->
     "Zaplaceno" + "Účtenka přijata · N položek" (success haptic) -> "Zobrazit účtenku" closes the sheet and pushes `TransactionDetailView` for the new payment.
  2. The simulated payment is a real new transaction: card kind, pending, paid with the first unblocked debit card, balance of that card's account goes down,
     it shows on top of "Poslední pohyby" and in the account history. Baskets rotate Albert (301,19 Kč) -> Costa Coffee (154 Kč) -> dm drogerie (214,60 Kč).
  3. Account history (`AccountHistoryList`): new chip "S účtenkou" (between "Kartou" and "Čekající"), rows with a receipt get subtitle
     "Potraviny · účtenka, 7 položek", and search also matches receipt item names ("banány" finds the Albert payment).
  4. "Poslední pohyby" on Přehled appends " · účtenka, N položek" to rows that have a receipt.
- Why: the demo story in one flow. Presenter taps "Zaplatit u terminálu", taps the card, then "Zobrazit účtenku" and the judge sees every item.
- Files: ios/George/Features/Prehled/PrehledView.swift (new `PrehledSheet.terminal`, `receiptTransactionId` + `navigationDestination(item:)`, card in content),
  ios/George/Features/Prehled/PrehledSections.swift (`PrehledTerminalCard`, `PrehledTerminalSheet`, receipt hint in `PrehledRecentSection.subtitle`),
  ios/George/Features/Prehled/BankStore+Prehled.swift (`prehledNextTerminalBasket`, `prehledTerminalCard`, `prehledTerminalPayment()`, `PrehledTerminalBasket` with 3 baskets),
  ios/George/Features/AccountDetail/AccountHistoryList.swift (chip `.receipt`, filter, search, subtitle, `static func itemCount(_:)` used by Přehled too).
- Shared code touched: none. No new Swift files, so no `xcodegen generate` and project.pbxproj untouched. TransactionDetailView not touched.
- Simulated transaction ids start with `tx-term-`. Prices in baskets use `Decimal(string:)` so there is no Double rounding.
- How to test: Přehled > "Zaplatit u terminálu" > "Přiložit kartu k terminálu" > "Zobrazit účtenku". Then Přehled > Plus účet > Transakce > chip "S účtenkou", and search "banány".
- Half done: NOT built yet (written on Windows, no Xcode). First person on a Mac: build, click through the steps above, write any fix here.

### 2026-11-27 19:30 sefkuchar: receipt line items in transaction detail
- What: `TransactionDetailView` is no longer a stub. Blue header (avatar, merchant, signed amount, date), then the Účtenka card, then Podrobnosti (date, category, status, card, account, counterparty, VS, messages).
  Účtenka card: store and branch, every item with "qty unit × unit price" and line total, Celkem with item count, VAT recap table (Sazba DPH / Základ / DPH), card used, receipt number, terminal id, pokladna, "Sdílet účtenku" share button (plain text).
  Card payments without a receipt (online: Spotify, Bolt, Rohlik.cz, ...) show a hint "Účtenka není k dispozici".
- Why: our demo moment. You tap the card on the terminal, the terminal sends the items, the judge taps the payment in the app and sees exactly what was bought and for how much.
- Files: ios/George/Features/TransactionDetail/TransactionDetailView.swift (whole screen, plus `ReceiptCard`, `ReceiptItemRow`, private `ReceiptDivider`), ios/George/Data/MockData.json (added `"receipt"` to 8 in-store card payments: tx-001 Albert, tx-002 Costa Coffee, tx-004 Menza VŠE, tx-005 Lidl, tx-012 dm drogerie, tx-014 Billa, tx-018 McDonald's, tx-030 Decathlon).
- Shared code touched (additive only): Models/Models.swift added `Receipt`, `ReceiptItem`, `Receipt.VatLine`, `Decimal.rounded2`, and `var receipt: Receipt? = nil` on `Transaction` (last field, default nil, so every existing init still compiles). Data/BankStore.swift: `SeedTransaction` got optional `receipt` and it is passed into `Transaction`.
- Data rule: receipt prices include VAT, line total = quantity × unitPrice rounded to haléře, and the items must add up exactly to `-amount` of the transaction. All 8 were checked by script. `Receipt.total` is computed, not stored. Food and restaurants are 12 %, drogerie, beer and sport goods 21 %.
- No new Swift files were added on purpose (no `xcodegen generate` needed, project.pbxproj untouched). The planned `Features/Receipts` folder is not used, everything lives in TransactionDetail.
- How to test: Xcode preview at the bottom of TransactionDetailView.swift (opens tx-001 Albert), or in the app tap any of the 8 transactions above.
- Lukas, for Prehled / AccountDetail: rows should push the detail with `NavigationLink(value: Route.transaction(tx.id)) { GTransactionRow(transaction: tx) }`. Until those screens are built there is no tap path in the app, only the preview. Optional: show a small "Účtenka" icon in the row when `tx.receipt != nil`.
- Half done: NOT built yet. Written on Windows without Xcode, so nobody has compiled it. First person on a Mac: run the build check from section 3, open the preview, fix any compile error and write it here.

### 2026-11-27 Lukas: base George app
- What: XcodeGen project, design system, models, mock data, all tabs and flows.
- Files: `ios/**`, `PLAN.md`, `MODELS.md`, `.gitignore`
- How to test: run on simulator, log in with any 5 digits, open each tab, send a payment, block a card.
- Half done: nothing known.
