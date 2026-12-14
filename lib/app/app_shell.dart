import 'package:drift/drift.dart' show Variable;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/branding/brand_logo.dart';
import '../core/database/app_database.dart';
import '../core/localization/app_localizations.dart';
import '../core/providers.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/money.dart';
import '../shared/layout/responsive.dart';

/// One sidebar entry.
class NavEntry {
  const NavEntry({
    required this.labelKey,
    required this.icon,
    required this.path,
    this.groupKey,
  });

  final String labelKey;
  final IconData icon;
  final String path;
  final String? groupKey;
}

const List<NavEntry> kNavEntries = <NavEntry>[
  NavEntry(labelKey: 'nav.dashboard', icon: Icons.grid_view_rounded, path: '/dashboard'),
  NavEntry(
    labelKey: 'nav.sales',
    icon: Icons.point_of_sale_rounded,
    path: '/sales',
    groupKey: 'nav.groups.sales',
  ),
  NavEntry(labelKey: 'nav.invoices', icon: Icons.receipt_long_rounded, path: '/invoices'),
  NavEntry(labelKey: 'nav.payments', icon: Icons.payments_rounded, path: '/payments'),
  NavEntry(labelKey: 'nav.expenses', icon: Icons.trending_down_rounded, path: '/expenses'),
  NavEntry(
    labelKey: 'nav.products',
    icon: Icons.inventory_2_rounded,
    path: '/products',
    groupKey: 'nav.groups.masters',
  ),
  NavEntry(labelKey: 'nav.customers', icon: Icons.people_alt_rounded, path: '/customers'),
  NavEntry(labelKey: 'nav.suppliers', icon: Icons.local_shipping_rounded, path: '/suppliers'),
  NavEntry(labelKey: 'nav.purchases', icon: Icons.shopping_bag_rounded, path: '/purchases'),
  NavEntry(
    labelKey: 'nav.inventory',
    icon: Icons.warehouse_rounded,
    path: '/inventory',
    groupKey: 'nav.groups.menu',
  ),
  NavEntry(labelKey: 'nav.accounts', icon: Icons.account_balance_rounded, path: '/accounts'),
  NavEntry(labelKey: 'nav.reports', icon: Icons.insights_rounded, path: '/reports'),
  NavEntry(labelKey: 'nav.settings', icon: Icons.settings_rounded, path: '/settings'),
  NavEntry(labelKey: 'nav.backup', icon: Icons.backup_rounded, path: '/backup'),
];

