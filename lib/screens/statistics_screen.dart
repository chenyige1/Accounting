import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../main.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../utils.dart';
import '../widgets/category_icon.dart';
import 'ledger_list_screen.dart';

class StatisticsScreen extends ConsumerStatefulWidget {
  const StatisticsScreen({this.budgetOnly = false, super.key});
  final bool budgetOnly;

  @override
  ConsumerState<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends ConsumerState<StatisticsScreen> {
  bool yearly = false;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final month = state.selectedMonth;
    final entries = yearly
        ? state.entriesForYear(month.year)
        : state.monthEntries;
    final previousEntries = yearly
        ? state.entriesForYear(month.year - 1)
        : state.entriesForMonth(DateTime(month.year, month.month - 1));
    final income = state.totalForEntries(entries, EntryType.income);
    final expense = state.totalForEntries(entries, EntryType.expense);
    final expensesByCategory = _categoryTotals(
      state,
      entries,
      EntryType.expense,
    );
    final period = yearly ? '${month.year}年' : '${month.year}年${month.month}月';

    void openDetails(EntryType type, {int? categoryId}) {
      final categoryName = state.categoryById(categoryId)?.name ?? '未分类';
      final subject = categoryId == null
          ? type.label
          : '$categoryName · ${type.label}';
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => LedgerListScreen(
            title: '$period ${subject}明细',
            period: month,
            yearly: yearly,
            type: type,
            rootCategoryId: categoryId,
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.budgetOnly ? '预算' : '统计',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          if (!widget.budgetOnly)
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('按月')),
                ButtonSegment(value: true, label: Text('按年')),
              ],
              selected: {yearly},
              onSelectionChanged: (selection) =>
                  setState(() => yearly = selection.first),
            ),
          _PeriodSelector(
            label: period,
            yearly: yearly,
            onStep: (step) => state.changeMonth(
              yearly
                  ? DateTime(month.year + step, month.month)
                  : DateTime(month.year, month.month + step),
            ),
          ),
          const SizedBox(height: 12),
          if (!widget.budgetOnly) ...[
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    title: yearly ? '年度收入' : '本月收入',
                    value: income,
                    color: const Color(0xFF247A5D),
                    onTap: () => openDetails(EntryType.income),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatCard(
                    title: yearly ? '年度支出' : '本月支出',
                    value: expense,
                    color: const Color(0xFFC65750),
                    onTap: () => openDetails(EntryType.expense),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (yearly)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  '年度结余  ${formatMoney(income - expense)}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            _PeriodChart(
              yearly: yearly,
              year: month.year,
              month: month,
              entries: entries,
            ),
            const SizedBox(height: 12),
            _CategoryRanking(
              type: EntryType.expense,
              amounts: expensesByCategory,
              previousAmounts: _categoryTotals(
                state,
                previousEntries,
                EntryType.expense,
              ),
              total: expense,
              previousPeriod: yearly ? '上年' : '上月',
              state: state,
              onSelect: (id) => openDetails(EntryType.expense, categoryId: id),
            ),
            const SizedBox(height: 12),
            _CategoryRanking(
              type: EntryType.income,
              amounts: _categoryTotals(state, entries, EntryType.income),
              total: income,
              state: state,
              onSelect: (id) => openDetails(EntryType.income, categoryId: id),
            ),
            const SizedBox(height: 12),
          ],
          if (!yearly) ...[
            Text('预算', style: Theme.of(context).textTheme.titleMedium),
            _BudgetRow(
              title: '月度总预算',
              categoryId: 0,
              state: state,
              expense: expense,
            ),
            for (final category in state.categories.where(
              (c) =>
                  c.type == EntryType.expense &&
                  ((c.parentId == null && !c.isArchived) ||
                      state.monthBudgets.any((b) => b.categoryId == c.id)),
            ))
              _BudgetRow(
                title: [
                  if (state.categoryById(category.parentId) case final parent?)
                    parent.name,
                  category.name,
                ].join(' / '),
                categoryId: category.id,
                state: state,
                expense: category.parentId == null
                    ? expensesByCategory[category.id] ?? 0
                    : entries
                          .where(
                            (entry) =>
                                entry.categoryId == category.id &&
                                entry.type == EntryType.expense,
                          )
                          .fold(0, (sum, entry) => sum + entry.amount),
              ),
          ],
        ],
      ),
    );
  }
}

