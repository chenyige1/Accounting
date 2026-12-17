import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../main.dart';
import '../models.dart';
import '../state/account_privacy.dart';
import '../state/app_state.dart';
import '../utils.dart';
import '../widgets/account_pin_dialog.dart';
import '../widgets/entry_tile.dart';
import 'entry_screen.dart';

class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final privacy = ref.watch(accountPrivacyProvider);
    if (privacy.locked) return _LockedAccounts(privacy: privacy);
    final state = ref.watch(appStateProvider);
    final total = state.accounts.fold(
      0,
      (sum, account) => sum + state.accountBalance(account),
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('账户', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          if (privacy.enabled)
            IconButton(
              tooltip: '锁定账户',
              onPressed: privacy.lock,
              icon: const Icon(Icons.lock_outline),
            ),
          IconButton(
            onPressed: () => _addAccount(context, state),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '总资产',
                    style: TextStyle(
                      color: Theme.of(
                        context,
                      ).colorScheme.onPrimaryContainer.withValues(alpha: .7),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          _balanceText(privacy, total),
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      _BalanceVisibility(privacy: privacy),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          for (final account in state.accounts)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: CircleAvatar(child: Text(account.icon)),
              title: Text(account.name),
              subtitle: Text(
                '${state.entries.where((entry) => entry.accountId == account.id || entry.toAccountId == account.id).length} 笔记录',
              ),
              trailing: Text(
                _balanceText(privacy, state.accountBalance(account)),
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => _AccountDetail(id: account.id),
                ),
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _addAccount(context, state),
            icon: const Icon(Icons.add),
            label: const Text('添加账户'),
          ),
          OutlinedButton.icon(
            onPressed:
                state.accounts.where((account) => !account.isArchived).length <
                    2
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          const EntryScreen(initialType: EntryType.transfer),
                    ),
                  ),
            icon: const Icon(Icons.swap_horiz),
            label: const Text('账户间转账'),
          ),
        ],
      ),
    );
  }

  Future<void> _addAccount(BuildContext context, AppState state) =>
      _editAccount(context, state);
}

class _AccountDetail extends ConsumerWidget {
  const _AccountDetail({required this.id});
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final privacy = ref.watch(accountPrivacyProvider);
    if (privacy.locked) return _LockedAccounts(privacy: privacy);
    final state = ref.watch(appStateProvider);
    final account = state.accountById(id);
    if (account == null)
      return Scaffold(appBar: AppBar(title: const Text('账户')));
    final entries = state.entries.where(
      (entry) => entry.accountId == id || entry.toAccountId == id,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(account.name),
        actions: [
          IconButton(
            tooltip: '编辑账户',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _editAccount(context, state, account),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('当前余额', style: Theme.of(context).textTheme.labelLarge),
          Row(
            children: [
              Flexible(
                child: Text(
                  _balanceText(privacy, state.accountBalance(account)),
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
              _BalanceVisibility(privacy: privacy),
            ],
          ),
          const Divider(),
          if (entries.isEmpty) const ListTile(title: Text('暂无账单')),
          for (final entry in entries)
            EntryTile(
              entry: entry,
              state: state,
              showDate: true,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => EntryScreen(entry: entry)),
              ),
            ),
        ],
      ),
    );
  }
}

String _balanceText(AccountPrivacy privacy, int cents) =>
    privacy.balancesVisible ? formatMoney(cents) : '¥ ••••••';

class _BalanceVisibility extends StatelessWidget {
  const _BalanceVisibility({required this.privacy});

  final AccountPrivacy privacy;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: privacy.balancesVisible ? '隐藏余额' : '显示余额',
    icon: Icon(
      privacy.balancesVisible
          ? Icons.visibility_outlined
          : Icons.visibility_off_outlined,
    ),
    onPressed: privacy.toggleBalances,
  );
}

class _LockedAccounts extends StatelessWidget {
  const _LockedAccounts({required this.privacy});

  final AccountPrivacy privacy;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('账户')),
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.lock_outline, size: 40),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () =>
                showAccountPinDialog(context, privacy, AccountPinAction.unlock),
            child: const Text('解锁账户'),
          ),
        ],
      ),
    ),
  );
}

Future<void> _editAccount(
  BuildContext context,
  AppState state, [
  Account? account,
]) async {
  var name = account?.name ?? '';
  var balance = inputAmount(account?.openingBalance ?? 0);
  final form = GlobalKey<FormState>();
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => Consumer(
      builder: (context, ref, _) {
        if (ref.watch(accountPrivacyProvider).locked) {
          return AlertDialog(
            title: const Text('账户已锁定'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('关闭'),
              ),
            ],
          );
        }
        return AlertDialog(
          title: Text(account == null ? '添加账户' : '编辑账户'),
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: name,
                  maxLength: 30,
                  decoration: const InputDecoration(labelText: '账户名称'),
                  onChanged: (value) => name = value.trim(),
                  validator: (_) => name.isEmpty ? '请输入账户名称' : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  initialValue: balance,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: const InputDecoration(labelText: '初始余额（元）'),
                  onChanged: (value) => balance = value,
                  validator: (_) => parseCents(balance, signed: true) == null
                      ? '请输入有效金额'
                      : null,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(context, true);
              },
              child: const Text('保存'),
            ),
          ],
        );
      },
    ),
  );
  if (result != true) return;
  final amount = parseCents(balance, signed: true)!;
  if (account == null) {
    await state.addAccount(name, '🏦', amount);
  } else {
    await state.editAccount(
      Account(
        id: account.id,
        name: name,
        icon: account.icon,
        openingBalance: amount,
        isArchived: account.isArchived,
      ),
    );
  }
}
