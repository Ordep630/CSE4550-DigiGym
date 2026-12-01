import 'grocery_item.dart';

/// An account-owned immutable snapshot, never another active checklist.
class SavedGroceryList {
  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<GroceryItem> entries;

  SavedGroceryList({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    required Iterable<GroceryItem> entries,
  }) : entries = List.unmodifiable(
         entries.map((item) => item.withPurchased(false)),
       );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'entries': [for (final item in entries) item.toJson()..remove('purchased')],
  };

  factory SavedGroceryList.fromJson(Map<String, dynamic> json) =>
      SavedGroceryList(
        id: json['id'] as String,
        name: json['name'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
        entries: [
          for (final row in json['entries'] as List)
            GroceryItem.fromJson({
              ...Map<String, dynamic>.from(row as Map),
              'purchased': false,
            }),
        ],
      );
}
