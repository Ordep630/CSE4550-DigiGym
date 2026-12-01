import 'dart:io';
import 'dart:ui' as ui;

import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/getting_started_screen.dart';
import 'package:digigym/screens/profile_picture_screen.dart';
import 'package:digigym/screens/profile_screen.dart';
import 'package:digigym/screens/workout_preferences_screen.dart';
import 'package:digigym/services/local_profile_personalization.dart';
import 'package:digigym/services/workout_start_preference.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/profile_components.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show KeyValueStorage;

import 'support/fake_digigym_api.dart';

const ownerA = '11111111-1111-4111-8111-111111111111';
const ownerB = '22222222-2222-4222-8222-222222222222';

class Store implements KeyValueStorage {
  final values = <String, String>{};
  bool failRead = false;
  bool failWrite = false;
  @override
  Future<String?> get(String key) async {
    if (failRead) throw StateError('read failed');
    return values[key];
  }

  @override
  Future<void> set(String key, String? value) async {
    if (failWrite) throw StateError('write failed');
    value == null ? values.remove(key) : values[key] = value;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory folder;
  late Store storage;
  late Uint8List photo;
  late Uint8List replacement;
  LocalProfilePersonalization local([String owner = ownerA]) =>
      LocalProfilePersonalization(
        accountId: owner,
        storage: storage,
        directory: () async => folder,
      );
  setUpAll(() async {
    Future<Uint8List> picture(ui.Color color) async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawColor(color, ui.BlendMode.src);
      final drawing = recorder.endRecording();
      final image = await drawing.toImage(2, 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      drawing.dispose();
      return bytes!.buffer.asUint8List();
    }

    photo = await picture(const ui.Color(0xFF467A91));
    replacement = await picture(const ui.Color(0xFFAA6C30));
    await (FontLoader(
      DigiGymDashboardTheme.textFont,
    )..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'))).load();
  });
  setUp(() async {
    folder = await Directory.systemTemp.createTemp('digigym-profile-test-');
    storage = Store();
  });
  tearDown(() async => folder.delete(recursive: true));

  test('photos and privacy survive restart, replacement, and removal', () async {
    final a = local();
    await a.initialize();
    expect(await a.setPhoto(photo), isTrue);
    expect(await a.setShowEmail(false), isTrue);
    a.dispose(); // The same account signs out without deleting its local data.
    final restored = local();
    await restored.initialize();
    expect(restored.avatarBytes, photo);
    expect(restored.showEmail, isFalse);
    expect(await restored.setPhoto(replacement), isTrue);
    expect(restored.avatarBytes, replacement);
    final files = await folder
        .list(recursive: true)
        .where((f) => f is File)
        .toList();
    expect(files.length, 1);
    expect(await restored.removePhoto(), isTrue);
    restored.dispose();
    final empty = local();
    await empty.initialize();
    expect(empty.avatarBytes, isNull);
    expect(empty.showEmail, isFalse);
    empty.dispose();
  });

  test('different auth UUIDs never share photos or privacy settings', () async {
    final a = local();
    final b = local(ownerB);
    await a.setPhoto(photo);
    await a.setShowEmail(false);
    await b.initialize();
    expect(b.avatarBytes, isNull);
    expect(b.showEmail, isTrue);
    await b.setPhoto(replacement);
    expect(a.avatarBytes, photo);
    a.dispose();
    b.dispose();
    final again = local();
    await again.initialize();
    expect(again.avatarBytes, photo);
    again.dispose();
  });

  test(
    'failed write retains the last photo and removes uncommitted files',
    () async {
      final a = local();
      await a.setPhoto(photo);
      final before = Map.of(storage.values);
      storage.failWrite = true;
      expect(await a.setPhoto(replacement), isFalse);
      expect(await a.removePhoto(), isFalse);
      expect(a.avatarBytes, photo);
      expect(storage.values, before);
      expect(
        await folder.list(recursive: true).where((f) => f is File).length,
        1,
      );
      a.dispose();
    },
  );

  test('missing pictures and failed reads fall back without losing stored settings', () async {
    final a = local();
    await a.setPhoto(photo);
    a.dispose();
    for (final f
        in await folder
            .list(recursive: true)
            .where((f) => f is File)
            .toList()) {
      await f.delete();
    }
    final missing = local();
    await missing.initialize();
    expect(missing.ready, isTrue);
    expect(missing.avatarBytes, isNull);
    expect(missing.error, contains('unavailable'));
    missing.dispose();
    storage.failRead = true;
    final failed = local();
    await failed.initialize();
    expect(failed.ready, isFalse);
    expect(failed.avatarBytes, isNull);
    expect(await failed.setPhoto(replacement), isFalse);
    storage.failRead = false;
    await failed.retryLoading();
    expect(failed.ready, isTrue);
    failed.dispose();
  });

  test(
    'invalid photos are rejected and rapid writes keep the latest selection',
    () async {
      final a = local();
      expect(await a.setPhoto(Uint8List.fromList([1, 2, 3])), isFalse);
      expect(a.avatarBytes, isNull);
      expect(await Future.wait([a.setPhoto(photo), a.setPhoto(replacement)]), [
        true,
        true,
      ]);
      a.dispose();
      final restored = local();
      await restored.initialize();
      expect(restored.avatarBytes, replacement);
      restored.dispose();
    },
  );

  test(
    'picker cancellation and lost results respect the initiating account',
    () async {
      final picker = ProfilePhotoPicker(
        ownerKey: 'account-a',
        storage: storage,
        pick: () async => null,
        recover: () async => LostDataResponse(files: [XFile.fromData(photo)]),
      );
      expect(await picker.choose(), isNull);
      expect(storage.values[ProfilePhotoPicker.pendingOwnerKey], isNull);
      storage.values[ProfilePhotoPicker.pendingOwnerKey] = 'account-b';
      expect(await picker.recover(), isNull);
      storage.values[ProfilePhotoPicker.pendingOwnerKey] = 'account-a';
      expect(await picker.recover(), photo);
      expect(storage.values[ProfilePhotoPicker.pendingOwnerKey], isNull);
    },
  );

  Future<void> screen(
    WidgetTester tester,
    Widget child, {
    bool light = false,
  }) async {
    tester.view.physicalSize = const Size(430, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final base = ThemeData(platform: TargetPlatform.android);
    await tester.pumpWidget(
      MaterialApp(
        theme: DigiGymDashboardTheme.content(
          light
              ? DigiGymDashboardTheme.light(base)
              : DigiGymDashboardTheme.dark(base),
        ),
        home: child,
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder key(String value) => find.byKey(ValueKey(value));

  Future<void> settleLocal(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 100 && !done(); i++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }
    await tester.pumpAndSettle();
  }

  for (final light in [false, true]) {
    testWidgets('Profile keeps compact identity and scoped privacy: $light', (
      tester,
    ) async {
      final a = local();
      await tester.runAsync(a.initialize);
      addTearDown(a.dispose);
      final user = UserProfile(
        accountId: ownerA,
        name: 'Pat',
        email: 'pat@example.test',
        fitnessGoal: 'Build Muscle',
        fitnessLevel: 'Intermediate',
      );
      await screen(
        tester,
        ProfilePage(
          api: FakeDigiGymApi(),
          user: user,
          personalization: a,
          onLogout: () async {},
          onUpdateProfile: (_) {},
        ),
        light: light,
      );
      expect(find.text('Fitness Goal: Build Muscle'), findsNothing);
      expect(find.text('Experience: Intermediate'), findsNothing);
      expect(key('profile-settings-heading'), findsOneWidget);
      expect(find.text(user.email), findsOneWidget);
      expect(key('edit-profile-picture'), findsNothing);
      await tester.runAsync(() => a.setShowEmail(false));
      await tester.pumpAndSettle();
      expect(find.text(user.email), findsNothing);
      user.fitnessGoal = '';
      user.fitnessLevel = '';
      await screen(
        tester,
        ProfilePage(
          api: FakeDigiGymApi(),
          user: user,
          personalization: a,
          onLogout: () async {},
          onUpdateProfile: (_) {},
        ),
        light: light,
      );
      expect(find.textContaining('Fitness Goal:'), findsNothing);
      // The avatar is part of the existing details-card interaction.
      await tester.tap(find.byType(ProfileAvatar));
      await tester.pumpAndSettle();
      expect(find.text('Profile Details'), findsOneWidget);
      expect(find.text(user.email), findsNothing);
      expect(find.text('Hidden in Preferences'), findsOneWidget);
      expect(key('edit-profile-picture'), findsNothing);
      expect(find.byTooltip('Edit Photo'), findsNothing);
      expect(key('profile-photo-camera'), findsNothing);
      expect(key('profile-details-avatar'), findsNothing);
      expect(find.text(user.email), findsNothing);
      final scroll = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      scroll.position.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(key('profile-stat-diet')).bottom,
        lessThanOrEqualTo(1100 - 32),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'account changes immediately replace the visible avatar; missing IDs stay initial-only',
    (tester) async {
      final a = local();
      final b = local(ownerB);
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      await tester.runAsync(() => a.setPhoto(photo));
      UserProfile user(String? id) => UserProfile(
        accountId: id,
        name: 'Test User',
        email: 'test@example.test',
      );
      Widget page(UserProfile user, LocalProfilePersonalization? settings) =>
          ProfilePage(
            user: user,
            personalization: settings,
            api: FakeDigiGymApi(),
            onLogout: () async {},
            onUpdateProfile: (_) {},
          );
      await screen(tester, page(user(ownerA), a));
      expect(
        tester.widget<ProfileAvatar>(find.byType(ProfileAvatar).first).image,
        isNotNull,
      );
      await screen(tester, page(user(ownerB), b));
      expect(
        tester.widget<ProfileAvatar>(find.byType(ProfileAvatar).first).image,
        isNull,
      );
      await screen(tester, page(user(null), null));
      expect(key('edit-profile-picture'), findsNothing);
      expect(
        tester.widget<ProfileAvatar>(find.byType(ProfileAvatar).first).image,
        isNull,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Preferences persists privacy and preserves workout confirmation',
    (tester) async {
      final a = local();
      await tester.runAsync(a.initialize);
      addTearDown(a.dispose);
      final pref = WorkoutStartPreference(accountId: ownerA, storage: storage);
      await screen(
        tester,
        WorkoutPreferencesScreen(preference: pref, personalization: a),
      );
      await tester.tap(key('show-email-on-profile'));
      await settleLocal(tester, () => !a.showEmail);
      expect(a.showEmail, isFalse);
      await tester.tap(key('confirm-before-starting-workouts'));
      await tester.pumpAndSettle();
      expect(await pref.confirmationEnabled(), isFalse);
      final b = local();
      await tester.runAsync(b.initialize);
      expect(b.showEmail, isFalse);
      b.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'photo preview is not saved until confirmation and removal restores initials',
    (tester) async {
      final a = local();
      await tester.runAsync(a.initialize);
      addTearDown(a.dispose);
      final picker = ProfilePhotoPicker(
        ownerKey: a.ownerKey,
        storage: storage,
        pick: () async => XFile.fromData(photo),
        recover: () async => LostDataResponse.empty(),
      );
      await screen(
        tester,
        ProfilePictureScreen(
          personalization: a,
          name: 'Pat',
          picker: picker,
          cropPhoto: (_, _) async => replacement,
        ),
      );
      await tester.runAsync(() async {
        await tester.tap(key('choose-profile-photo'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(a.avatarBytes, isNull);
      expect(
        tester.widget<ProfileAvatar>(key('profile-picture-preview')).image,
        isNotNull,
      );
      await tester.tap(key('confirm-profile-photo'));
      await settleLocal(tester, () => a.avatarBytes != null && !a.busy);
      expect(a.error, isNull);
      expect(a.avatarBytes, replacement);
      await tester.tap(key('remove-profile-photo'));
      await settleLocal(tester, () => a.avatarBytes == null && !a.busy);
      expect(a.avatarBytes, isNull);
      expect(
        tester.widget<ProfileAvatar>(key('profile-picture-preview')).image,
        isNull,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final fail in [false, true]) {
    testWidgets('cancelled or failed crop keeps saved picture: $fail', (
      tester,
    ) async {
      final a = local();
      await tester.runAsync(() => a.setPhoto(photo));
      addTearDown(a.dispose);
      final before = Map.of(storage.values);
      final picker = ProfilePhotoPicker(
        ownerKey: a.ownerKey,
        storage: storage,
        pick: () async => XFile.fromData(replacement),
        recover: () async => LostDataResponse.empty(),
      );
      await screen(
        tester,
        ProfilePictureScreen(
          personalization: a,
          name: 'Pat',
          picker: picker,
          cropPhoto: (_, _) async {
            if (fail) throw const FormatException('crop failed');
            return null;
          },
        ),
      );
      await tester.tap(key('choose-profile-photo'));
      await tester.pump();
      await settleLocal(
        tester,
        () =>
            tester
                .widget<OutlinedButton>(key('choose-profile-photo'))
                .onPressed !=
            null,
      );
      expect(a.avatarBytes, photo);
      expect(storage.values, before);
      expect(key('confirm-profile-photo'), findsNothing);
      if (fail) expect(find.textContaining('Could not open'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('Help opens all eight current, revisitable sections', (
    tester,
  ) async {
    await screen(tester, const GettingStartedScreen());
    expect(find.text('Recommend. Log. Visualize.'), findsNothing);
    expect(key('help-digigym-wordmark'), findsOneWidget);
    final topics = [
      ...GettingStartedScreen.duoGettingStartedTopics,
      ...GettingStartedScreen.duoBasicsTopics,
    ];
    expect(topics, hasLength(8));
    for (final (title, _, items) in topics) {
      final tile = find.byKey(PageStorageKey('getting-started-$title'));
      await tester.scrollUntilVisible(
        tile,
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.descendant(of: tile, matching: find.text(title)));
      await tester.pumpAndSettle();
      for (final (label, text) in items) {
        expect(find.text(label), findsOneWidget);
        expect(find.text(text), findsOneWidget);
      }
      await tester.ensureVisible(
        find.descendant(of: tile, matching: find.text(title)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: tile, matching: find.text(title)));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });
}