/// Application chrome: collapsible sidebar + top bar on desktop (the approved
/// 1920x1080 layout), bottom navigation and a "More" sheet on Android.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  bool _collapsed = false;

  @override
  Widget build(BuildContext context) {
    if (context.isDesktop) {
      return Scaffold(
        body: Row(
          children: <Widget>[
            _Sidebar(
              collapsed: _collapsed,
              location: widget.location,
              onToggle: () => setState(() => _collapsed = !_collapsed),
            ),
            Expanded(
              child: Column(
                children: <Widget>[
                  _TopBar(location: widget.location),
                  Expanded(child: ClipRect(child: widget.child)),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return _MobileShell(location: widget.location, child: widget.child);
  }
}

// -----------------------------------------------------------------------------
// Sidebar
// -----------------------------------------------------------------------------
class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.collapsed,
    required this.location,
    required this.onToggle,
  });

  final bool collapsed;
  final String location;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final AppLocalizations l10n = AppLocalizations.of(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: collapsed ? AppSizes.sidebarCollapsed : AppSizes.sidebarExpanded,
      decoration: BoxDecoration(
        color: palette.sidebar,
        border: Border(right: BorderSide(color: palette.border)),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              height: AppSizes.topBarHeight,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: collapsed ? 14 : 18),
                child: Row(
                  children: <Widget>[
                    if (collapsed)
                      const BrandMark(height: 26)
                    else
                      const BrandLogo(height: 28),
                    const Spacer(),
                    if (!collapsed)
                      IconButton(
                        onPressed: onToggle,
                        icon: const Icon(Icons.menu_open_rounded, size: 18),
                        tooltip: 'Collapse',
                      ),
                  ],
                ),
              ),
            ),
            if (collapsed)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: IconButton(
                  onPressed: onToggle,
                  icon: const Icon(Icons.menu_rounded, size: 18),
                  tooltip: 'Expand',
                ),
              ),
            Divider(height: 1, color: palette.divider),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.md,
                ),
                children: _navChildren(context, l10n, palette),
              ),
            ),
            Divider(height: 1, color: palette.divider),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: collapsed
                  ? const SizedBox.shrink()
                  : Row(
                      children: <Widget>[
                        Icon(Icons.cloud_off_rounded,
                            size: 15, color: palette.textSecondary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            l10n.t('app.offline'),
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(fontSize: 10.5),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _navChildren(
    BuildContext context,
    AppLocalizations l10n,
    AppPalette palette,
  ) {
    final List<Widget> children = <Widget>[];
    String? currentGroup;
    for (final NavEntry entry in kNavEntries) {
      if (!collapsed && entry.groupKey != null && entry.groupKey != currentGroup) {
        currentGroup = entry.groupKey;
        children.add(
          Padding(
            padding: const EdgeInsets.only(
              left: AppSpacing.md,
              top: AppSpacing.md,
              bottom: AppSpacing.xs,
            ),
            child: Text(
              l10n.t(entry.groupKey!),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    letterSpacing: 0.7,
                    color: palette.textDisabled,
                  ),
            ),
          ),
        );
      }
      children.add(
        _SidebarItem(
          entry: entry,
          collapsed: collapsed,
          selected: _isSelected(entry.path, location),
          onTap: () => context.go(entry.path),
        ),
      );
    }
    return children;
  }

  static bool _isSelected(String path, String location) {
    if (path == '/dashboard') return location == path;
    return location == path || location.startsWith('$path/');
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.entry,
    required this.collapsed,
    required this.selected,
    required this.onTap,
  });

  final NavEntry entry;
  final bool collapsed;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final String label = AppLocalizations.of(context).t(entry.labelKey);
    final Color foreground = selected ? palette.primary : palette.textSecondary;

    final Widget content = Container(
      height: 38,
      margin: const EdgeInsets.only(bottom: 2),
      padding: EdgeInsets.symmetric(horizontal: collapsed ? 0 : AppSpacing.md),
      decoration: BoxDecoration(
        color: selected ? palette.primarySoft : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadii.sm),
      ),
      child: Row(
        mainAxisAlignment:
            collapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
        children: <Widget>[
          Icon(entry.icon, size: 17, color: foreground),
          if (!collapsed) ...<Widget>[
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      color: foreground,
                    ),
              ),
            ),
          ],
        ],
      ),
    );

    return Tooltip(
      message: collapsed ? label : '',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.sm),
        child: content,
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Top bar
// -----------------------------------------------------------------------------
class _TopBar extends ConsumerWidget {
  const _TopBar({required this.location});

  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = context.palette;
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Container(
      height: AppSizes.topBarHeight,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(bottom: BorderSide(color: palette.border)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: GestureDetector(
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (BuildContext context) => const _GlobalSearchDialog(),
                  ),
                  child: AbsorbPointer(
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: l10n.t('app.searchHint'),
                        prefixIcon: const Icon(Icons.search_rounded, size: 18),
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                        fillColor: palette.background,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          const _QuickActionsButton(),
          const SizedBox(width: AppSpacing.sm),
          IconButton(
            tooltip: l10n.t('app.notifications'),
            onPressed: () => context.go('/inventory'),
            icon: const Icon(Icons.notifications_none_rounded, size: 20),
          ),
          const SizedBox(width: AppSpacing.xs),
          const _Avatar(),
        ],
      ),
    );
  }
}

