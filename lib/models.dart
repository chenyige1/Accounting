enum EntryType { expense, income, transfer }

extension EntryTypeValue on EntryType {
  String get value {
    switch (this) {
      case EntryType.expense:
        return 'expense';
      case EntryType.income:
        return 'income';
      case EntryType.transfer:
        return 'transfer';
    }
  }

  String get label {
    switch (this) {
      case EntryType.expense:
        return '支出';
      case EntryType.income:
        return '收入';
      case EntryType.transfer:
        return '转账';
    }
  }
}

EntryType entryTypeFromValue(String value) => EntryType.values.firstWhere(
  (type) => type.value == value,
  orElse: () => throw FormatException('未知账单类型', value),
);

class Account {
  const Account({
    required this.id,
    required this.name,
    required this.icon,
    required this.openingBalance,
    this.isArchived = false,
  });

  final int id;
  final String name;
  final String icon;
  final int openingBalance;
  final bool isArchived;

  factory Account.fromMap(Map<String, Object?> map) => Account(
    id: map['id'] as int,
    name: map['name'] as String,
    icon: map['icon'] as String,
    openingBalance: map['opening_balance'] as int,
    isArchived: (map['is_archived'] as int? ?? 0) == 1,
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'icon': icon,
    'opening_balance': openingBalance,
    'is_archived': isArchived ? 1 : 0,
  };
}

class Category {
  const Category({
    required this.id,
    required this.name,
    required this.icon,
    required this.type,
    this.parentId,
    this.sortOrder = 0,
    this.isArchived = false,
  });

  final int id;
  final String name;
  final String icon;
  final EntryType type;
  final int? parentId;
  final int sortOrder;
  final bool isArchived;

  factory Category.fromMap(Map<String, Object?> map) => Category(
    id: map['id'] as int,
    name: map['name'] as String,
    icon: map['icon'] as String,
    type: entryTypeFromValue(map['type'] as String),
    parentId: map['parent_id'] as int?,
    sortOrder: map['sort_order'] as int? ?? 0,
    isArchived: (map['is_archived'] as int? ?? 0) == 1,
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'icon': icon,
    'type': type.value,
    'parent_id': parentId,
    'sort_order': sortOrder,
    'is_archived': isArchived ? 1 : 0,
  };
}

class LedgerEntry {
  const LedgerEntry({
    required this.id,
    required this.type,
    required this.amount,
    required this.date,
    required this.accountId,
    this.categoryId,
    this.toAccountId,
    this.note = '',
    this.createdAt,
  });

  final int id;
  final EntryType type;
  final int amount;
  final DateTime date;
  final int accountId;
  final int? categoryId;
  final int? toAccountId;
  final String note;
  final DateTime? createdAt;

  factory LedgerEntry.fromMap(Map<String, Object?> map) => LedgerEntry(
    id: map['id'] as int,
    type: entryTypeFromValue(map['type'] as String),
    amount: map['amount'] as int,
    date: DateTime.fromMillisecondsSinceEpoch(map['date'] as int),
    accountId: map['account_id'] as int,
    categoryId: map['category_id'] as int?,
    toAccountId: map['to_account_id'] as int?,
    note: map['note'] as String? ?? '',
    createdAt: map['created_at'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
  );

  Map<String, Object?> toMap({bool includeId = true}) => {
    if (includeId) 'id': id,
    'type': type.value,
    'amount': amount,
    'date': date.millisecondsSinceEpoch,
    'account_id': accountId,
    'category_id': categoryId,
    'to_account_id': toAccountId,
    'note': note,
    'created_at': (createdAt ?? DateTime.now()).millisecondsSinceEpoch,
  };
}

class Budget {
  const Budget({
    required this.month,
    required this.amount,
    this.categoryId = 0,
  });

  final String month;
  final int amount;
  final int categoryId;

  factory Budget.fromMap(Map<String, Object?> map) => Budget(
    month: map['month'] as String,
    amount: map['amount'] as int,
    categoryId: map['category_id'] as int? ?? 0,
  );

  Map<String, Object?> toMap() => {
    'month': month,
    'amount': amount,
    'category_id': categoryId,
  };
}
