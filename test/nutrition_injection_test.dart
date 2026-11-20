import 'package:digigym/client.dart' as real;
import 'package:digigym/screens/calorie_tracker_screen.dart';
import 'package:digigym/services/nutrition_data_source.dart';
import 'package:digigym/widgets/dashboard_card_action.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Nutrition implements NutritionDataSource {
  final List<FoodEntry> entries = [];
  @override
  Future<List<MealOption>> getMyMealOptions() async => [];
  @override
  Future<List<FoodEntry>> findFoodEntries(DateTime day) async =>
      List.of(entries);
  @override
  Future<FoodEntry> addFoodEntry(String name, int calories, DateTime at) async {
    final row = FoodEntry(
      id: 1,
      authUserId: UuidValue.fromString('00000000-0000-4000-8000-000000000117'),
      name: name,
      calories: calories,
      consumedAt: at,
    );
    entries.add(row);
    return row;
  }

  @override
  Future<FoodEntry?> updateFoodEntry(
    int id,
    String name,
    int calories,
    DateTime at,
  ) async {
    final row = entries.single.copyWith(
      name: name,
      calories: calories,
      consumedAt: at,
    );
    entries[0] = row;
    return row;
  }

  @override
  Future<bool> deleteFoodEntry(int id) async {
    entries.removeWhere((row) => row.id == id);
    return true;
  }
}

void main() {
  testWidgets(
    'food CRUD uses explicit injection without initializing Serverpod',
    (tester) async {
      final source = _Nutrition();
      expect(() => real.client, throwsA(isA<Error>()));
      await tester.pumpWidget(
        MaterialApp(home: CalorieTrackerScreen(dataSource: source)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Food entries (local day)'), findsOneWidget);
      await tester.tap(find.byType(DashboardCardAction));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Breakfast');
      await tester.enterText(find.byType(TextField).last, '400');
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(source.entries.single.calories, 400);
      await tester.tap(find.text('Breakfast'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '500');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(source.entries.single.calories, 500);
      await tester.tap(find.text('Breakfast'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(source.entries, isEmpty);
      expect(() => real.client, throwsA(isA<Error>()));
    },
  );
}
