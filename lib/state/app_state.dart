import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../data/database.dart';
import '../data/legacy_csv_importer.dart';
import '../models.dart';

class AppState extends ChangeNotifier {
  AppState(this.database);

  final AppDatabase database;
  List<Account> accounts = [];
  List<Category> categories = [];
  List<LedgerEntry> entries = [];
  List<Budget> budgets = [];
  DateTime selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  bool isLoading = true;

  Future<void> load() async {
    isLoading = true;
    notifyListeners();
    accounts = await database.getAccounts();
    categories = await database.getCategories();
    entries = await database.getEntries();
    budgets = await database.getBudgets();
    isLoading = false;
    notifyListeners();
  }

  List<LedgerEntry> get monthEntries => entriesForMonth(selectedMonth);

  List<LedgerEntry> entriesForMonth(DateTime month) => entries.where((entry) {
    return entry.date.year == month.year && entry.date.month == month.month;
  }).toList();

  List<LedgerEntry> entriesForYear(int year) =>
      entries.where((entry) => entry.date.year == year).toList();

  int totalForEntries(Iterable<LedgerEntry> periodEntries, EntryType type) =>
      periodEntries
          .where((entry) => entry.type == type)
          .fold(0, (sum, entry) => sum + entry.amount);

  int totalFor(EntryType type) => monthEntries
      .where((entry) => entry.type == type)
      .fold(0, (sum, entry) => sum + entry.amount);

  int get monthlyIncome => totalFor(EntryType.income);
  int get monthlyExpense => totalFor(EntryType.expense);
  int get monthlyBalance => monthlyIncome - monthlyExpense;

  int? get lastAccountId => entries
      .where((entry) => accountById(entry.accountId)?.isArchived == false)
      .firstOrNull
      ?.accountId;

  List<Budget> get monthBudgets =>
      budgets.where((item) => item.month == monthKey(selectedMonth)).toList();

  Budget? get currentBudget =>
      monthBudgets.where((item) => item.categoryId == 0).firstOrNull;

  Category? rootCategory(int? id) {
    final category = categoryById(id);
    return categoryById(category?.parentId) ?? category;
  }

