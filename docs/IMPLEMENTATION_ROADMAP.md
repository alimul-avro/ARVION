# ARVION — Implementation Roadmap

The Stage 3 phases, what each produced, and the actual state. "Done (source)"
means the code exists in this repository; it does **not** mean it compiled here
(no Flutter SDK on the authoring PC).

| Phase | Scope | Output | State |
|---|---|---|---|
| 1 | Asset + environment audit | `docs/ASSET_AUDIT.md`, `docs/DESIGN_IMPLEMENTATION_MAP.md`, extracted PNG assets, environment findings | Done |
| 2 | Technical blueprint | `TECHNICAL_BLUEPRINT`, `ARCHITECTURE`, `DATABASE_SCHEMA`, `FEATURE_MATRIX`, `IMPLEMENTATION_ROADMAP` | Done |
| 3 | Project foundation | `pubspec.yaml`, theme tokens + theme, localization (EN/BN), branding widget, database DDL + executor, providers, router, shell | Done (source) |
| 4 | Core data modules | onboarding, business profile, customers, suppliers, products, categories, units | Done (source) |
| 5 | Inventory | stock ledger, adjustments, low stock, valuation, inventory report | Done (source) |
| 6 | Business operations | sales, purchases, returns, payments, expenses, invoices | Done (source) |
| 7 | Financial modules | accounts, transfers, cash-flow report, dues tracking | Done (source) |
| 8 | Documents and reports | PDF service (invoice, bill, statement, report), CSV/XLSX export, nine reports | Done (source) |
| 9 | Backup and restore | portable ZIP, manifest + checksum, inspection, restore with safety copy | Done (source) |
| 10 | UI completion | desktop + mobile layouts, light/dark/system, EN/BN, empty/loading/error states | Done (source) |
| 11 | Testing and source verification | 8 scripts, unit/database/widget/PDF/integration tests, this documentation | Tests written; **not executed** |

## Ordered task list on the destination PC

1. `scripts\Check-Environment.ps1` — confirm Flutter, JDK, Android SDK, VS C++.
2. `scripts\Setup-Project.ps1` — generate `windows\` and `android\`, `pub get`.
3. `scripts\Get-Dependencies.ps1` — commit the resulting `pubspec.lock`.
4. `scripts\Analyze-Project.ps1` — fix analyzer findings (expect some on first
   run; none have been checked here).
5. `scripts\Run-Tests.ps1` — unit/database/widget/PDF tests.
6. `scripts\Run-Tests.ps1 -Integration` — the 14-step flow including backup and
   restore.
7. `flutter run -d windows` — visually compare against the approved designs and
   complete `docs/DESIGN_FIDELITY_REPORT.md` (screenshot rows).
8. Generate a Bengali invoice PDF and inspect the shaping; update
   `docs/PDF_EXPORT.md` §5.
9. `scripts\Build-Windows.ps1`, `scripts\Build-Android.ps1`.
10. `scripts\Verify-Source.ps1` before handing the project on.

## Known gaps to schedule next

| Item | Priority | Notes |
|---|---|---|
| First compile + analyzer clean-up | Blocker | Nothing has been compiled |
| Verify the 25 placeholders in `ProfileRepository.save` | High | Written by hand; a mismatch fails only when saving settings |
| Guided import wizard (map → validate → dedupe → commit) | Medium | Reader exists; UI does not |
| Product image picker | Low | DB field exists |
| Dedicated receipt PDF per payment | Low | Invoice PDF covers the common case |
| Quotations | Medium | Not implemented |
| Multi-user roles/permissions | Low | Architecture keeps the door open; single local user today |
| `flutter_launcher_icons` config for the approved icon | Low | Assets extracted, config not added |
| Bengali PDF visual validation | Blocker for the PDF claim | Cannot be done without a PDF viewer + fonts on the run machine |