Map<int, int> _categoryTotals(
  AppState state,
  Iterable<LedgerEntry> entries,
  EntryType type,
) {
  final totals = <int, int>{};
  for (final entry in entries.where((entry) => entry.type == type)) {
    final id = state.rootCategory(entry.categoryId)?.id ?? 0;
    totals[id] = (totals[id] ?? 0) + entry.amount;
  }
  return totals;
}

class _CategoryRanking extends StatelessWidget {
  const _CategoryRanking({
    required this.type,
    required this.amounts,
    this.previousAmounts = const {},
    this.previousPeriod,
    required this.total,
    required this.state,
    required this.onSelect,
  });

  final EntryType type;
  final Map<int, int> amounts;
  final Map<int, int> previousAmounts;
  final String? previousPeriod;
  final int total;
  final AppState state;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final ids = {...amounts.keys, ...previousAmounts.keys}.toList()
      ..sort((a, b) {
        final byCurrent = (amounts[b] ?? 0).compareTo(amounts[a] ?? 0);
        return byCurrent != 0
            ? byCurrent
            : (previousAmounts[b] ?? 0).compareTo(previousAmounts[a] ?? 0);
      });

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${type.label}分类排行',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (ids.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text('该期间没有${type.label}数据'),
              ),
            for (final id in ids) _row(context, id),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, int id) {
    final category = state.categoryById(id);
    final current = amounts[id] ?? 0;
    final ratio = total == 0 ? 0.0 : current / total;
    final change = current - (previousAmounts[id] ?? 0);
    final colors = Theme.of(context).colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => onSelect(id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CategoryIcon(category?.icon ?? '📦', size: 19),
                const SizedBox(width: 8),
                Expanded(child: Text(category?.name ?? '未分类')),
                Text(
                  formatMoney(current),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(width: 8),
                Text('${(ratio * 100).round()}%'),
                const Icon(Icons.chevron_right, size: 18),
              ],
            ),
            if (previousPeriod case final period?)
              Text(
                _comparison(period, current, change),
                style: TextStyle(
                  color: change > 0
                      ? colors.error
                      : change < 0
                      ? colors.primary
                      : colors.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: ratio,
              borderRadius: BorderRadius.circular(6),
              minHeight: 7,
              color:
                  Colors.primaries[id.abs() % Colors.primaries.length].shade400,
            ),
          ],
        ),
      ),
    );
  }

  String _comparison(String period, int current, int change) {
    if (change == 0) return '与${period}持平';
    if (change == current) return '较${period}新增 ${formatMoney(current)}';
    final direction = change > 0 ? '增加' : '减少';
    return '较$period$direction ${formatMoney(change.abs())}';
  }
}

class _PeriodSelector extends StatefulWidget {
  const _PeriodSelector({
    required this.label,
    required this.yearly,
    required this.onStep,
  });

  final String label;
  final bool yearly;
  final ValueChanged<int> onStep;

  @override
  State<_PeriodSelector> createState() => _PeriodSelectorState();
}