class _QuickActionsButton extends StatelessWidget {
  const _QuickActionsButton();

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return MenuAnchor(
      alignmentOffset: const Offset(0, 6),
      menuChildren: <Widget>[
        MenuItemButton(
          leadingIcon: const Icon(Icons.point_of_sale_rounded, size: 17),
          onPressed: () => context.go('/sales/new'),
          child: Text(l10n.t('sales.new')),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.shopping_bag_rounded, size: 17),
          onPressed: () => context.go('/purchases/new'),
          child: Text(l10n.t('purchases.new')),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.trending_down_rounded, size: 17),
          onPressed: () => context.go('/expenses'),
          child: Text(l10n.t('expenses.add')),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.payments_rounded, size: 17),
          onPressed: () => context.go('/payments'),
          child: Text(l10n.t('payments.record')),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
          onPressed: () => context.go('/customers'),
          child: Text(l10n.t('customers.add')),
        ),
      ],
      builder: (BuildContext context, MenuController controller, Widget? child) {
        return OutlinedButton.icon(
          onPressed: () =>
              controller.isOpen ? controller.close() : controller.open(),
          icon: const Icon(Icons.bolt_rounded, size: 16),
          label: Text(l10n.t('app.quickActions')),
        );
      },
    );
  }
}

class _Avatar extends ConsumerWidget {
  const _Avatar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = context.palette;
    final String name = ref.watch(profileValueProvider).displayName;
    final String initials = name.trim().isEmpty
        ? 'A'
        : name.trim().split(RegExp(r'\s+')).take(2).map((String part) => part[0].toUpperCase()).join();
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.primarySoft,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        initials,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: palette.primary,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Global search
// -----------------------------------------------------------------------------
class _GlobalSearchDialog extends ConsumerStatefulWidget {
  const _GlobalSearchDialog();

  @override
  ConsumerState<_GlobalSearchDialog> createState() => _GlobalSearchDialogState();
}

class _GlobalSearchDialogState extends ConsumerState<_GlobalSearchDialog> {
  List<Map<String, Object?>> _results = <Map<String, Object?>>[];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _search('');
  }

