import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../main.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../utils.dart';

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
    final selectedYear = state.selectedMonth.year;
    final periodEntries = yearly
        ? state.entriesForYear(selectedYear)
        : state.monthEntries;
    final income = state.totalForEntries(periodEntries, EntryType.income);
    final expense = state.totalForEntries(periodEntries, EntryType.expense);
    final categories = <int, int>{};
    for (final entry in periodEntries.where(
      (item) => item.type == EntryType.expense,
    )) {
      categories.update(
        state.rootCategory(entry.categoryId)?.id ?? 0,
        (value) => value + entry.amount,
        ifAbsent: () => entry.amount,
      );
    }
    final sorted = categories.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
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
          yearly ? _YearSelector(state: state) : _MonthSelector(state: state),
          const SizedBox(height: 12),
          if (!widget.budgetOnly) ...[
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    title: yearly ? '年度收入' : '本月收入',
                    value: income,
                    color: const Color(0xFF247A5D),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatCard(
                    title: yearly ? '年度支出' : '本月支出',
                    value: expense,
                    color: const Color(0xFFC65750),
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
              year: selectedYear,
              month: state.selectedMonth,
              entries: periodEntries,
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '支出分类',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (sorted.isEmpty)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(yearly ? '本年还没有支出数据' : '本月还没有支出数据'),
                        ),
                      )
                    else
                      ...sorted.map((item) {
                        final category = state.categoryById(item.key);
                        final ratio = expense == 0 ? 0.0 : item.value / expense;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Text(
                                    '${category?.icon ?? '📦'}  ${category?.name ?? '未分类'}',
                                  ),
                                  const Spacer(),
                                  Text(
                                    formatMoney(item.value),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${(ratio * 100).round()}%',
                                    style: TextStyle(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 7),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: ratio,
                                  minHeight: 9,
                                  color: _categoryColor(item.key),
                                  backgroundColor: Theme.of(
                                    context,
                                  ).colorScheme.surfaceContainerHighest,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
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
                  c.parentId == null &&
                  (!c.isArchived ||
                      state.monthBudgets.any((b) => b.categoryId == c.id)),
            ))
              _BudgetRow(
                title: category.name,
                categoryId: category.id,
                state: state,
                expense: categories[category.id] ?? 0,
              ),
          ],
        ],
      ),
    );
  }

  Color _categoryColor(int id) =>
      Colors.primaries[id.abs() % Colors.primaries.length].shade400;
}

class _MonthSelector extends StatelessWidget {
  const _MonthSelector({required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        onPressed: () => state.changeMonth(
          DateTime(state.selectedMonth.year, state.selectedMonth.month - 1),
        ),
        icon: const Icon(Icons.chevron_left),
      ),
      Expanded(
        child: Center(
          child: Text(
            '${state.selectedMonth.year}年${state.selectedMonth.month}月',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
          ),
        ),
      ),
      IconButton(
        onPressed: () => state.changeMonth(
          DateTime(state.selectedMonth.year, state.selectedMonth.month + 1),
        ),
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );
}

class _YearSelector extends StatelessWidget {
  const _YearSelector({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        onPressed: () => state.changeMonth(
          DateTime(state.selectedMonth.year - 1, state.selectedMonth.month),
        ),
        icon: const Icon(Icons.chevron_left),
      ),
      Expanded(
        child: Center(
          child: Text(
            '${state.selectedMonth.year}年',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
          ),
        ),
      ),
      IconButton(
        onPressed: () => state.changeMonth(
          DateTime(state.selectedMonth.year + 1, state.selectedMonth.month),
        ),
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.color,
  });
  final String title;
  final int value;
  final Color color;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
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