class _PeriodSelectorState extends State<_PeriodSelector> {
  double distance = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onHorizontalDragStart: (_) => distance = 0,
    onHorizontalDragUpdate: (details) => distance += details.delta.dx,
    onHorizontalDragEnd: (_) {
      if (distance.abs() >= 36) widget.onStep(distance < 0 ? 1 : -1);
    },
    child: Row(
      children: [
        IconButton(
          tooltip: widget.yearly ? '上一年' : '上个月',
          icon: const Icon(Icons.chevron_left),
          onPressed: () => widget.onStep(-1),
        ),
        Expanded(
          child: Center(
            child: Text(
              widget.label,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
            ),
          ),
        ),
        IconButton(
          tooltip: widget.yearly ? '下一年' : '下个月',
          icon: const Icon(Icons.chevron_right),
          onPressed: () => widget.onStep(1),
        ),
      ],
    ),
  );
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.color,
    required this.onTap,
  });

  final String title;
  final int value;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 8),
            Text(
              formatMoney(value),
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _PeriodChart extends StatelessWidget {
  const _PeriodChart({
    required this.yearly,
    required this.year,
    required this.month,
    required this.entries,
  });

  final bool yearly;
  final int year;
  final DateTime month;
  final List<LedgerEntry> entries;

  @override
  Widget build(BuildContext context) {
    final periodCount = yearly
        ? 12
        : DateTime(month.year, month.month + 1, 0).day;
    final income = List.filled(periodCount, 0);
    final expense = List.filled(periodCount, 0);
    for (final entry in entries) {
      if (entry.type == EntryType.income)
        income[(yearly ? entry.date.month : entry.date.day) - 1] +=
            entry.amount;
      if (entry.type == EntryType.expense)
        expense[(yearly ? entry.date.month : entry.date.day) - 1] +=
            entry.amount;
    }
    final ceiling = [...income, ...expense].fold(1, math.max);
    const green = Color(0xFF247A5D);
    const red = Color(0xFFB74342);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          yearly ? '每月收支' : '每日收支',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const Wrap(
          spacing: 12,
          children: [
            Text('收入', style: TextStyle(color: green)),
            Text('支出', style: TextStyle(color: red)),
          ],
        ),
        if (entries.every((e) => e.type == EntryType.transfer))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(yearly ? '本年还没有收支数据' : '本月还没有收支数据'),
          )
        else ...[
          const SizedBox(height: 8),
          Text(
            formatMoney(ceiling),
            style: Theme.of(context).textTheme.labelSmall,
          ),
          SizedBox(
            height: 100,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < periodCount; i++)
                  Expanded(
                    child: Tooltip(
                      message:
                          (yearly ? '${i + 1}月' : '${i + 1}日') +
                          ' · 收入 ${formatMoney(income[i])} · 支出 ${formatMoney(expense[i])}',
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 100 * income[i] / ceiling,
                              child: const ColoredBox(color: green),
                            ),
                          ),
                          Expanded(
                            child: SizedBox(
                              height: 100 * expense[i] / ceiling,
                              child: const ColoredBox(color: red),
                            ),
                          ),
                          const SizedBox(width: 2),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(yearly ? '${year}年1月' : '1日'),
              Text(yearly ? '${year}年12月' : '${periodCount}日'),
            ],
          ),
        ],
      ],
    );
  }
}

class _BudgetRow extends StatelessWidget {
  const _BudgetRow({
    required this.title,
    required this.categoryId,
    required this.state,
    required this.expense,
  });
  final String title;
  final int categoryId;
  final AppState state;
  final int expense;

  @override
  Widget build(BuildContext context) {
    final amount = state.monthBudgets
        .where((b) => b.categoryId == categoryId)
        .firstOrNull
        ?.amount;
    return Column(
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(title),
          trailing: IconButton(
            tooltip: '编辑$title',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _edit(context, amount),
          ),
        ),
        if (amount != null && amount > 0)
          _BudgetProgress(budget: amount, expense: expense),
        const Divider(),
      ],
    );
  }

  Future<void> _edit(BuildContext context, int? amount) async {
    var value = amount == null ? '' : inputAmount(amount);
    final key = GlobalKey<FormState>();
    final result = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Form(
          key: key,
          child: TextFormField(
            initialValue: value,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: '金额（元）',
              helperText: '输入 0 可取消此预算',
            ),
            onChanged: (text) => value = text,
            validator: (_) => parseCents(value) == null ? '请输入有效金额' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              if (key.currentState!.validate())
                Navigator.pop(context, parseCents(value));
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (result != null) await state.setBudget(result, categoryId: categoryId);
  }
}

class _BudgetProgress extends StatelessWidget {
  const _BudgetProgress({required this.budget, required this.expense});
  final int budget;
  final int expense;
  @override
  Widget build(BuildContext context) {
    final ratio = budget == 0 ? 0.0 : math.min(expense / budget, 1.0);
    return Column(
      children: [
        Wrap(
          spacing: 14,
          children: [
            Text('已用 ${formatMoney(expense)}'),
            Text('预算 ${formatMoney(budget)}'),
          ],
        ),
        const SizedBox(height: 9),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(value: ratio, minHeight: 10),
        ),
        const SizedBox(height: 7),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            expense > budget
                ? '超支 ${formatMoney(expense - budget)}'
                : '剩余 ${formatMoney(budget - expense)}',
            style: TextStyle(
              color: expense > budget
                  ? Theme.of(context).colorScheme.error
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
