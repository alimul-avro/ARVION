import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/models/business_profile.dart';
import '../../core/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/money.dart';
import '../../shared/layout/responsive.dart';
import '../../shared/widgets/arvion_card.dart';
import '../../shared/widgets/data_table.dart';
import '../../shared/widgets/dialogs.dart';
import '../../shared/widgets/fields.dart';
import '../../shared/widgets/page_header.dart';
import '../../shared/widgets/states.dart';
import 'party.dart';
import 'party_form_dialog.dart';

/// Customer/supplier list. One implementation serves both because the two
/// entities share their fields and their workflow.
class PartiesScreen extends ConsumerStatefulWidget {
  const PartiesScreen({super.key, required this.kind});

  final PartyKind kind;

  @override
  ConsumerState<PartiesScreen> createState() => _PartiesScreenState();
}

class _PartiesScreenState extends ConsumerState<PartiesScreen> {
  late Future<List<PartyWithBalance>> _future;
  final TextEditingController _search = TextEditingController();
  String _query = '';

  bool get _isCustomer => widget.kind.isCustomer;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<PartyWithBalance>> _load() {
    final repo = _isCustomer
        ? ref.read(customerRepositoryProvider)
        : ref.read(supplierRepositoryProvider);
    return repo.searchWithBalances(query: _query);
  }

  Future<void> _reload() async {
    setState(() => _future = _load());
    await _future;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => PartyFormDialog(kind: widget.kind),
    );
    if (saved == true && mounted) {
      await _reload();
      if (mounted) {
        showAppSnack(
          context,
          AppLocalizations.of(context).t(
            _isCustomer ? 'customers.saved' : 'suppliers.saved',
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.reloadAfterSync(_load, (loaded) => setState(() => _future = loaded));
    final AppLocalizations l10n = AppLocalizations.of(context);
    final BusinessProfile profile = ref.watch(profileValueProvider);
    final AppPalette palette = context.palette;
    final String basePath = _isCustomer ? '/customers' : '/suppliers';

    String money(int minor) => MoneyFormat.format(
          minor,
          symbol: profile.currencySymbol,
          decimals: profile.currencyDecimals,
        );

    return ListView(
      padding: context.pagePadding,
      children: <Widget>[
        PageHeader(
          title: l10n.t(_isCustomer ? 'customers.title' : 'suppliers.title'),
          subtitle:
              l10n.t(_isCustomer ? 'customers.subtitle' : 'suppliers.subtitle'),
          actions: <Widget>[
            OutlinedButton.icon(
              onPressed: _reload,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: Text(l10n.t('common.refresh')),
            ),
            FilledButton.icon(
              onPressed: _add,
              icon: const Icon(Icons.add_rounded, size: 16),
              label: Text(
                l10n.t(_isCustomer ? 'customers.add' : 'suppliers.add'),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        ArvionCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: FutureBuilder<List<PartyWithBalance>>(
            future: _future,
            builder: (
              BuildContext context,
              AsyncSnapshot<List<PartyWithBalance>> snapshot,
            ) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const LoadingState();
              }
              if (snapshot.hasError) {
                return ErrorState(
                  message: l10n.t('errors.database'),
                  onRetry: _reload,
                  retryLabel: l10n.t('app.retry'),
                );
              }
              final List<PartyWithBalance> rows =
                  snapshot.data ?? <PartyWithBalance>[];
              return DataTableView<PartyWithBalance>(
                rows: rows,
                emptyMessage: l10n.t(
                  _isCustomer ? 'customers.empty' : 'suppliers.empty',
                ),
                emptyAction: FilledButton(
                  onPressed: _add,
                  child: Text(
                    l10n.t(_isCustomer ? 'customers.add' : 'suppliers.add'),
                  ),
                ),
                onTap: (PartyWithBalance row) =>
                    context.go('$basePath/${row.party.id}'),
                mobileTitle: (PartyWithBalance row) => row.party.name,
                mobileSubtitle: (PartyWithBalance row) => row.party.phone,
                header: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: SearchBox(
                          hint: l10n.t(
                            _isCustomer
                                ? 'customers.searchHint'
                                : 'suppliers.searchHint',
                          ),
                          width: 340,
                          controller: _search,
                          onChanged: (String value) async {
                            _query = value;
                            await _reload();
                          },
                        ),
                      ),
                      if (rows.isNotEmpty)
                        Text(
                          '${rows.length} ${l10n.t('common.items')}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
                columns: <TableColumnSpec<PartyWithBalance>>[
                  TableColumnSpec<PartyWithBalance>(
                    label: l10n.t('common.name'),
                    flex: 3,
                    cell: (BuildContext context, PartyWithBalance row) => Row(
                      children: <Widget>[
                        Container(
                          width: 30,
                          height: 30,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: palette.primarySoft,
                            borderRadius: BorderRadius.circular(AppRadii.sm),
                          ),
                          child: Text(
                            row.party.name.trim().isEmpty
                                ? '?'
                                : row.party.name.trim()[0].toUpperCase(),
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(color: palette.primary),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            row.party.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TableColumnSpec<PartyWithBalance>(
                    label: l10n.t('common.phone'),
                    flex: 2,
                    cell: (BuildContext context, PartyWithBalance row) => Text(
                      row.party.phone.isEmpty ? '—' : row.party.phone,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  TableColumnSpec<PartyWithBalance>(
                    label: _isCustomer
                        ? l10n.t('customers.outstanding')
                        : l10n.t('suppliers.payable'),
                    flex: 2,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, PartyWithBalance row) => Text(
                      money(row.balanceMinor),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: row.balanceMinor > 0
                                ? palette.error
                                : palette.textPrimary,
                          ),
                    ),
                  ),
                  TableColumnSpec<PartyWithBalance>(
                    label: l10n.t('common.status'),
                    flex: 1,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, PartyWithBalance row) =>
                        StatusChip(
                      label: row.party.isActive
                          ? l10n.t('common.active')
                          : l10n.t('common.inactive'),
                      color: row.party.isActive
                          ? palette.success
                          : palette.textDisabled,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
