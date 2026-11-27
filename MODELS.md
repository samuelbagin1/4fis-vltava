# MODELS.md (rules for every AI model and every human on this repo)

Works for any AI coding assistant or chat model, and for a human typing.
If you are an AI model, follow these rules exactly. If you are a human, paste
"Read MODELS.md and PLAN.md first and follow them" at the top of your prompt.

## 1. Before you write code

1. Read `PLAN.md` fully. It is the source of truth for goal, project map, owners and decisions.
2. `git checkout ios-app && git pull`, then create your branch: `git checkout -b <name>/<feature>`.
3. Claim your area in the PLAN.md ownership board (section 5). Use the claim template below.
4. Check that no other row owns the files you plan to touch. If one does, stop and ask the human.
5. Commit and push the claim right away so teammates see it: `git add PLAN.md && git commit -m "docs: claim <area>" && git push -u origin HEAD`.

## 2. While you work

- Stay inside the folders you claimed. Need a change in shared code (`DesignSystem/`, `Models/`, `Data/`, `App/`)?
  Keep it small and additive (new function, new field with a default), never rename or delete something others use.
- Use the design system. Colors `Color.g*`, fonts `Font.g*`, spacing `GSpacing.*`, radii `GRadius.*`,
  components like `GCard`, `GPrimaryButton`, `GPillButton`, `GAmountText`, `GTransactionRow`, `GHeader`.
  Never type a hex color, a font name or a magic corner radius in a feature view.
- All fake data goes in `ios/George/Data/MockData.json`. Access it only through `BankStore`.
- Text the user sees is in Czech, written the way George writes it ("Nová platba", "Přehled", "Zůstatek").
- Money is `Decimal`, formatted with `Money.format` (Czech style `−1 249,00 Kč`). Never `Double` for money.
- New Swift files: put them in the right `Features/<Area>/` folder, then run `cd ios && xcodegen generate`.
- Never hand-edit `ios/George.xcodeproj/project.pbxproj`. Never reformat or reorder files you did not change.
- No real Česká spořitelna logos, icons, fonts or screenshots in the repo. No real credentials, account numbers or customer data.

## 3. Before you say "done"

1. Build passes:
   ```sh
   cd ios && xcodegen generate && xcodebuild -project George.xcodeproj -scheme George \
     -destination 'generic/platform=iOS Simulator' build | tail -3
   ```
   It must end with `** BUILD SUCCEEDED **`.
2. Run it in the simulator and click through what you changed.
3. Add a change-log entry to PLAN.md section 8, on top, using the template below. Be detailed:
   another model must be able to continue your work from the entry alone.
4. Update your row in the ownership board (status `done`, or `doing` with what is left).
5. Commit with explicit paths (`git add path/one path/two`, never `git add .`), short Conventional Commits subject
   (`feat: receipt line items`), no tool or AI names in the message. Push your branch, then merge into `ios-app`.

## 4. Editing PLAN.md without conflicts

- Append only. Add your rows and entries, never rewrite or delete another person's text.
- Change-log entries go at the top of section 8. Decisions go at the bottom of the section 7 table.
- Keep one blank line between entries so git can merge parallel additions.
- Merge conflict in PLAN.md: keep both sides, newest entry first. Never pick one side and drop the other.
- Two areas overlap, or the plan seems wrong? Write it as an `open` row in section 7 and ask the human. Do not silently change the plan.

## 5. Templates

### Claim (ownership board row)

```
| Features/Receipts | Samuel | doing | samuel/receipts |
```

### Change-log entry

```
### 2026-11-28 08:15 Samuel: receipt line items in transaction detail
- What: TransactionDetail shows receipt items with warranty badge.
- Why: our demo moment, judge sees items after a card payment.
- Files: ios/George/Features/Receipts/ReceiptView.swift, ios/George/Data/MockData.json (added "items" to 3 transactions)
- Shared code touched: Models/Transaction.swift, added optional `items: [ReceiptItem]?` (default nil)
- How to test: Přehled > Plus účet > tap "Albert" > scroll to Účtenka.
- Half done: split button is visible but does nothing yet.
```

### Decision

```
| 2026-11-28 08:20 | Samuel | Receipts are stored on Transaction, not in a separate store |
```

## 6. If something breaks

- Build fails in a file you did not touch: pull again, someone may have fixed it. Otherwise tell its owner, do not rewrite their file.
- `project.pbxproj` conflict: accept either side, run `xcodegen generate`, commit the result.
- Signing error on device: pick your own Team in Xcode. Do not commit team or bundle id changes.
