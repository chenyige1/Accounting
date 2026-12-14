import 'package:intl/intl.dart';

import '../models.dart';
import '../utils.dart';

String encodeLedgerCsv(
  Iterable<LedgerEntry> entries,
  Iterable<Account> accounts,
  Iterable<Category> categories,
) {
  final accountNames = {
    for (final account in accounts) account.id: account.name,
  };
  final categoriesById = {
    for (final category in categories) category.id: category,
  };
  final dateFormat = DateFormat('yyyy-MM-dd HH:mm');
  final csv = StringBuffer('\uFEFF日期,类型,金额（元）,一级分类,二级分类,账户,转入账户,备注\r\n');
  for (final entry in entries) {
    final category = categoriesById[entry.categoryId];
    final parent = categoriesById[category?.parentId];
    final cells = [
      dateFormat.format(entry.date),
      entry.type.label,
      inputAmount(entry.amount),
      parent?.name ?? category?.name ?? '',
      parent == null ? '' : category!.name,
      accountNames[entry.accountId] ?? '',
      accountNames[entry.toAccountId] ?? '',
      entry.note,
    ];
    csv
      ..write(cells.map(_quoteCsvCell).join(','))
      ..write('\r\n');
  }
  return csv.toString();
}

final _formulaPrefix = RegExp(r'^\s*[=+@-]');

String _quoteCsvCell(String value) {
  // 防止表格软件将账户名、分类名或备注解释为公式。
  final text = _formulaPrefix.hasMatch(value) ? "'$value" : value;
  return '"${text.replaceAll('"', '""')}"';
}
