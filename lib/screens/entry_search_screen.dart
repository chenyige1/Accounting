import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../main.dart';
import '../models.dart';
import '../utils.dart';
import 'ledger_list_screen.dart';

class EntrySearchScreen extends ConsumerStatefulWidget {
  const EntrySearchScreen({super.key});

  @override
  ConsumerState<EntrySearchScreen> createState() => _EntrySearchScreenState();
}

class _EntrySearchScreenState extends ConsumerState<EntrySearchScreen> {
  final TextEditingController queryController = TextEditingController();
  EntryType? selectedType;
  DateTimeRange? selectedRange;

  @override
  void dispose() {
    queryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final query = queryController.text.trim().toLowerCase();
    final amount = parseCents(
      query.replaceAll(RegExp(r'[¥￥+,\s]'), ''),
      signed: true,
    )?.abs();
    final range = selectedRange;
    final dayAfterEnd = range == null
        ? null
        : DateTime(range.end.year, range.end.month, range.end.day + 1);
    final categories = {
      for (final category in state.categories) category.id: category,
    };
    final results = state.entries.where((entry) {
      if (selectedType != null && entry.type != selectedType) return false;
      if (range != null &&
          (entry.date.isBefore(range.start) ||
              !entry.date.isBefore(dayAfterEnd!))) {
        return false;
      }
      if (query.isEmpty) return true;

      final category = categories[entry.categoryId];
      return amount == entry.amount ||
          entry.note.toLowerCase().contains(query) ||
          (category?.name.toLowerCase().contains(query) ?? false) ||
          (categories[category?.parentId]?.name.toLowerCase().contains(query) ??
              false);
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('搜索账单')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: queryController,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: '搜索类别、备注或金额',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: '清除搜索',
                        onPressed: () {
                          queryController.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.close),
                      ),
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                Expanded(child: _dateFilter(context)),
                const SizedBox(width: 12),
                Expanded(child: _typeFilter()),
              ],
            ),
          ),
          LedgerResultsTotal(entries: results),
          Expanded(
            child: LedgerResultsList(entries: results, state: state),
          ),
        ],
      ),
    );
  }

  Widget _dateFilter(BuildContext context) {
    final label = selectedRange == null
        ? '全部时间'
        : '${_dateLabel(selectedRange!.start)}—${_dateLabel(selectedRange!.end)}';
    return InputChip(
      avatar: const Icon(Icons.date_range, size: 18),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      onDeleted: selectedRange == null
          ? null
          : () => setState(() => selectedRange = null),
      deleteButtonTooltipMessage: '清除日期筛选',
      onPressed: () async {
        var firstDate = DateTime(2000);
        var lastDate = DateTime(2100, 12, 31);
        for (final entry in ref.read(appStateProvider).entries) {
          if (entry.date.isBefore(firstDate)) firstDate = entry.date;
          if (entry.date.isAfter(lastDate)) lastDate = entry.date;
        }
        FocusScope.of(context).unfocus();
        final range = await showDateRangePicker(
          context: context,
          firstDate: DateTime(firstDate.year, firstDate.month, firstDate.day),
          lastDate: DateTime(lastDate.year, lastDate.month, lastDate.day),
          initialDateRange: selectedRange,
          helpText: '筛选账单日期',
          fieldStartLabelText: '开始日期',
          fieldEndLabelText: '结束日期',
        );
        if (mounted && range != null) setState(() => selectedRange = range);
      },
    );
  }

  Widget _typeFilter() => DropdownButtonFormField<EntryType?>(
    initialValue: selectedType,
    decoration: const InputDecoration(
      labelText: '收支类型',
      border: OutlineInputBorder(),
      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    ),
    items: [
      const DropdownMenuItem<EntryType?>(value: null, child: Text('全部')),
      for (final type in EntryType.values)
        DropdownMenuItem(value: type, child: Text(type.label)),
    ],
    onChanged: (value) => setState(() => selectedType = value),
  );

  String _dateLabel(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
