# ARVION — Design → Implementation Map

Every approved design element and where it is implemented. File paths are
relative to the project root.

## 1. Brand assets

| Approved asset / design | Flutter implementation |
|---|---|
| Light-mode logo lockup | `BrandLogo` in `lib/core/branding/brand_logo.dart` (symbol asset + wordmark) |
| Dark-mode logo lockup | Same widget; symbol selected from `Theme.of(context).brightness` |
| Symbol-only, light (`#007BFF`) | `BrandAssets.symbolLight` → `BrandMark` |
| Symbol-only, dark (`#4DA6FF`) | `BrandAssets.symbolDark` → `BrandMark` |
| App icon tile | `BrandAssets.appIcon` / `appIconDark` |
| Light palette chips | `AppPalette.light` in `lib/core/theme/app_palette.dart` |
| Dark palette chips | `AppPalette.dark` |
| Type samples (EN + BN) | `AppTheme` text theme, `ArvionSans` / `ArvionSansBengali` |
| "Instant, automatic update" logo switch | `BrandLogo`/`BrandMark` resolve brightness at build time; theme changes rebuild them |

## 2. Windows desktop (1920 × 1080 reference)

| Approved design region | Implementation |
|---|---|
| Left sidebar with brand lockup, grouped nav (Overview / Sales / Masters / Menu), active pill | `_Sidebar` + `_SidebarItem` in `lib/app/app_shell.dart` |
| Collapsible sidebar | `AppShell` `_collapsed` state with icon-only rail |
| Top bar: global search, Quick Actions, notifications, avatar | `_TopBar`, `_QuickActionsButton`, `GlobalSearchDialog` |
| Dashboard KPI row (Sales, Purchase, Profit, Dues) | `StatTile` grid in `lib/features/dashboard/dashboard_screen.dart` |
| Sales trend chart (area + line) | `lib/features/dashboard/widgets/sales_trend_chart.dart` (`CustomPainter`) |
| Recent transactions card | Dashboard screen, list built from `SalesRepository`/`PurchasesRepository` |
| Low-stock alerts card | Dashboard screen, `InventoryRepository.lowStock()` |
| Data tables with tinted header strip | `DataTableView` in `lib/shared/widgets/data_table.dart` |
| Page header with action buttons | `PageHeader` |
| Forms in dialogs | `AppFormDialog` + `AppTextField` / `AppMoneyField` / `AppDropdown` / `AppDateField` |
| Status badges (paid/partial/unpaid) | `StatusChip` + `StatusChip.colorOf` |

## 3. Android (360 × 800 reference)

| Approved design region | Implementation |
|---|---|
| Bottom navigation | `_MobileNav` in `app_shell.dart` (Dashboard, Sales, Products, Reports, More) |
| "More" section | `MoreScreen` listing the remaining modules |
| Mobile dashboard cards | `ResponsiveGrid` + `StatTile` (2 columns below 720 px) |
| Quick actions | Top bar quick-action sheet and dashboard buttons |
| Lists instead of tables | `DataTableView` card branch below 900 px |
| Touch-friendly forms | `FieldRow` stacks fields below 400 px; dialogs use full-width inputs |
| Bottom-sheet style actions | `showModalBottomSheet` for quick actions on phones |

## 4. Design-system components

| Approved component | Implementation |
|---|---|
| Primary / secondary buttons | `FilledButton`, `OutlinedButton` themed in `AppTheme` |
| Input fields | `AppTextField`, `AppMoneyField`, `AppNumberField` |
| Dropdowns | `AppDropdown` |
| Search box | `SearchBox` |
| Status badges | `StatusChip` |
| Stat tile | `StatTile` |
| Table row | `DataTableView` desktop rows |
| Card | `ArvionCard` |
| Empty state | `EmptyState` |
| Loading | `LoadingState` (+ `LinearProgressIndicator` in long operations) |
| Error state | `ErrorState` with retry |
| Dialog | `AppFormDialog`, `showConfirmDialog` |
| Snackbar | `showAppSnack` |
| Logo | `BrandLogo`, `BrandMark` |

## 5. Workflow prototypes

| Approved workflow | Implementation |
|---|---|
| 1. First-time setup: Welcome → Business info → Theme | `lib/features/onboarding/onboarding_screen.dart` (3 steps, creates Cash/Bank accounts) |
| 2. Create a sale: New Sale → Select Customer → Add Products → Record Payment | `SaleEditorScreen` (one screen, in the prototype's order) → `SaleDetailScreen` → `PaymentDialog` |
| 3. Generate a report: Reports → Select Report → Preview/Export | `ReportsScreen` with report picker, period chips, preview table, Print/PDF/CSV/XLSX |
| Theme switch panel (Light / Dark / System) | `SettingsScreen` → Appearance card, persisted in `business_profile.theme_mode` |

## 6. Screens not shown on the sheet

The sheet covers the dashboard and three workflows. The following screens are
required by the brief but are not drawn; they reuse the same components,
spacing scale and tokens:

Customers, Suppliers, Customer/Supplier detail, Products, Inventory, Sales list,
Sales detail, Purchases list/detail, Invoices, Payments, Expenses, Accounts,
Backup & restore, Settings, App lock.

Their layouts follow the sheet's card spacing (16/20 px padding), 14 px radii,
1 px borders, table styling and sidebar/top-bar chrome. This is recorded as a
derived design in `docs/DESIGN_FIDELITY_REPORT.md`.

## 7. Tokens used by the implementation

| Token | Where |
|---|---|
| Colours | `lib/core/theme/app_palette.dart` |
| Spacing, radii, sizes, breakpoints | `lib/core/theme/app_tokens.dart` |
| Text styles, component themes | `lib/core/theme/app_theme.dart` |
| Icons | Material Symbols/rounded icons closest to the sheet's glyphs (`Icons.*_rounded`, `*_outlined`) |
