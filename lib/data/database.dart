import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../models.dart';
import 'legacy_csv_importer.dart';

class AppDatabase extends GeneratedDatabase {
  AppDatabase(QueryExecutor executor) : super(executor);

  @override
  int get schemaVersion => 3;

  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];

  static Future<AppDatabase> open() async {
    final directory = await getApplicationDocumentsDirectory();
    return AppDatabase(
      NativeDatabase.createInBackground(
        File(path.join(directory.path, 'local_accounting.db')),
      ),
    );
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (_, oldVersion, newVersion) => transaction(() async {
      if (oldVersion < 2) {
        await customStatement('ALTER TABLE budgets RENAME TO old_budgets');
        await _createBudgets();
        await customStatement(
          'INSERT INTO budgets(month, amount) SELECT month, amount FROM old_budgets',
        );
        await customStatement('DROP TABLE old_budgets');
      }
      if (oldVersion < 3) {
        await _createImportedSources();
      }
    }),
    onCreate: (_) async {
      await customStatement('''
          CREATE TABLE accounts(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            icon TEXT NOT NULL,
            opening_balance INTEGER NOT NULL DEFAULT 0,
            is_archived INTEGER NOT NULL DEFAULT 0
          )
        ''');
      await customStatement('''
          CREATE TABLE categories(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            icon TEXT NOT NULL,
            type TEXT NOT NULL,
            parent_id INTEGER,
            sort_order INTEGER NOT NULL DEFAULT 0,
            is_archived INTEGER NOT NULL DEFAULT 0
          )
        ''');
      await customStatement('''
          CREATE TABLE entries(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            type TEXT NOT NULL,
            amount INTEGER NOT NULL,
            date INTEGER NOT NULL,
            account_id INTEGER NOT NULL,
            category_id INTEGER,
            to_account_id INTEGER,
            note TEXT NOT NULL DEFAULT '',
            created_at INTEGER NOT NULL
          )
        ''');
      await _createBudgets();
      await _createImportedSources();
      await _seed();
    },
  );

  Future<void> _createBudgets() => customStatement('''
    CREATE TABLE budgets(
      month TEXT NOT NULL,
      amount INTEGER NOT NULL,
      category_id INTEGER NOT NULL DEFAULT 0,
      PRIMARY KEY(month, category_id)
    )
  ''');

  Future<void> _createImportedSources() => customStatement('''
    CREATE TABLE imported_sources(
      source_hash TEXT PRIMARY KEY,
      source_name TEXT NOT NULL,
      imported_at INTEGER NOT NULL,
      row_count INTEGER NOT NULL
    )
  ''');

  Future<void> _seed() async {
    const accounts = [
      {'name': '现金', 'icon': '💵'},
      {'name': '银行卡', 'icon': '💳'},
      {'name': '微信零钱', 'icon': '💚'},
      {'name': '支付宝', 'icon': '🔵'},
    ];
    for (final account in accounts) {
      await _insert('accounts', {
        ...account,
        'opening_balance': 0,
        'is_archived': 0,
      });
    }
    const categories = <(String, String, String, List<String>)>[
      ('餐饮', '🍜', 'expense', ['早餐', '午餐', '晚餐', '饮品零食']),
      ('交通', '🚕', 'expense', ['公交地铁', '打车', '自驾']),
      ('购物', '🛍️', 'expense', ['日用品', '服饰', '数码']),
      ('居住', '🏠', 'expense', ['房租', '水电网费']),
      ('娱乐', '🎮', 'expense', ['电影演出', '游戏']),
      ('医疗', '💊', 'expense', ['药品', '门诊']),
      ('其他支出', '📦', 'expense', ['其他']),
      ('工资', '💰', 'income', ['基本工资', '补贴']),
      ('奖金', '🎁', 'income', ['绩效奖金', '年终奖']),
      ('兼职', '💼', 'income', ['项目收入']),
      ('其他收入', '✨', 'income', ['红包', '其他']),
    ];
    for (var index = 0; index < categories.length; index++) {
      final (name, icon, type, children) = categories[index];
      final parentId = await _insert('categories', {
        'name': name,
        'icon': icon,
        'type': type,
        'sort_order': index,
      });
      for (final (order, child) in children.indexed) {
        await _insert('categories', {
          'name': child,
          'icon': icon,
          'type': type,
          'parent_id': parentId,
          'sort_order': order,
        });
      }
    }
  }

  Future<List<Map<String, Object?>>> _rows(
    String table, {
    String? orderBy,
  }) async {
    final rows = await customSelect(
      'SELECT * FROM $table${orderBy == null ? '' : ' ORDER BY $orderBy'}',
    ).get();
    return rows.map((row) => row.data).toList();
  }

  Future<int> _insert(String table, Map<String, Object?> values) {
    final placeholders = List.filled(values.length, '?').join(', ');
    return customInsert(
      'INSERT INTO $table (${values.keys.join(', ')}) VALUES ($placeholders)',
      variables: values.values.map((value) => Variable(value)).toList(),
    );
  }

  Future<void> _update(String table, Map<String, Object?> values, int id) {
    final assignments = values.keys.map((key) => '$key = ?').join(', ');
    return customStatement('UPDATE $table SET $assignments WHERE id = ?', [
      ...values.values,
      id,
    ]);
  }

  Future<List<Account>> getAccounts() async {
    final rows = await _rows('accounts', orderBy: 'id');
    return rows.map(Account.fromMap).toList();
  }

  Future<List<Category>> getCategories() async {
    final rows = await _rows('categories', orderBy: 'sort_order, id');
    return rows.map(Category.fromMap).toList();
  }

  Future<List<LedgerEntry>> getEntries() async {
    final rows = await _rows('entries', orderBy: 'date DESC, id DESC');
    return rows.map(LedgerEntry.fromMap).toList();
  }

  Future<List<Budget>> getBudgets() async {
    final rows = await _rows('budgets', orderBy: 'month DESC');
    return rows.map(Budget.fromMap).toList();
  }

  Future<int> insertEntry(LedgerEntry entry) =>
      _insert('entries', entry.toMap(includeId: false));

  Future<void> updateEntry(LedgerEntry entry) async {
    await _update('entries', entry.toMap(includeId: false), entry.id);
  }

  Future<void> deleteEntry(int id) async {
    await customStatement('DELETE FROM entries WHERE id = ?', [id]);
  }

  Future<int> insertAccount(Account account) =>
      _insert('accounts', account.toMap()..remove('id'));

  Future<void> updateAccount(Account account) async {
    await _update('accounts', account.toMap()..remove('id'), account.id);
  }

  Future<int> insertCategory(Category category) =>
      _insert('categories', category.toMap()..remove('id'));

  Future<void> updateCategory(Category category) async {
    await _update('categories', category.toMap()..remove('id'), category.id);
  }

  Future<void> reorderCategories(List<Category> categories) async {
    await transaction(() async {
      for (final (order, item) in categories.indexed) {
        await _update('categories', {'sort_order': order}, item.id);
      }
    });
  }

  Future<void> moveCategory(int id, int? parentId, int sortOrder) => _update(
    'categories',
    {'parent_id': parentId, 'sort_order': sortOrder},
    id,
  );

  Future<void> upsertBudget(Budget budget) async {
    if (budget.amount == 0) {
      await customStatement(
        'DELETE FROM budgets WHERE month = ? AND category_id = ?',
        [budget.month, budget.categoryId],
      );
      return;
    }
    await customStatement(
      'INSERT INTO budgets(month, amount, category_id) VALUES (?, ?, ?) '
      'ON CONFLICT(month, category_id) DO UPDATE SET amount = excluded.amount',
      [budget.month, budget.amount, budget.categoryId],
    );
  }

  Future<Map<String, Object?>> exportData() => transaction(() async {
    return {
      'version': 3,
      'exportedAt': DateTime.now().toIso8601String(),
      'accounts': await _rows('accounts'),
      'categories': await _rows('categories'),
      'entries': await _rows('entries'),
      'budgets': await _rows('budgets'),
      'importedSources': await _rows('imported_sources'),
    };
  });

  Future<void> importData(Map<String, dynamic> data) async {
    final rows = validateBackup(data);
    await transaction(() async {
      for (final table in [
        'entries',
        'budgets',
        'categories',
        'accounts',
        'imported_sources',
      ]) {
        await customStatement('DELETE FROM $table');
      }
      for (final table in rows.entries) {
        for (final item in table.value) {
          await _insert(table.key, item);
        }
      }
    });
  }

  static Map<String, List<Map<String, Object?>>> validateBackup(
    Map<String, dynamic> data,
  ) {
    if (data['version'] != 1 && data['version'] != 2 && data['version'] != 3) {
      throw const FormatException('无法识别备份版本');
    }
    List<Map<String, Object?>> read(String key) => (data[key] as List)
        .map((row) => Map<String, Object?>.from(row as Map))
        .toList();

    final accounts = read('accounts').map(Account.fromMap).toList();
    final categories = read('categories').map(Category.fromMap).toList();
    final entries = read('entries').map(LedgerEntry.fromMap).toList();
    final budgets = read('budgets').map(Budget.fromMap).toList();
    final importedSources = data['version'] == 3
        ? read('importedSources')
        : <Map<String, Object?>>[];
    final accountIds = accounts.map((a) => a.id).toSet();
    final byId = {for (final category in categories) category.id: category};
    final monthPattern = RegExp(r'^[0-9]{4}-(0[1-9]|1[0-2])$');
    bool invalidCategory(Category category) {
      if (category.type == EntryType.transfer || category.name.trim().isEmpty)
        return true;
      if (category.parentId == null) return false;
      final parent = byId[category.parentId];
      return parent == null ||
          parent.parentId != null ||
          parent.type != category.type;
    }

    bool invalidEntry(LedgerEntry entry) {
      if (entry.amount <= 0 || !accountIds.contains(entry.accountId))
        return true;
      if (entry.type == EntryType.transfer) {
        return entry.categoryId != null ||
            !accountIds.contains(entry.toAccountId) ||
            entry.accountId == entry.toAccountId;
      }
      return entry.toAccountId != null ||
          byId[entry.categoryId]?.type != entry.type;
    }

    if (accounts.isEmpty ||
        accountIds.length != accounts.length ||
        accounts.any(
          (account) => account.id <= 0 || account.name.trim().isEmpty,
        ) ||
        byId.length != categories.length ||
        byId.keys.any((id) => id <= 0) ||
        categories.any(invalidCategory) ||
        entries.map((entry) => entry.id).toSet().length != entries.length ||
        entries.any(invalidEntry) ||
        budgets
                .map((budget) => (budget.month, budget.categoryId))
                .toSet()
                .length !=
            budgets.length ||
        budgets.any(
          (budget) =>
              budget.amount < 0 ||
              !monthPattern.hasMatch(budget.month) ||
              (budget.categoryId != 0 &&
                  (byId[budget.categoryId]?.type != EntryType.expense ||
                      byId[budget.categoryId]?.parentId != null)),
        ) ||
        importedSources.any(
          (source) =>
              source['source_hash'] is! String ||
              !RegExp(
                r'^[a-f0-9]{64}$',
              ).hasMatch(source['source_hash'] as String) ||
              source['source_name'] is! String ||
              source['imported_at'] is! int ||
              source['row_count'] is! int ||
              (source['row_count'] as int) <= 0,
        ) ||
        importedSources.map((source) => source['source_hash']).toSet().length !=
            importedSources.length) {
      throw const FormatException('备份中的账户、分类、账单或预算有误');
    }
    return {
      'accounts': accounts.map((row) => row.toMap()).toList(),
      'categories': categories.map((row) => row.toMap()).toList(),
      'entries': entries.map((row) => row.toMap()).toList(),
      'budgets': budgets.map((row) => row.toMap()).toList(),
      'imported_sources': importedSources,
    };
  }

  Future<LegacyImportResult> importLegacyFiles(
    List<LegacyLedgerFile> files,
  ) async {
    final importedHashes = <String>{};
    var skippedFiles = 0;
    var importedRows = 0;

    await transaction(() async {
      importedHashes.addAll(
        (await _rows(
          'imported_sources',
        )).map((source) => source['source_hash'] as String),
      );
      final accounts = await getAccounts();
      final categories = await getCategories();
      final accountIds = {
        for (final account in accounts)
          _normalizeName(account.name): account.id,
      };
      final rootCategoryIds = <String, int>{};
      final childCategoryIds = <String, int>{};

      for (final category in categories) {
        if (category.parentId == null) {
          rootCategoryIds[_categoryKey(category.type, category.name)] =
              category.id;
        } else {
          childCategoryIds[_childCategoryKey(
                category.parentId!,
                category.name,
              )] =
              category.id;
        }
      }

      int ensureAccount(String name) {
        final normalized = _normalizeName(name);
        final knownId = accountIds[normalized];
        if (knownId != null) return knownId;
        throw StateError('账户应当在导入事务中预先建立');
      }

      Future<int> createAccount(String name) async {
        final id = await insertAccount(
          Account(id: 0, name: name, icon: '📁', openingBalance: 0),
        );
        accountIds[_normalizeName(name)] = id;
        return id;
      }

      Future<int> ensureRootCategory(EntryType type, String name) async {
        final key = _categoryKey(type, name);
        final knownId = rootCategoryIds[key];
        if (knownId != null) return knownId;
        final id = await insertCategory(
          Category(
            id: 0,
            name: name,
            icon: type == EntryType.expense ? '📁' : '✨',
            type: type,
            sortOrder: categories.length,
          ),
        );
        rootCategoryIds[key] = id;
        return id;
      }

      Future<int> ensureCategory(LegacyLedgerRow row) async {
        final rootId = await ensureRootCategory(row.type, row.categoryName);
        final subcategory = row.subcategoryName;
        if (subcategory == null) return rootId;
        final key = _childCategoryKey(rootId, subcategory);
        final knownId = childCategoryIds[key];
        if (knownId != null) return knownId;
        final id = await insertCategory(
          Category(
            id: 0,
            name: subcategory,
            icon: row.type == EntryType.expense ? '📁' : '✨',
            type: row.type,
            parentId: rootId,
            sortOrder: categories.length,
          ),
        );
        childCategoryIds[key] = id;
        return id;
      }

      final pendingFiles = <LegacyLedgerFile>[];
      for (final file in files) {
        if (importedHashes.add(file.sha256)) {
          pendingFiles.add(file);
        } else {
          skippedFiles++;
        }
      }

      final accountNames = <String>{
        for (final file in pendingFiles)
          for (final row in file.rows) row.accountName,
        for (final file in pendingFiles)
          for (final row in file.rows)
            if (row.destinationAccountName != null) row.destinationAccountName!,
      };
      for (final name in accountNames) {
        if (!accountIds.containsKey(_normalizeName(name))) {
          await createAccount(name);
        }
      }

      for (final file in pendingFiles) {
        for (final row in file.rows) {
          final accountId = ensureAccount(row.accountName);
          final categoryId = row.type == EntryType.transfer
              ? null
              : await ensureCategory(row);
          final destinationAccountId = row.destinationAccountName == null
              ? null
              : ensureAccount(row.destinationAccountName!);
          await insertEntry(
            LedgerEntry(
              id: 0,
              type: row.type,
              amount: row.amount,
              date: row.date,
              accountId: accountId,
              categoryId: categoryId,
              toAccountId: destinationAccountId,
              note: row.note,
            ),
          );
        }
        await customInsert(
          'INSERT INTO imported_sources(source_hash, source_name, imported_at, row_count) '
          'VALUES (?, ?, ?, ?)',
          variables: [
            Variable(file.sha256),
            Variable(file.name),
            Variable(DateTime.now().millisecondsSinceEpoch),
            Variable(file.rows.length),
          ],
        );
        importedRows += file.rows.length;
      }
    });

    return LegacyImportResult(
      importedRows: importedRows,
      skippedFiles: skippedFiles,
    );
  }

  static String _normalizeName(String value) => value.trim().toLowerCase();

  static String _categoryKey(EntryType type, String name) =>
      '${type.value}\u0000${_normalizeName(name)}';

  static String _childCategoryKey(int parentId, String name) =>
      '$parentId\u0000${_normalizeName(name)}';

  Future<String> exportJson() async => jsonEncode(await exportData());
}

class LegacyImportResult {
  const LegacyImportResult({
    required this.importedRows,
    required this.skippedFiles,
  });

  final int importedRows;
  final int skippedFiles;
}
