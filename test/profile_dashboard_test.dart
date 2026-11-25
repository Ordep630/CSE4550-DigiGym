import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/profile_details_screen.dart';
import 'package:digigym/screens/profile_photo_crop_screen.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/widgets/dashboard_number.dart';
import 'package:digigym/widgets/digigym_form_components.dart';
import 'package:digigym/widgets/profile_components.dart';
import 'package:digigym/widgets/profile_fitness_dashboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_digigym_api.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

const review = bool.fromEnvironment('PROFILE_REVIEW');
const captureKey = ValueKey('profile-review-capture');
Finder key(String value) => find.byKey(ValueKey(value));

Future<void> dashboard(
  WidgetTester tester, {
  double width = 426,
  double height = 952,
  double scale = 1,
  bool light = false,
  UserProfile? user,
  ImageProvider? image,
  bool fixture = false,
  VoidCallback? onEditPhoto,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final base = light
      ? DigiGymDashboardTheme.light(ThemeData(platform: TargetPlatform.android))
      : DigiGymDashboardTheme.dark(ThemeData(platform: TargetPlatform.android));
  await tester.pumpWidget(
    MaterialApp(
      theme: DigiGymDashboardTheme.content(base),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: RepaintBoundary(
        key: captureKey,
        child: ProfileDestinationScaffold(
          title: fixture ? 'Profile Details · test fixture' : 'Profile Details',
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ProfileFitnessDashboard(
              user: user ?? testUser(),
              image: image,
              onEditPhoto: onEditPhoto ?? () {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> capture(WidgetTester tester, String name) async {
  if (!review) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(captureKey),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!
        .buffer
        .asUint8List();
    image.dispose();
    final folder = await Directory('build/profile22-review')
        .create(recursive: true);
    await File('${folder.path}/$name.png').writeAsBytes(bytes);
  });
}

void main() {
  setUpAll(loadWorkoutVisualFonts);

  testWidgets('phone uses two-column read-only tiles and a prominent avatar', (
    tester,
  ) async {
    final user = testUser();
    final bmi = user.bmi;
    var photoEdits = 0;
    await dashboard(tester, user: user, onEditPhoto: () => photoEdits++);
    expect(key('profile-dashboard-header-phone'), findsOneWidget);
    expect(
      tester.widget<ProfileAvatar>(key('profile-details-avatar')).size,
      152,
    );
    expect(find.byType(ProfileDashboardTile), findsNWidgets(8));
    expect(
      tester
          .widgetList<ProfileDashboardTile>(find.byType(ProfileDashboardTile))
          .map((w) => w.label),
      [
        'Height',
        'Weight',
        'Body Type',
        'BMI',
        'Fitness Goal',
        'Fitness Level',
        'Workout Time',
        'Diet Preference',
      ],
    );
    expect(find.byType(DashboardNumber), findsNothing);
    expect(find.text('Age'), findsNothing);
    expect(find.text('Personal Information'), findsNothing);
    expect(key('profile-personal-information'), findsNothing);
    expect(tester.widget<Text>(key('profile-details-email')).data, user.email);
    expect(
      tester.getRect(key('profile-details-email')).top,
      tester.getRect(key('profile-details-name')).bottom + 6,
    );
    for (final id in ['height', 'weight', 'bmi']) {
      final tile = tester.widget<ProfileDashboardTile>(
        find.byWidgetPredicate((w) => w is ProfileDashboardTile && w.id == id),
      );
      final value = tester.widget<Text>(
        find.descendant(
          of: key('profile-stat-$id'),
          matching: find.text(tile.value),
        ),
      );
      expect(value.style?.fontFamily, DigiGymDashboardTheme.textFont);
      expect(value.style?.fontWeight, FontWeight.w600);
    }
    final avatar = tester.getRect(key('profile-details-avatar'));
    final camera = tester.getRect(key('profile-photo-camera'));
    final target = tester.getRect(key('edit-profile-picture'));
    expect(camera.size, const Size(38, 38));
    expect(target.size, const Size(48, 48));
    expect(camera.center.dx, greaterThan(avatar.center.dx));
    expect(camera.center.dy, greaterThan(avatar.center.dy));
    expect(camera.overlaps(avatar), isTrue);
    expect(
      (camera.center - avatar.center).distance,
      inInclusiveRange(avatar.width * .45, avatar.width * .6),
    );
    expect(find.byType(OutlinedButton), findsNothing);
    expect(find.text('Edit Photo'), findsNothing);
    final semantics = tester.ensureSemantics();
    expect(
      tester
          .getSemantics(key('edit-profile-picture'))
          .getSemanticsData()
          .hasAction(ui.SemanticsAction.tap),
      isTrue,
    );
    await tester.tap(key('edit-profile-picture'));
    await tester.pumpAndSettle();
    expect(photoEdits, 1);
    semantics.dispose();
    for (final (left, right) in [
      ('height', 'weight'),
      ('body-type', 'bmi'),
      ('goal', 'level'),
      ('time', 'diet'),
    ]) {
      final a = tester.getRect(key('profile-stat-$left'));
      final b = tester.getRect(key('profile-stat-$right'));
      expect(a.top, b.top);
      expect(a.height, b.height);
      expect(a.height, greaterThanOrEqualTo(118));
      expect(b.left - a.right, 12);
    }
    for (final tile in tester.widgetList<ProfileDashboardTile>(
      find.byType(ProfileDashboardTile),
    )) {
      expect(
        find.descendant(
          of: key('profile-stat-${tile.id}'),
          matching: find.byType(InkWell),
        ),
        findsNothing,
      );
    }
    expect(find.byType(TextField), findsNothing);
    expect(user.bmi, bmi);
    expect(user.age, 28);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'long values, narrow phones and large text grow without clipping',
    (tester) async {
      final user =
          testUser(
              name: 'Alexandra María Verylongfamilyname Rivera',
              email:
                  '${List.filled(8, 'averylongaddress').join()}@example.test',
            )
            ..dietaryPreference =
                'A longer saved dietary preference with multiple words'
            ..fitnessGoal = 'Build Muscle and Improve Overall Fitness'
            ..height = 213.36
            ..workoutTime = 125;
      for (final width in [280.0, 320.0, 426.0, 900.0]) {
        for (final scale in [1.0, 2.0, 3.0]) {
          await dashboard(tester, width: width, scale: scale, user: user);
          for (final tile in tester.widgetList<ProfileDashboardTile>(
            find.byType(ProfileDashboardTile),
          )) {
            final rect = tester.getRect(key('profile-stat-${tile.id}'));
            expect(rect.left, greaterThanOrEqualTo(20));
            expect(rect.right, lessThanOrEqualTo(width - 20));
          }
          await tester.ensureVisible(key('profile-stat-diet'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$width at $scale');
        }
      }
    },
  );

  testWidgets(
    'final row clears gesture and navigation insets on phone and wide screens',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      for (final size in [const Size(320, 640), const Size(1280, 800)]) {
        tester.view.physicalSize = size;
        for (final (safe, gesture) in [
          (0.0, 0.0),
          (0.0, 24.0),
          (24.0, 24.0),
          (48.0, 0.0),
        ]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: DigiGymDashboardTheme.dark(
                ThemeData(platform: TargetPlatform.android),
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  padding: EdgeInsets.only(bottom: safe),
                  viewPadding: EdgeInsets.only(bottom: safe),
                  systemGestureInsets: EdgeInsets.only(bottom: gesture),
                ),
                child: child!,
              ),
              home: ProfileDetailsScreen(user: testUser()),
            ),
          );
          await tester.pumpAndSettle();
          final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
          scroll.position.jumpTo(scroll.position.maxScrollExtent);
          await tester.pumpAndSettle();
          final inset = safe > gesture ? safe : gesture;
          for (final id in ['time', 'diet']) {
            final rect = tester.getRect(key('profile-stat-$id'));
            expect(
              rect.bottom,
              lessThanOrEqualTo(size.height - inset - 32 + .01),
            );
            expect(
              rect.top,
              greaterThanOrEqualTo(tester.getRect(find.byType(AppBar)).bottom),
            );
          }
          expect(
            tester.takeException(),
            isNull,
            reason: '$size safe=$safe gesture=$gesture',
          );
        }
      }
    },
  );

  testWidgets(
    'missing measurements and preferences never display NaN or infinity',
    (tester) async {
      final user = testUser()
        ..height = double.nan
        ..weight = double.infinity
        ..age = 0
        ..workoutTime = 0
        ..fitnessGoal = ''
        ..fitnessLevel = ' '
        ..bodyType = ''
        ..dietaryPreference = '';
      await dashboard(tester, user: user);
      expect(
        tester
            .widgetList<ProfileDashboardTile>(find.byType(ProfileDashboardTile))
            .map((w) => w.value),
        everyElement('Not set'),
      );
      expect(find.textContaining('NaN'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'wide layout shares sections, caps width and stacks at large text',
    (tester) async {
      await dashboard(tester, width: 1440, height: 1000);
      expect(key('profile-dashboard-header-wide'), findsOneWidget);
      expect(key('profile-dashboard-sections-wide'), findsOneWidget);
      expect(tester.getSize(key('profile-fitness-dashboard')).width, 1080);
      expect(
        tester.getRect(find.text('Body Stats')).top,
        tester.getRect(find.text('Fitness Profile')).top,
      );
      expect(
        tester.widget<ProfileAvatar>(key('profile-details-avatar')).size,
        144,
      );
      await dashboard(tester, width: 1000, scale: 2);
      expect(key('profile-dashboard-header-phone'), findsOneWidget);
      expect(key('profile-dashboard-sections-wide'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'iOS details use two grouped lists with no duplicate embedded identity',
    (tester) async {
      for (final embedded in [false, true]) {
        final details = ProfileDetailsScreen(
          user: testUser(),
          embedded: embedded,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: TargetPlatform.iOS),
            home: embedded
                ? Scaffold(body: SingleChildScrollView(child: details))
                : details,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ProfileFitnessDashboard), findsOneWidget);
        expect(find.byType(ProfileGroupedList), findsNWidgets(2));
        expect(find.byType(ProfileDashboardTile), findsNothing);
        expect(
          key('profile-details-avatar'),
          embedded ? findsNothing : findsOneWidget,
        );
        expect(find.text('Age'), findsNothing);
        expect(find.text('Personal Information'), findsNothing);
        expect(
          tester
              .widget<ProfileFitnessDashboard>(
                find.byType(ProfileFitnessDashboard),
              )
              .preferHorizontalHeader,
          embedded,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'actual cropped image renders in phone and wide dashboard themes',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(426, 952);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      // A visibly labeled, non-personal test pattern. Never saved to an account.
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 400, 200),
        Paint()..color = Colors.blueGrey,
      );
      canvas.drawRect(
        const Rect.fromLTWH(200, 0, 200, 200),
        Paint()..color = Colors.teal,
      );
      final picture = recorder.endRecording();
      final data = (await tester.runAsync(() async {
        final source = await picture.toImage(400, 200);
        final bytes = (await source.toByteData(format: ui.ImageByteFormat.png))!
            .buffer
            .asUint8List();
        source.dispose();
        picture.dispose();
        return bytes;
      }))!;
      Uint8List? cropped;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.android),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  cropped = await cropProfilePhoto(context, data),
              child: const Text('Crop test image'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Crop test image'));
      final preview = key('preview-profile-crop');
      Future<void> waitFor(bool Function() done) async {
        for (var i = 0; i < 200 && !done(); i++) {
          await tester.pump(const Duration(milliseconds: 16));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
        }
        expect(done(), isTrue);
        await tester.pumpAndSettle();
      }

      await waitFor(
        () =>
            preview.evaluate().isNotEmpty &&
            tester.widget<DigiGymPrimaryButton>(preview).onPressed != null,
      );
      await tester.tap(preview);
      await waitFor(() => cropped != null);
      final codec = (await tester.runAsync(
        () => ui.instantiateImageCodec(cropped!),
      ))!;
      final frame = (await tester.runAsync(codec.getNextFrame))!;
      expect(frame.image.width, frame.image.height);
      frame.image.dispose();
      codec.dispose();
      for (final light in [false, true]) {
        await dashboard(
          tester,
          image: MemoryImage(cropped!),
          light: light,
          height: 1720,
          fixture: true,
          user: testUser(name: 'Profile review fixture'),
        );
        expect(
          tester.widget<ProfileAvatar>(key('profile-details-avatar')).image,
          isA<MemoryImage>(),
        );
        expect(
          tester
              .widgetList<DashboardGlassCard>(find.byType(DashboardGlassCard))
              .every((w) => w.variant == DashboardGlassVariant.pearl),
          isTrue,
        );
        expect(tester.takeException(), isNull);
        await capture(
          tester,
          'cropped-avatar-${light ? 'light' : 'dark'}-fixture',
        );
      }
      await dashboard(
        tester,
        width: 1280,
        height: 900,
        image: MemoryImage(cropped!),
        fixture: true,
        user: testUser(name: 'Profile review fixture'),
      );
      await capture(tester, 'wide-dashboard-fixture');
      expect(tester.takeException(), isNull);
    },
  );
}
