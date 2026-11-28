import 'package:digigym/models/exercise_tutorials.dart';
import 'package:digigym/widgets/exercise_tutorial_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('exerciseTutorials data', () {
    test('lists all 22 exercises with unique names and real descriptions', () {
      expect(exerciseTutorials, hasLength(22));
      final names = exerciseTutorials.map((e) => e.name).toList();
      expect(names.toSet(), hasLength(names.length));
      for (final tutorial in exerciseTutorials) {
        expect(tutorial.name.trim(), isNotEmpty);
        expect(tutorial.description.trim(), isNotEmpty);
        final video = Uri.parse(tutorial.videoUrl);
        expect(video.scheme, 'https');
        expect(video.host, anyOf('www.youtube.com', 'youtube.com', 'youtu.be'));
        expect(video.path, isNotEmpty);
      }
    });
  });

  group('ExerciseTutorialList', () {
    Future<void> pump(WidgetTester tester) => tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: ExerciseTutorialList()),
        ),
      ),
    );

    testWidgets('expands and collapses and shows no sets or rest', (
      tester,
    ) async {
      await pump(tester);
      final first = exerciseTutorials.first;
      expect(find.text(first.description), findsNothing);

      await tester.tap(find.text(first.name));
      await tester.pumpAndSettle();
      expect(find.text(first.description), findsOneWidget);
      expect(find.textContaining('Rest'), findsNothing);
      expect(find.textContaining('sets'), findsNothing);

      await tester.tap(find.text(first.name));
      await tester.pumpAndSettle();
      expect(find.text(first.description), findsNothing);
    });

    testWidgets('accepts its own custom list', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ExerciseTutorialList(
              tutorials: [
                ExerciseTutorial(
                  name: 'Test move',
                  description: 'Test text',
                  videoUrl: 'https://example.com/tutorial',
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.text('Test move'), findsOneWidget);
    });
  });
}
