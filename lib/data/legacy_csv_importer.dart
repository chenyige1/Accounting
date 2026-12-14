import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:gbk_codec/gbk_codec.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../utils.dart';

class LegacyLedgerRow {
  const LegacyLedgerRow({
    required this.date,
    required this.type,
    required this.amount,
    required this.accountName,
    required this.categoryName,
    this.subcategoryName,
    required this.note,
    this.destinationAccountName,
  });

  final DateTime date;
  final EntryType type;
  final int amount;
  final String accountName;
  final String categoryName;
  final String? subcategoryName;
  final String note;
  final String? destinationAccountName;
}

class LegacyLedgerFile {
  const LegacyLedgerFile({
    required this.name,
    required this.sha256,
    required this.rows,
  });

  final String name;
  final String sha256;
  final List<LegacyLedgerRow> rows;

  DateTime get firstDate =>
      rows.map((row) => row.date).reduce((a, b) => a.isBefore(b) ? a : b);

  DateTime get lastDate =>
      rows.map((row) => row.date).reduce((a, b) => a.isAfter(b) ? a : b);
}

LegacyLedgerFile parseLegacyLedgerCsv(String name, Uint8List bytes) {
  final content = _decodeCsv(bytes).replaceFirst('\uFEFF', '');
  final table = _parseCsvRows(content);
  if (table.length < 2) {
    throw FormatException('$name 中没有可导入的账单');
  }

  final headers = table.first.map(_normalizeHeader).toList();
  final legacyFormat =
      headers.contains('收支类型') &&
      headers.contains('类别') &&
      headers.contains('金额');
  final appFormat =
      headers.contains('类型') &&
      headers.contains('金额（元）') &&
      headers.contains('一级分类') &&
      headers.contains('二级分类');
  if (!headers.contains('日期') ||
      !headers.contains('账户') ||
      !headers.contains('备注') ||
      (!legacyFormat && !appFormat)) {
    throw FormatException('$name 的表头不符合支持的格式。支持鲨鱼记账 CSV 和本账本导出的 CSV');
  }

  final indexes = {for (var i = 0; i < headers.length; i++) headers[i]: i};
  String field(List<String> row, String header) {
    final index = indexes[header];
    return index == null || index >= row.length ? '' : row[index].trim();
  }

  final records = <LegacyLedgerRow>[];
  for (var rowIndex = 1; rowIndex < table.length; rowIndex++) {
    final row = table[rowIndex];
    if (row.every((cell) => cell.trim().isEmpty)) continue;
    final dateText = field(row, '日期');
    final typeText = field(row, legacyFormat ? '收支类型' : '类型');
    final type = _entryType(typeText);
    final amountText = field(row, legacyFormat ? '金额' : '金额（元）');
    final amount = parseCents(
      amountText.replaceAll(',', '').replaceAll('¥', '').replaceAll('￥', ''),
    );
    final account = field(row, '账户');
    final parentCategory = legacyFormat ? field(row, '类别') : field(row, '一级分类');
    final subcategory = legacyFormat ? '' : field(row, '二级分类');
    final destination = legacyFormat ? '' : field(row, '转入账户');
    final category = parentCategory.isEmpty ? subcategory : parentCategory;

    if (type == null) {
      throw FormatException('$name 第 $rowIndex 行的收支类型无法识别');
    }
    if (amount == null || amount <= 0) {
      throw FormatException('$name 第 $rowIndex 行的金额无效');
    }
    if (account.isEmpty) {
      throw FormatException('$name 第 $rowIndex 行缺少账户');
    }
    if (type == EntryType.transfer) {
      if (destination.isEmpty || account == destination) {
        throw FormatException('$name 第 $rowIndex 行的转账账户无效');
      }
    } else if (category.isEmpty) {
      throw FormatException('$name 第 $rowIndex 行缺少分类');
    }

    records.add(
      LegacyLedgerRow(
        date: _parseDate(dateText, name, rowIndex),
        type: type,
        amount: amount,
        accountName: account,
        categoryName: category,
        subcategoryName: subcategory.isEmpty || parentCategory.isEmpty
            ? null
            : subcategory,
        note: field(row, '备注'),
        destinationAccountName: destination.isEmpty ? null : destination,
      ),
    );
  }
  if (records.isEmpty) {
    throw FormatException('$name 中没有可导入的账单');
  }
  return LegacyLedgerFile(
    name: name,
    sha256: sha256.convert(bytes).toString(),
    rows: records,
  );
}

String _decodeCsv(Uint8List bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException {
    try {
      return gbk_bytes.decode(bytes);
    } on FormatException {
      throw const FormatException('文件既不是 UTF-8，也不是受支持的 GBK 编码');
    }
  }
}

String _normalizeHeader(String value) =>
    value.replaceFirst('\uFEFF', '').trim();

EntryType? _entryType(String value) => switch (value.trim().toLowerCase()) {
  '收入' || 'income' => EntryType.income,
  '支出' || 'expense' => EntryType.expense,
  '转账' || 'transfer' => EntryType.transfer,
  _ => null,
};

DateTime _parseDate(String value, String name, int rowIndex) {
  final normalized = value.trim().replaceAll('/', '-');
  final direct = DateTime.tryParse(normalized);
  if (direct != null) return direct;
  for (final pattern in [
    'yyyy年M月d日 H:mm:ss',
    'yyyy年M月d日 H:mm',
    'yyyy年M月d日',
    'yyyy-M-d H:mm:ss',
    'yyyy-M-d H:mm',
    'yyyy-M-d',
  ]) {
    try {
      return DateFormat(pattern).parseStrict(normalized);
    } on FormatException {
      continue;
    }
  }
  throw FormatException('$name 第 $rowIndex 行的日期无法识别');
}

List<List<String>> _parseCsvRows(String input) {
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;

  for (var index = 0; index < input.length; index++) {
    final character = input[index];
    if (quoted) {
      if (character == '"' &&
          index + 1 < input.length &&
          input[index + 1] == '"') {
        cell.write('"');
        index++;
      } else if (character == '"') {
        quoted = false;
      } else {
        cell.write(character);
      }
      continue;
    }
    if (character == '"' && cell.isEmpty) {
      quoted = true;
    } else if (character == ',') {
      row.add(cell.toString());
      cell.clear();
    } else if (character == '\n' || character == '\r') {
      row.add(cell.toString());
      cell.clear();
      if (row.any((value) => value.isNotEmpty)) rows.add(row);
      row = <String>[];
      if (character == '\r' &&
          index + 1 < input.length &&
          input[index + 1] == '\n') {
        index++;
      }
    } else {
      cell.write(character);
    }
  }
  if (quoted) throw const FormatException('CSV 中的双引号没有闭合');
  if (cell.isNotEmpty || row.isNotEmpty) {
    row.add(cell.toString());
    if (row.any((value) => value.isNotEmpty)) rows.add(row);
  }
  if (rows.any((item) => item.length != rows.first.length)) {
    throw const FormatException('CSV 各行的列数不一致');
  }
  return rows;
}
