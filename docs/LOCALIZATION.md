# ARVION — Localization

## 1. Approach

Localization is hand-written — no `intl`, no ARB files, no code generation:

```
lib/core/localization/
  app_localizations.dart     AppLocalizations, delegate, month/weekday names, context.l10n
  translations_en.dart       const Map<String, String> kEnglish
  translations_bn.dart       const Map<String, String> kBangla
```

`AppLocalizations.of(context).t('invoices.title')` returns the current language's
string, falling back to English and finally to the key itself (so a missing key
is visible, never a crash). `context.tr('key')` is a shorthand.

`MaterialApp` receives `locale`, `supportedLocales` (`en`, `bn`) and the
delegate, plus the Flutter material/widgets/cupertino delegates for built-in
widget text (date picker, dialogs).

## 2. Keys

There are **525 keys** in each table, in parity (verified by
`tools/check-keys.ps1`). Naming is `area.thing`:

```
nav.*, app.*, common.*, dashboard.*, customers.*, suppliers.*, products.*,
inventory.*, sales.*, purchases.*, payments.*, expenses.*, accounts.*,
reports.*, settings.*, backup.*, doc.*, errors.*, import.*, status.*
```

Keys are never displayed; only values are.

Dynamic keys: `status.${status}` (paid/partial/unpaid) and `reports.${kind}`
(sales, purchases, expenses, profit, dues, inventory, payments, cashFlow,
productPerformance). Both have every concrete key in the tables — the checker
cannot see them through string interpolation, so it reports the template only.

## 3. Language switching

* Stored in `business_profile.locale` (`en` / `bn`).
* Applied by `MaterialApp.locale` through `localeProvider`.
* Settings → Appearance → Language switches instantly, no restart; the choice is
  persisted by `ProfileController.setLocale`.

## 4. Numbers, money and dates

Money is formatted by `MoneyFormat` (integer minor units, thousands separators,
configured decimals) — deliberately independent of the locale, so amounts read
the same in both languages. Dates use `DateFormats` with month names supplied by
`AppLocalizations.shortMonths` / `month()` / `weekday()`, giving Bangla month
names in the UI and in reports.

Bangla digits are **not** used for amounts. This is a deliberate choice: financial
values stay in Latin digits for consistency with statements and exports.

## 5. Fonts

`ArvionSans` (Noto Sans) for Latin, `ArvionSansBengali` (Noto Sans Bengali) for
Bangla, both bundled. The theme's `fontFamilyFallback` includes the Bengali face
so mixed strings (a Bangla customer name next to an English label) render.

## 6. Adding a string

1. Add the key to `translations_en.dart` **and** `translations_bn.dart`.
2. Use `l10n.t('your.key')` in the widget (get `l10n` via
   `AppLocalizations.of(context)`).
3. Run `powershell -File tools/check-keys.ps1` to confirm parity.

Never hardcode a user-visible English string in a widget; the checker only finds
keys, not literals, so review is still required.

## 7. Adding a language

1. Create `translations_xx.dart` with the same keys.
2. Add the map to `AppLocalizations._table`, the locale to `supportedLocales`,
   and month/weekday lists.
3. Add the language option to the Settings appearance card.

## 8. PDF language

`DocumentPdfService` builds its own `AppLocalizations(profile.locale)`, so a
document is generated in the business's chosen language regardless of the current
screen. See `docs/PDF_EXPORT.md` §5 for the Bengali shaping caveat.