  Future<void> _search(String value) async {
    setState(() {
      _loading = true;
    });
    final AppDatabase db = ref.read(databaseProvider);
    final String like = '%${value.trim()}%';
    final List<Map<String, Object?>> results = <Map<String, Object?>>[];
    if (value.trim().isEmpty) {
      results.addAll(await db.selectRows(
        'SELECT id, name FROM customers ORDER BY updated_at DESC LIMIT 5',
      ).then((List<Map<String, Object?>> rows) => rows.map((Map<String, Object?> r) => <String, Object?>{...r, 'kind': 'customer'}).toList()));
      results.addAll(await db.selectRows(
        'SELECT id, name FROM products ORDER BY updated_at DESC LIMIT 5',
      ).then((List<Map<String, Object?>> rows) => rows.map((Map<String, Object?> r) => <String, Object?>{...r, 'kind': 'product'}).toList()));
    } else {
      results.addAll(await db.selectRows(
        'SELECT id, name FROM customers WHERE name LIKE ? OR IFNULL(phone, \'\') LIKE ? LIMIT 5',
        variables: <Variable<Object>>[Variable<String>(like), Variable<String>(like)],
      ).then((List<Map<String, Object?>> rows) => rows.map((Map<String, Object?> r) => <String, Object?>{...r, 'kind': 'customer'}).toList()));
      results.addAll(await db.selectRows(
        'SELECT id, name FROM products WHERE name LIKE ? OR IFNULL(sku, \'\') LIKE ? LIMIT 5',
        variables: <Variable<Object>>[Variable<String>(like), Variable<String>(like)],
      ).then((List<Map<String, Object?>> rows) => rows.map((Map<String, Object?> r) => <String, Object?>{...r, 'kind': 'product'}).toList()));
      results.addAll(await db.selectRows(
        'SELECT id, invoice_no AS name FROM sales WHERE invoice_no LIKE ? LIMIT 5',
        variables: <Variable<Object>>[Variable<String>(like)],
      ).then((List<Map<String, Object?>> rows) => rows.map((Map<String, Object?> r) => <String, Object?>{...r, 'kind': 'sale'}).toList()));
    }
    if (!mounted) return;
    setState(() {
      _results = results;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Dialog(
      alignment: Alignment.topCenter,
      insetPadding: const EdgeInsets.only(top: 90, left: 24, right: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 460),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: TextField(
                autofocus: true,
                onChanged: _search,
                decoration: InputDecoration(
                  hintText: l10n.t('app.searchHint'),
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                ),
              ),
            ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: LinearProgressIndicator(minHeight: 2),
              ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: <Widget>[
                  for (final Map<String, Object?> row in _results)
                    ListTile(
                      dense: true,
                      leading: Icon(
                        switch (row['kind']) {
                          'product' => Icons.inventory_2_outlined,
                          'sale' => Icons.receipt_long_rounded,
                          _ => Icons.person_outline_rounded,
                        },
                        size: 18,
                      ),
                      title: Text('${row['name']}'),
                      subtitle: Text('${row['kind']}'.toUpperCase()),
                      onTap: () {
                        Navigator.of(context).pop();
                        switch (row['kind']) {
                          case 'customer':
                            context.go('/customers/${row['id']}');
                          case 'product':
                            context.go('/products');
                          case 'sale':
                            context.go('/sales/${row['id']}');
                        }
                      },
                    ),
                  if (!_loading && _results.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.xxl),
                      child: Text(
                        l10n.t('common.noData'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Mobile shell
// -----------------------------------------------------------------------------
class _MobileShell extends StatelessWidget {
  const _MobileShell({required this.location, required this.child});

  final String location;
  final Widget child;

  static const List<NavEntry> _tabs = <NavEntry>[
    NavEntry(labelKey: 'nav.dashboard', icon: Icons.grid_view_rounded, path: '/dashboard'),
    NavEntry(labelKey: 'nav.sales', icon: Icons.point_of_sale_rounded, path: '/sales'),
    NavEntry(labelKey: 'nav.inventory', icon: Icons.warehouse_rounded, path: '/inventory'),
    NavEntry(labelKey: 'nav.reports', icon: Icons.insights_rounded, path: '/reports'),
    NavEntry(labelKey: 'app.more', icon: Icons.more_horiz_rounded, path: '/more'),
  ];

  int get _index {
    for (int i = 0; i < _tabs.length; i++) {
      if (location == _tabs[i].path || location.startsWith('${_tabs[i].path}/')) {
        return i;
      }
    }
    return 4;
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: 16,
        title: const BrandLogo(height: 24),
        actions: <Widget>[
          IconButton(
            onPressed: () => context.go('/inventory'),
            icon: const Icon(Icons.notifications_none_rounded, size: 20),
          ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.divider),
        ),
      ),
      body: ClipRect(child: child),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        height: 64,
        backgroundColor: palette.surface,
        indicatorColor: palette.primarySoft,
        onDestinationSelected: (int index) =>
            context.go(_tabs[index < _tabs.length ? index : 0].path),
        destinations: <Widget>[
          for (final NavEntry tab in _tabs)
            NavigationDestination(
              icon: Icon(tab.icon, size: 21),
              selectedIcon: Icon(tab.icon, size: 21, color: palette.primary),
              label: l10n.t(tab.labelKey),
            ),
        ],
      ),
    );
  }
}

/// "More" screen for phones: every module that is not a bottom-nav tab.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = context.palette;
    final List<NavEntry> entries = kNavEntries
        .where((NavEntry e) => !<String>['/dashboard', '/sales', '/inventory', '/reports']
            .contains(e.path))
        .toList(growable: false);
    return ListView(
      padding: context.pagePadding,
      children: <Widget>[
        Text(l10n.t('app.more'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.lg),
        for (final NavEntry entry in entries)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: palette.primarySoft,
                borderRadius: BorderRadius.circular(AppRadii.sm),
              ),
              child: Icon(entry.icon, size: 18, color: palette.primary),
            ),
            title: Text(l10n.t(entry.labelKey)),
            trailing: const Icon(Icons.chevron_right_rounded, size: 20),
            onTap: () => context.go(entry.path),
          ),
      ],
    );
  }
}

/// Exposed for tests and for the amount formatting used in the shell.
String formatShellAmount(int minor, String symbol) =>
    MoneyFormat.format(minor, symbol: symbol);