  String monthKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}';

  Account? accountById(int id) =>
      accounts.where((item) => item.id == id).firstOrNull;

  Category? categoryById(int? id) =>
      id == null ? null : categories.where((item) => item.id == id).firstOrNull;

  List<String> commonNotes(EntryType type, int? categoryId) {
    if (type != EntryType.transfer && categoryId == null) return [];
    final counts = <String, int>{};
    final latest = <String, DateTime>{};
    for (final entry in entries) {
      if (entry.type != type || entry.categoryId != categoryId) continue;
      final note = entry.note.trim();
      if (note.isEmpty || note.length > 80) continue;
      counts.update(note, (count) => count + 1, ifAbsent: () => 1);
      latest.update(
        note,
        (date) => entry.date.isAfter(date) ? entry.date : date,
        ifAbsent: () => entry.date,
      );
    }
    final notes = counts.keys.toList()
      ..sort((a, b) {
        final frequency = counts[b]!.compareTo(counts[a]!);
        return frequency != 0 ? frequency : latest[b]!.compareTo(latest[a]!);
      });
    return notes.take(6).toList();
  }

  int accountBalance(Account account) {
    var balance = account.openingBalance;
    for (final entry in entries) {
      if (entry.type == EntryType.income && entry.accountId == account.id)
        balance += entry.amount;
      if (entry.type == EntryType.expense && entry.accountId == account.id)
        balance -= entry.amount;
      if (entry.type == EntryType.transfer) {
        if (entry.accountId == account.id) balance -= entry.amount;
        if (entry.toAccountId == account.id) balance += entry.amount;
      }
    }
    return balance;
  }

  Future<void> addEntry(LedgerEntry entry) async {
    final id = await database.insertEntry(entry);
    entries = [entry.copyWith(id: id), ...entries]
      ..sort((a, b) => b.date.compareTo(a.date));
    notifyListeners();
  }

  Future<void> updateEntry(LedgerEntry entry) async {
    await database.updateEntry(entry);
    final index = entries.indexWhere((item) => item.id == entry.id);
    if (index >= 0) entries[index] = entry;
    entries.sort((a, b) => b.date.compareTo(a.date));
    notifyListeners();
  }

  Future<void> deleteEntry(LedgerEntry entry) async {
    await database.deleteEntry(entry.id);
    entries.removeWhere((item) => item.id == entry.id);
    notifyListeners();
  }

  Future<void> addAccount(String name, String icon, int openingBalance) async {
    final id = await database.insertAccount(
      Account(id: 0, name: name, icon: icon, openingBalance: openingBalance),
    );
    accounts = [
      ...accounts,
      Account(id: id, name: name, icon: icon, openingBalance: openingBalance),
    ];
    notifyListeners();
  }

  Future<void> editAccount(Account account) async {
    await database.updateAccount(account);
    accounts = await database.getAccounts();
    notifyListeners();
  }

  Future<void> addCategory(
    String name,
    EntryType type,
    String icon, {
    int? parentId,
  }) async {
    final order = categories
        .where((item) => item.type == type && item.parentId == parentId)
        .fold(
          0,
          (next, item) => item.sortOrder >= next ? item.sortOrder + 1 : next,
        );
    await database.insertCategory(
      Category(
        id: 0,
        name: name,
        icon: icon,
        type: type,
        parentId: parentId,
        sortOrder: order,
      ),
    );
    categories = await database.getCategories();
    notifyListeners();
  }

  Future<void> reorderCategories(List<Category> ordered) async {
    await database.reorderCategories(ordered);
    categories = await database.getCategories();
    notifyListeners();
  }

  Future<void> archiveCategory(Category category, bool archived) async {
    final updated = Category(
      id: category.id,
      name: category.name,
      icon: category.icon,
      type: category.type,
      parentId: category.parentId,
      sortOrder: category.sortOrder,
      isArchived: archived,
    );
    await database.updateCategory(updated);
    final index = categories.indexWhere((item) => item.id == category.id);
    if (index >= 0) categories[index] = updated;
    notifyListeners();
  }

  Future<void> editCategory(
    Category category, {
    String? name,
    String? icon,
  }) async {
    final updated = Category(
      id: category.id,
      name: name ?? category.name,
      icon: icon ?? category.icon,
      type: category.type,
      parentId: category.parentId,
      sortOrder: category.sortOrder,
      isArchived: category.isArchived,
    );
    await database.updateCategory(updated);
    final index = categories.indexWhere((item) => item.id == category.id);
    if (index >= 0) categories[index] = updated;
    notifyListeners();
  }

  List<Category> categoryParentOptions(Category category) => categories
      .where(
        (parent) =>
            parent.id != category.id &&
            parent.parentId == null &&
            parent.type == category.type &&
            !parent.isArchived,
      )
      .toList();

  bool hasSubcategories(int categoryId) =>
      categories.any((item) => item.parentId == categoryId);

  Future<void> moveCategory(int id, int? parentId) async {
    final category = categoryById(id);
    if (category == null) throw StateError('分类已不存在');
    if (category.parentId == parentId) return;
    if (parentId != null &&
        (hasSubcategories(id) ||
            !categoryParentOptions(
              category,
            ).any((parent) => parent.id == parentId))) {
      throw StateError('请选择同一收支类型下的一级分类，并确保当前分类没有细分');
    }
    final peers = categories.where(
      (item) => item.type == category.type && item.parentId == parentId,
    );
    if (peers.any(
      (item) =>
          item.name.trim().toLowerCase() == category.name.trim().toLowerCase(),
    )) {
      throw StateError('目标层级已有同名分类，请先改名');
    }
    final order = peers.fold(
      0,
      (next, item) => item.sortOrder >= next ? item.sortOrder + 1 : next,
    );
    await database.moveCategory(id, parentId, order);
    categories = await database.getCategories();
    notifyListeners();
  }

  Future<void> setBudget(int amount, {int categoryId = 0}) async {
    final budget = Budget(
      month: monthKey(selectedMonth),
      amount: amount,
      categoryId: categoryId,
    );
    await database.upsertBudget(budget);
    budgets = await database.getBudgets();
    notifyListeners();
  }

  Future<void> replaceFromBackup(Map<String, dynamic> data) async {
    await database.importData(data);
    await load();
  }

  Future<LegacyImportResult> importLegacyFiles(
    List<LegacyLedgerFile> files,
  ) async {
    final result = await database.importLegacyFiles(files);
    await load();
    return result;
  }

  void changeMonth(DateTime date) {
    selectedMonth = DateTime(date.year, date.month);
    notifyListeners();
  }
}

extension LedgerEntryCopy on LedgerEntry {
  LedgerEntry copyWith({int? id}) => LedgerEntry(
    id: id ?? this.id,
    type: type,
    amount: amount,
    date: date,
    accountId: accountId,
    categoryId: categoryId,
    toAccountId: toAccountId,
    note: note,
    createdAt: createdAt,
  );
}
