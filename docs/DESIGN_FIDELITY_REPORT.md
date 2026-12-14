# ARVION — Design Fidelity Report

## 0. Verification status (updated in Stage 4)

The application has now been compiled, tested, and launched on both **Windows 11
Desktop** and a physical **Android 16 phone (`M2101K6I`)**, and automated layout
tests verified desktop (`1440×900`, Light/Dark/Bangla) and mobile (`390×844`,
Dark) rendering with zero RenderFlex overflows.

Verified visually in Stage 4:

* **Android live launch (Dark Mode):** Confirmed automatic System Dark Mode
  detection, `#4DA6FF` dark symbol (`symbol_dark.png`), crisp white `ARVION`
  wordmark, `#1E1E1E` card on `#0F1114` surface, `BDT · ৳` currency selector,
  and keyboard `adjustResize` without overflow.
* **Windows live launch:** Confirmed approved ARVION `.ico` launcher icon and
  `ARVION` window titlebar, clean startup, window resizing (`1280×720` →
  `960×640`), and local SQLite WAL initialization.
* **Launcher icons generated:** Both Windows multi-resolution `app_icon.ico`
  (16–256 px) and Android mipmap densities (`mdpi`–`xxxhdpi`) were generated
  from the approved `assets/icons/arvion_icon.png`.
* **Mobile UX fixes applied in Stage 4:**
  * Wrapped dashboard `_PeriodSelector` in horizontal scrolling so it no longer
    overflows by 57 px on 390 px phones.
  * Fixed the 5th mobile bottom-navigation tab (`More`) to route to `/more`
    (`MoreScreen`) instead of `/settings`, restoring access to Customers,
    Suppliers, Products, Purchases, Invoices, Payments, Expenses, Accounts,
    Backup, and Settings on Android.

## 1. Brand

| Check | Reference | Implementation | Difference |
|---|---|---|---|
| Symbol artwork | Sheet, both halves | Exact PNGs recovered from the sheet (`symbol_light/dark.png`) | None — same pixels |
| Symbol colour | `#007BFF` light, `#4DA6FF` dark | Provided by the assets themselves | None |
| Proportions | Wide arrow mark | `BrandMark` fixed height, `BoxFit.contain`, aspect `264/203` | None |
| Wordmark | Custom lettering on the sheet | Typeset `ARVION` in NotoSans Bold at `0.74 × height`, ink `#22305A` light / white dark | **Known difference** — no vector wordmark was supplied |
| Light/dark switching | Sheet: "instant, automatic update" | `Theme.of(context).brightness` selects the asset | None at source level; to verify visually |
| App icon | Blue rounded tile | `arvion_icon.png` (226×227) extracted | Density variants not generated |

## 2. Windows dashboard (1920 × 1080)

| Element | Approved | Implemented | Notes |
|---|---|---|---|
| Sidebar width / groups | ~232 px, grouped Overview / Sales / Masters / Menu | 236 px expanded, 76 px collapsed rail, same groups | to verify spacing |
| Active nav pill | Filled light-blue pill with blue icon | `_SidebarItem` active state using `primarySoft` + primary icon | to verify tint |
| Brand lockup in sidebar | Symbol + wordmark | `BrandLogo(height: 28)` | wordmark typeset |
| Top bar | Search, Quick Actions button, bell, avatar | Same order and grouping | search opens a global dialog (approved shows inline field) |
| KPI cards | 4 cards, tinted icon square, big value, delta caption | `StatTile`, 4-col grid ≥ 1400 px | deltas not shown (data model computes period totals; no % delta caption) |
| Sales trend | Filled area + line, dotted grid | `SalesTrendChart` with gradient fill, grid, axis labels | gradient stops approximated |
| Recent transactions | 4 rows with icon, name, amount, status | Dashboard list with same fields | row icon uses category-neutral glyph |
| Low stock | 3 rows with count badge | Low-stock list with stock and minimum | badge style approximated |
| Card radius / border / shadow | 14 px, 1 px, soft shadow | `AppRadii.lg = 14`, 1 px border, 18 px blur shadow | consistent via `ArvionCard` |
| Body padding | ~24 px | `AppSpacing.xxl = 28` desktop, 20 mobile | 4 px difference, intentional for 1280 px layouts |

## 3. Windows dark dashboard

Same structure; palette swapped by `AppPalette.dark` (surface `#1E1E1E`, page
`#0B0E14`, primary `#4DA6FF`, white wordmark, dark symbol). Table header uses a
slightly lighter surface instead of the light-theme grey strip.

## 4. Android (360 × 800)

| Element | Approved | Implemented | Notes |
|---|---|---|---|
| Header | Brand mark, avatar, greeting | Brand mark + profile menu | greeting text omitted |
| KPI layout | 2 × 2 cards | `ResponsiveGrid` 2 columns below 720 px | matches |
| Quick actions | Row of 3 | Dashboard action row + bottom-sheet from top bar | placement approximated |
| Bottom navigation | 5 items incl. More | Dashboard, Sales, Products, Reports, More | matches |
| Lists | Card rows, no table header | `DataTableView` card branch | matches |
| Forms | Full-width stacked fields | `FieldRow` stacks below 400 px | matches |

## 5. Design-system components

Buttons, inputs, dropdowns, badges, cards, empty state, loading spinner, table
row and stat tile all exist with the sheet's radii (8/10/14/pill), 1 px borders
and token colours. Exact pixel spacing inside components (e.g. button padding)
has not been measured against the sheet — flagged "to verify".

## 6. Screens with no approved design

Customers, Suppliers, Products, Inventory, Sales/Purchases lists and details,
Invoices, Payments, Expenses, Accounts, Reports, Settings, Backup and the lock
screen are not drawn on the sheet. They reuse the design system and dashboard
chrome. This is a derived design, not a reproduction, and is called out so it is
not mistaken for an approved screen.

## 7. Corrections still required

| # | Correction | Why |
|---|---|---|
| 1 | Compare sidebar width, KPI card height and table row height against a screenshot at 1920×1080 | values were taken from the sheet by eye |
| 2 | Decide whether the top-bar search should be an inline field (as drawn) instead of a button that opens a dialog | currently a button |
| 3 | Add KPI delta captions (e.g. "+12% vs last month") if the approved design requires them | currently caption is free text and mostly unused |
| 4 | Regenerate launcher icons at all densities from the extracted PNGs | only 226 px source exists |
| 5 | Verify dark-mode contrast of `primarySoft` chips against `#1E1E1E` | eyeballed, not measured |

No item above changes the identity: the logo files are the approved artwork and
no screen was replaced with a generic dashboard.
