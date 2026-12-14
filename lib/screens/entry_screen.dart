import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../main.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../utils.dart';

class EntryScreen extends ConsumerStatefulWidget {
  const EntryScreen({
    this.entry,
    this.initialType = EntryType.expense,
    super.key,
  });
  final LedgerEntry? entry;
  final EntryType initialType;

  @override
  ConsumerState<EntryScreen> createState() => _EntryScreenState();
}

class _EntryScreenState extends ConsumerState<EntryScreen> {
  late EntryType type;
  late DateTime date;
  int? categoryId;
  int? accountId;
  int? toAccountId;
  late TextEditingController noteController;
  String amount = '';
  bool busy = false;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    type = entry?.type ?? widget.initialType;
    final month = ref.read(appStateProvider).selectedMonth;
    final now = DateTime.now();
    date =
        entry?.date ??
        (month.year == now.year && month.month == now.month
            ? now
            : DateTime(month.year, month.month, 1, now.hour, now.minute));
    categoryId = entry?.categoryId;
    accountId = entry?.accountId;
    toAccountId = entry?.toAccountId;
    amount = entry == null ? '' : inputAmount(entry.amount);
    noteController = TextEditingController(text: entry?.note ?? '');
  }

  @override
  void dispose() {
    noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final transfer = type == EntryType.transfer;
    final root = state.rootCategory(categoryId);
    final selected = state.categoryById(categoryId);
    final roots = state.categories.where(
      (c) =>
          c.type == type &&
          c.parentId == null &&
          (!c.isArchived || c.id == root?.id),
    );
    final children = root == null
        ? <Category>[]
        : state.categories
              .where(
                (c) =>
                    c.parentId == root.id &&
                    (!c.isArchived || c.id == selected?.id),
              )
              .toList();
    final sourceAccounts = state.accounts
        .where((a) => !a.isArchived || a.id == accountId)
        .toList();
    final source =
        accountId ?? state.lastAccountId ?? sourceAccounts.firstOrNull?.id;
    final destinations = sourceAccounts.where((a) => a.id != source).toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.entry == null ? '记一笔' : '编辑账单'),
        actions: [
          if (widget.entry != null)
            IconButton(
              tooltip: '删除账单',
              onPressed: busy ? null : () => _delete(context),
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            SegmentedButton<EntryType>(
              segments: const [
                ButtonSegment(
                  value: EntryType.expense,
                  label: Text('支出'),
                  icon: Icon(Icons.arrow_upward),
                ),
                ButtonSegment(
                  value: EntryType.income,
                  label: Text('收入'),
                  icon: Icon(Icons.arrow_downward),
                ),
                ButtonSegment(
                  value: EntryType.transfer,
                  label: Text('转账'),
                  icon: Icon(Icons.swap_horiz),
                ),
              ],
              selected: {type},
              onSelectionChanged: (values) => setState(() {
                type = values.first;
                categoryId = null;
              }),
            ),
            const SizedBox(height: 18),
            if (!transfer) ...[
              Text('选择分类', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final c in roots)
                    ChoiceChip(
                      selected: c.id == root?.id,
                      label: Text('${c.icon} ${c.name}'),
                      onSelected: (_) => setState(() => categoryId = c.id),
                    ),
                ],
              ),
              if (children.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Text('细分分类'),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final c in children)
                      ChoiceChip(
                        selected: c.id == categoryId,
                        label: Text(c.name),
                        onSelected: (_) => setState(() => categoryId = c.id),
                      ),
                  ],
                ),
              ],
            ],
            const SizedBox(height: 18),
            DropdownButtonFormField<int>(
              initialValue: source,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: transfer ? '转出账户' : '账户',
                prefixIcon: const Icon(Icons.account_balance_wallet_outlined),
              ),
              items: sourceAccounts
                  .map(
                    (account) => DropdownMenuItem(
                      value: account.id,
                      child: Text(
                        '${account.icon}  ${account.name}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() {
                accountId = value;
                if (toAccountId == value) toAccountId = null;
              }),
            ),
            if (transfer) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                key: ValueKey(source),
                initialValue: toAccountId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: '转入账户',
                  prefixIcon: Icon(Icons.move_to_inbox_outlined),
                ),
                items: destinations
                    .map(
                      (account) => DropdownMenuItem(
                        value: account.id,
                        child: Text(
                          account.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => toAccountId = value),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: noteController,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: '备注',
                hintText: '例如：和朋友吃火锅 🍲',
                prefixIcon: Icon(Icons.edit_note),
              ),
            ),
            const SizedBox(height: 5),
            InkWell(
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: date,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (mounted && picked != null)
                  setState(
                    () => date = DateTime(
                      picked.year,
                      picked.month,
                      picked.day,
                      date.hour,
                      date.minute,
                    ),
                  );
              },
              borderRadius: BorderRadius.circular(12),
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: '日期',
                  prefixIcon: Icon(Icons.event_outlined),
                ),
                child: Text('${date.year}年${date.month}月${date.day}日'),
              ),
            ),
            const SizedBox(height: 20),
            _AmountDisplay(amount: amount),
            const SizedBox(height: 10),
            _Keypad(onKey: _onKey),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: busy
                  ? null
                  : () => _save(state, source, children.isNotEmpty),
              icon: const Icon(Icons.check),
              label: const Text('保存账单'),
            ),
          ],
        ),
      ),
    );
  }

  void _onKey(String key) => setState(() {
    if (key == '⌫') {
      if (amount.isNotEmpty) amount = amount.substring(0, amount.length - 1);
      return;
    }
    if (key == '.' && amount.contains('.')) return;
    if (key == '.' && amount.isEmpty) amount = '0';
    if (amount.contains('.') && amount.split('.').last.length >= 2) return;
    if (amount == '0' && key != '.') amount = '';
    if (key != '.' && !amount.contains('.') && amount.length >= 10) return;
    amount += key;
  });

  Future<void> _save(AppState state, int? source, bool needsChild) async {
    final parsed = parseCents(amount);
    final transfer = type == EntryType.transfer;
    final category = state.categoryById(categoryId);
    final valid = transfer
        ? toAccountId != null && toAccountId != source
        : category != null &&
              (!needsChild ||
                  category.parentId != null ||
                  widget.entry?.categoryId == categoryId);
    if (parsed == null || parsed <= 0 || source == null || !valid) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(transfer ? '请填写金额及两个不同的账户' : '请填写金额、账户和分类（有细分时请选择细分）'),
        ),
      );
      return;
    }
    setState(() => busy = true);
    final entry = LedgerEntry(
      id: widget.entry?.id ?? 0,
      type: type,
      amount: parsed,
      date: date,
      accountId: source,
      categoryId: transfer ? null : categoryId,
      toAccountId: transfer ? toAccountId : null,
      note: noteController.text.trim(),
      createdAt: widget.entry?.createdAt,
    );
    try {
      if (widget.entry == null) {
        await state.addEntry(entry);
      } else {
        await state.updateEntry(entry);
      }
      if (!mounted) return;
      state.changeMonth(date);
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => busy = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('保存失败，请重试')));
    }
  }

  Future<void> _delete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除这笔账单？'),
        content: const Text('删除后将无法在明细和统计中查看。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(appStateProvider).deleteEntry(widget.entry!);
      if (context.mounted) Navigator.pop(context);
    }
  }
}

class _AmountDisplay extends StatelessWidget {
  const _AmountDisplay({required this.amount});
  final String amount;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 16),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Text(
      amount.isEmpty ? '¥ 0.00' : '¥ $amount',
      style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800),
    ),
  );
}

class _Keypad extends StatelessWidget {
  const _Keypad({required this.onKey});
  final ValueChanged<String> onKey;
  @override
  Widget build(BuildContext context) {
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '0', '⌫'];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 7,
      crossAxisSpacing: 7,
      childAspectRatio: 2.15,
      children: keys
          .map(
            (key) => OutlinedButton(
              onPressed: () => onKey(key),
              child: Text(key, style: const TextStyle(fontSize: 21)),
            ),
          )
          .toList(),
    );
  }
}
