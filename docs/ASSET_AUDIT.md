# ARVION — Asset Audit

Stage 3, Phase 1. This audit records every asset that was supplied, what was
extracted from it, and what is still missing. It was produced before any screen
code was written.

## 1. Supplied files

| File | Format | Dimensions | Contents |
|---|---|---|---|
| Stage 1 brand identity sheet (attachment 1) | WebP | 1024 × 559 | Light-mode and dark-mode halves: primary lockup, symbol-only variants, vertical wordmark, app icon, colour palette, "logo at sizes" row, coordinated-symbol adaptability panel |
| Stage 2 UI/UX sheet (attachment 2) | WebP | 1024 × 559 | Windows 1920×1080 dashboard (light + dark), Android 360×800 screen (light + dark), theme switch panel, design-system palette, typography samples, reusable component library, responsive-layout example, three workflow prototypes |

Both files are screenshots of the approved design boards rather than layered
source files. They are the authoritative visual reference.

## 2. What was extracted

Assets were **recovered from the supplied sheet**, not redrawn:

| Output | Size | Method | Used by |
|---|---|---|---|
| `assets/branding/shared/symbol_light.png` | 264 × 203 | Alpha recovery from a white-matte and a black-matte screenshot of the same artwork (`a = 1 − (Cw − Cb)/255`, `F = Cb/a`) | `BrandMark` in light theme, PDF header |
| `assets/branding/shared/symbol_dark.png` | 264 × 201 | Same two-matte recovery, dark half of the sheet | `BrandMark` in dark theme |
| `assets/icons/arvion_icon.png` | 226 × 227 | Cropped app-icon tile, white matte removed | Launcher icon source (light) |
| `assets/icons/arvion_icon_dark.png` | 226 × 227 | Cropped app-icon tile, dark half | Launcher icon source (dark) |

The extraction tooling is kept in the repository for reproducibility:

* `tools/asset_sheet.template.html` — places the sheet on an exact grid.
* `tools/compose-assets.ps1` — the two-matte alpha recovery (C#/System.Drawing,
  no external image tools).

`tools/asset_sheet.html` is generated (it embeds the sheet as base64) and is
listed in `.gitignore`.

## 3. Logo variants identified

| Variant | Where it appears on the sheet | Implementation |
|---|---|---|
| Full lockup, light | Top-left, blue symbol + dark navy wordmark | `BrandLogo` (symbol asset + wordmark text) |
| Full lockup, dark | Top-right, blue symbol + white wordmark | `BrandLogo` |
| Symbol only, light (#007BFF) | "Logo Variants" row | `BrandMark` / `BrandAssets.symbolLight` |
| Symbol only, dark (#4DA6FF) | "Logo Variants" row, dark half | `BrandMark` / `BrandAssets.symbolDark` |
| Vertical wordmark | Rotated "ARVION" sample | Not used in-app (no vertical surface in the approved UI) |
| App icon | Rounded blue tile | `BrandAssets.appIcon` / `appIconDark` |
| Monochrome symbol | Footer "Monochrome Variant" | Not shipped as a separate file; a single-colour tint is applied where a mono mark is needed |

## 4. Colours (sampled from the sheet)

| Token | Light | Dark |
|---|---|---|
| Primary | `#007BFF` | `#4DA6FF` |
| Secondary | `#34C759` | `#2D7D4B` |
| Accent | `#FF9500` | `#FF9500` |
| Background | `#F5F7FA` | `#0B0E14` (page), `#1E1E1E` (surface per sheet) |
| Surface | `#FFFFFF` | `#1E1E1E` |
| Wordmark ink | `#22305A` | `#FFFFFF` |

These values live only in `lib/core/theme/app_palette.dart`; no widget hardcodes
a brand colour.

## 5. Typography

The sheet specifies an Inter-like grotesque for Latin and a Bengali face for
Bangla. No font binaries were supplied, so:

| Asset | Source | Licence |
|---|---|---|
| `assets/fonts/NotoSans-Regular.ttf` | Noto Fonts (google/fonts release, hinted TTF) | SIL Open Font License 1.1 |
| `assets/fonts/NotoSans-SemiBold.ttf` | Same | OFL 1.1 |
| `assets/fonts/NotoSans-Bold.ttf` | Same | OFL 1.1 |
| `assets/fonts/NotoSansBengali-Regular.ttf` | Same | OFL 1.1 |
| `assets/fonts/NotoSansBengali-Bold.ttf` | Same | OFL 1.1 |

All five files were verified as valid TrueType (`00 01 00 00` magic). They are
bundled as `ArvionSans` / `ArvionSansBengali` in `pubspec.yaml`.

**Difference to note:** the wordmark in `BrandLogo` is set in the bundled
NotoSans Bold rather than the sheet's custom lettering, because the sheet is a
flat screenshot with no vector wordmark. The symbol (the part of the identity
that cannot be re-set in type) is the exact supplied artwork. See
`docs/DESIGN_FIDELITY_REPORT.md`.

## 6. Screens identified in the UI/UX sheet

| Region | Screens |
|---|---|
| Windows light | Dashboard (KPI row, sales trend, recent transactions, low-stock alerts) |
| Windows dark | Same dashboard, dark palette, dark logo |
| Android light | Dashboard with bottom navigation and quick actions |
| Android dark | Same, dark logo |
| Design system | Palette chips, type samples (EN/BN), buttons, form inputs, status badges, loading indicator, empty state, table row, stat tile |
| Theme switch | Light / Dark / System selector with "instant, automatic update" note |
| Workflow prototypes | 1. First-time setup (Welcome → Business info → Theme) 2. Create a sale (New Sale → Select Customer → Add Products → Record Payment) 3. Generate a report (Reports → Select Report → Preview/Export) |
| Responsive layout | Desktop split view (sidebar + content) next to a 360-wide phone view |

## 7. Missing or ambiguous assets

| Missing | Impact | Handling |
|---|---|---|
| Vector logo (SVG/AI) and the custom wordmark outlines | Wordmark is typeset, not the exact lettering | Documented; symbol is exact |
| Standalone app-icon export at multiple densities | Icons are single 226 px PNGs | `flutter_launcher_icons` can regenerate densities from these if desired; not required to build |
| Font binaries as used on the sheet | Latin/Bengali faces are Noto instead of the sheet's exact faces | Documented; metrics are close but not identical |
| Product photographs | Sheets show no product imagery | Product image is an optional path field; placeholder states used |
| Dark-mode app icon | Only the sheet's dark tile exists | Extracted as `arvion_icon_dark.png`, available but not yet wired to the launcher |
| Screen-by-screen tablet layouts | Sheet shows phone + desktop only | Tablet uses the desktop table breakpoints (≥ 900 px) — a derived layout, documented as such |

No asset was invented, and no supplied design was replaced. Where the sheet
does not define a screen (Customers, Products, Inventory, Settings …), the
layout follows the design system's components and spacing rather than a new
visual language.

## 8. Planned usage summary

| Asset | Consumer |
|---|---|
| `symbol_light.png` | Shell sidebar, lock screen, onboarding, PDF/print headers (light) |
| `symbol_dark.png` | Same surfaces in dark theme |
| `arvion_icon.png`, `arvion_icon_dark.png` | Windows/Android launcher icons (manual step; see BUILD_GUIDE) |
| Noto fonts | Entire UI, PDF, Excel/CSV output |
| Palette tokens | Every widget through `Theme.of(context)` / `context.palette` |
