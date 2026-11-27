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
| Features/Receipts, Features/TransactionDetail (taken over from Lukas, approved by the human), receipt fields in Models/Data | sefkuchar | doing | sefkuchar/receipts |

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

### 2026-11-27 Lukas: base George app
- What: XcodeGen project, design system, models, mock data, all tabs and flows.
- Files: `ios/**`, `PLAN.md`, `MODELS.md`, `.gitignore`
- How to test: run on simulator, log in with any 5 digits, open each tab, send a payment, block a card.
- Half done: nothing known.
