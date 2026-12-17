import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../amount_calculator.dart';
import '../main.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../utils.dart';
import '../widgets/category_icon.dart';
import '../widgets/entry_keypad.dart';
import 'settings_screen.dart';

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
  String note = '';
  String amount = '';
  bool busy = false;
  bool keypadOpen = false;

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
    note = entry?.note ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final transfer = type == EntryType.transfer;
    final accounts = state.accounts
        .where(
          (account) =>
              !account.isArchived ||
              account.id == accountId ||
              account.id == toAccountId,
        )
        .toList();
    final source = accountId ?? state.lastAccountId ?? accounts.firstOrNull?.id;
    final sourceName = accounts.where((a) => a.id == source).firstOrNull?.name;
    final destinationName = accounts
        .where((a) => a.id == toAccountId)
        .firstOrNull
        ?.name;
    return PopScope(
      canPop: !keypadOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && keypadOpen) _closeKeypad();
      },
      child: Scaffold(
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
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: SegmentedButton<EntryType>(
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
                  onSelectionChanged: busy
                      ? null
                      : (values) => setState(() {
                          type = values.first;
                          categoryId = null;
                        }),
                ),
              ),
              if (!transfer)
                Expanded(child: _categories(state))
              else
                const Spacer(),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Material(
            elevation: 4,
            color: Theme.of(context).colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(22),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      _field(
                        Icons.account_balance_wallet_outlined,
                        '账户',
                        transfer
                            ? '${sourceName ?? '转出'} → ${destinationName ?? '转入'}'
                            : sourceName ?? '未选择',
                        () => _chooseAccounts(accounts, source),
                      ),
                      _field(
                        Icons.edit_note,
                        '备注',
                        note.isEmpty ? '添加' : note,
                        () => _editNote(state),
                      ),
                      _field(
                        Icons.event_outlined,
                        '日期',
                        formatDate(date),
                        _pickDate,
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton.icon(
                          onPressed: busy
                              ? null
                              : () => setState(() => keypadOpen = !keypadOpen),
                          icon: Icon(
                            keypadOpen
                                ? Icons.keyboard_hide_outlined
                                : Icons.calculate_outlined,
                          ),
                          label: Text(
                            amount.isEmpty ? '¥ 0.00' : '¥ $amount',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                      ),
                      if (keypadOpen)
                        IconButton(
                          tooltip: '收起数字键盘',
                          onPressed: _closeKeypad,
                          icon: const Icon(Icons.keyboard_arrow_down),
                        ),
                      FilledButton(
                        onPressed: busy ? null : () => _save(state, source),
                        child: const Text('保存账单'),
                      ),
                    ],
                  ),
                  if (keypadOpen)
                    EntryKeypad(
                      keyHeight: (MediaQuery.sizeOf(context).height * .07)
                          .clamp(26.0, 46.0),
                      onKey: busy ? null : _onKey,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _closeKeypad() => setState(() => keypadOpen = false);

  Widget _field(
    IconData icon,
    String label,
    String value,
    VoidCallback onTap,
  ) => Expanded(
    child: TextButton(
      onPressed: busy ? null : onTap,
      style: TextButton.styleFrom(padding: const EdgeInsets.all(4)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16),
              const SizedBox(width: 3),
              Text(label),
            ],
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );

  Widget _categories(AppState state) {
    final selected = state.categoryById(categoryId);
    final selectedRoot = state.rootCategory(categoryId);
    final roots = state.categories.where(
      (c) =>
          c.type == type &&
          c.parentId == null &&
          (!c.isArchived || c.id == selectedRoot?.id),
    );
    final children = <int, List<Category>>{};
    for (final category in state.categories) {
      final parentId = category.parentId;
      if (parentId != null &&
          category.type == type &&
          (!category.isArchived || category.id == categoryId)) {
        (children[parentId] ??= []).add(category);
      }
    }
    final leaves = roots.where((c) => !children.containsKey(c.id));
    final groups = roots.where((c) => children.containsKey(c.id));
    return ListView(
      key: ValueKey(type),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '选择分类',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            TextButton.icon(
              onPressed: busy
                  ? null
                  : () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CategoryManagementScreen(state: state),
                      ),
                    ),
              icon: const Icon(Icons.tune, size: 18),
              label: const Text('分类管理'),
            ),
          ],
        ),
        if (selected?.parentId == null &&
            selected != null &&
            children.containsKey(selected.id))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('原账单分类：${selected.name}'),
          ),
        Wrap(spacing: 8, children: leaves.map(_categoryChip).toList()),
        if (groups.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text('细分分类', style: Theme.of(context).textTheme.titleSmall),
          ),
        for (final group in groups)
          ExpansionTile(
            key: PageStorageKey('category-${group.id}'),
            initiallyExpanded: group.id == selectedRoot?.id,
            tilePadding: EdgeInsets.zero,
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            leading: CategoryIcon(group.icon),
            title: Text(group.name),
            subtitle: selected?.parentId == group.id
                ? Text(selected!.name)
                : null,
            children: [
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: 8,
                  children: children[group.id]!.map(_categoryChip).toList(),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _categoryChip(Category category) => ChoiceChip(
    selected: category.id == categoryId,
    avatar: CategoryIcon(category.icon, size: 17),
    label: Text(category.name),
    onSelected: busy ? null : (_) => setState(() => categoryId = category.id),
  );

  Future<void> _chooseAccounts(List<Account> accounts, int? source) async {
    final transfer = type == EntryType.transfer;
    final result = await showModalBottomSheet<(int?, int?)>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        var selectedSource = source;
        var destination = toAccountId;
        return StatefulBuilder(
          builder: (context, update) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _accountPicker(
                    accounts,
                    selectedSource,
                    transfer ? '转出账户' : '账户',
                    (value) => update(() {
                      selectedSource = value;
                      if (destination == value) destination = null;
                    }),
                  ),
                  if (transfer) ...[
                    const SizedBox(height: 12),
                    _accountPicker(
                      accounts.where((a) => a.id != selectedSource),
                      destination,
                      '转入账户',
                      (value) => update(() => destination = value),
                      key: ValueKey(selectedSource),
                    ),
                  ],
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: selectedSource == null
                        ? null
                        : () => Navigator.pop(context, (
                            selectedSource,
                            destination,
                          )),
                    child: const Text('完成'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (mounted && result != null) {
      setState(() {
        accountId = result.$1;
        toAccountId = result.$2;
      });
    }
  }

  Widget _accountPicker(
    Iterable<Account> accounts,
    int? selected,
    String label,
    ValueChanged<int?> onChanged, {
    Key? key,
  }) {
    return DropdownButtonFormField<int>(
      key: key,
      initialValue: accounts.any((a) => a.id == selected) ? selected : null,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final account in accounts)
          DropdownMenuItem(
            value: account.id,
            child: Text(
              '${account.icon}  ${account.name}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: onChanged,
    );
  }

  Future<void> _editNote(AppState state) async {
    final suggestions = state.commonNotes(type, categoryId);
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _NoteSheet(note: note, suggestions: suggestions),
    );
    if (mounted && result != null) setState(() => note = result);
  }

  Future<void> _pickDate() async {
    final first = DateTime(2020);
    final last = DateTime(2100, 12, 31);
    final picked = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: date.isBefore(first) ? date : first,
      lastDate: date.isAfter(last) ? date : last,
    );
    if (mounted && picked != null) {
      setState(
        () => date = DateTime(
          picked.year,
          picked.month,
          picked.day,
          date.hour,
          date.minute,
        ),
      );
    }
  }

  void _onKey(String key) {
    if (key == '=') {
      final cents = evaluateAmount(amount);
      if (cents == null) {
        _message('请输入有效算式，金额须大于 0');
      } else {
        setState(() => amount = inputAmount(cents));
      }
      return;
    }
    setState(() => amount = appendAmountKey(amount, key));
  }

  void _message(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _save(AppState state, int? source) async {
    final parsed = evaluateAmount(amount);
    final transfer = type == EntryType.transfer;
    final category = state.categoryById(categoryId);
    final validCategory =
        category != null &&
        category.type == type &&
        (widget.entry?.categoryId == category.id ||
            (!category.isArchived &&
                !state.categories.any(
                  (child) =>
                      child.parentId == category.id &&
                      child.type == type &&
                      !child.isArchived,
                )));
    if (parsed == null) {
      _message('请输入有效金额或算式，金额须大于 0');
      setState(() => keypadOpen = true);
      return;
    }
    if (source == null ||
        (transfer
            ? toAccountId == null || toAccountId == source
            : !validCategory)) {
      _message(transfer ? '请选择两个不同的账户' : '请选择账户和分类');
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
      note: note,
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
      _message('保存失败，请重试');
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
    if (confirmed == true && mounted) {
      await ref.read(appStateProvider).deleteEntry(widget.entry!);
      if (context.mounted) Navigator.pop(context);
    }
  }
}

class _NoteSheet extends StatefulWidget {
  const _NoteSheet({required this.note, required this.suggestions});

  final String note;
  final List<String> suggestions;

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  late final controller = TextEditingController(text: widget.note);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('备注', style: Theme.of(context).textTheme.titleLarge),
          if (widget.suggestions.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('常用备注'),
            Wrap(
              spacing: 8,
              children: [
                for (final note in widget.suggestions)
                  ActionChip(
                    label: Text(
                      note,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onPressed: () => Navigator.pop(context, note),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            maxLength: 80,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => Navigator.pop(context, controller.text.trim()),
            decoration: const InputDecoration(labelText: '输入备注'),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('完成'),
            ),
          ),
        ],
      ),
    ),
  );
}
