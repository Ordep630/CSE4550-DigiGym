import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crop_your_image/crop_your_image.dart';
import 'package:digigym/screens/profile_photo_crop_screen.dart';
import 'package:digigym/widgets/digigym_form_components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Uint8List source;
  setUpAll(() async {
    // A non-square image with distinguishable regions, not a uniform fixture.
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 200, 200),
      Paint()..color = Colors.red,
    );
    canvas.drawRect(
      const Rect.fromLTWH(200, 0, 200, 200),
      Paint()..color = Colors.blue,
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(400, 200);
    source = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
        .asUint8List();
    image.dispose();
    picture.dispose();
  });

  Future<void> waitFor(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await tester.pump(const Duration(milliseconds: 16));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }
    expect(done(), isTrue);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'square crop uses actual pan and pinch zoom; cancel returns nothing',
    (tester) async {
      tester.view.physicalSize = const Size(430, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final results = <Uint8List?>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.android),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async =>
                    results.add(await cropProfilePhoto(context, source)),
                child: const Text('Choose'),
              ),
            ),
          ),
        ),
      );

      final preview = find.byKey(const ValueKey('preview-profile-crop'));
      Future<void> open() async {
        await tester.tap(find.text('Choose'));
        await waitFor(
          tester,
          () =>
              preview.evaluate().isNotEmpty &&
              tester.widget<DigiGymPrimaryButton>(preview).onPressed != null,
        );
        final crop = tester.widget<Crop>(find.byType(Crop));
        expect(crop.aspectRatio, 1);
        expect(crop.interactive, isTrue);
        expect(crop.fixCropRect, isTrue);
      }

      Future<ui.Image> crop() async {
        final count = results.length;
        await tester.tap(preview);
        await waitFor(tester, () => results.length > count);
        final bytes = results.last!;
        expect(bytes, isNot(source));
        final codec = await tester.runAsync(
          () => ui.instantiateImageCodec(bytes),
        );
        final frame = await tester.runAsync(codec!.getNextFrame);
        codec.dispose();
        expect(frame!.image.width, frame.image.height);
        return frame.image;
      }

      await open();
      // Android system UI/insets can change while the editor is open. They
      // must not reset the selected image transform or shift the saved region.
      tester.platformDispatcher.textScaleFactorTestValue = 1.1;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.viewInsets = const FakeViewPadding(bottom: 100);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      final initial = await crop();
      final initialSize = initial.width;
      final initialPixels = await tester.runAsync(initial.toByteData);
      final leftPixel = (initial.width * (initial.height ~/ 2) + 2) * 4;
      final rightPixel =
          (initial.width * (initial.height ~/ 2) + initial.width - 3) * 4;
      expect(
        initialPixels!.getUint8(leftPixel),
        greaterThan(initialPixels.getUint8(leftPixel + 2)),
      );
      expect(
        initialPixels.getUint8(rightPixel + 2),
        greaterThan(initialPixels.getUint8(rightPixel)),
      );
      initial.dispose();

      await open();
      final editor = find.byType(Crop);
      final center = tester.getCenter(editor);
      // Two real pointers exercise the library's image-scale gesture handling.
      final left = await tester.startGesture(
        center - const Offset(35, 0),
        pointer: 1,
      );
      final right = await tester.startGesture(
        center + const Offset(35, 0),
        pointer: 2,
      );
      await tester.pump();
      for (var d = 45.0; d <= 70; d += 5) {
        await left.moveTo(center - Offset(d, 0));
        await right.moveTo(center + Offset(d, 0));
        await tester.pump();
      }
      await left.up();
      await right.up();
      await tester.drag(editor, const Offset(-100, 0));
      await tester.pumpAndSettle();
      final adjusted = await crop();
      expect(
        adjusted.width,
        lessThan(initialSize),
      ); // Zoom reduces source region.
      final pixels = await tester.runAsync(adjusted.toByteData);
      expect(
        pixels!.buffer.asUint8List(),
        isNot(initialPixels.buffer.asUint8List()),
      );
      // Panning left selects the blue region on the source's right.
      final middle =
          (adjusted.width * (adjusted.height ~/ 2) + adjusted.width ~/ 2) * 4;
      expect(pixels.getUint8(middle + 2), greaterThan(pixels.getUint8(middle)));
      adjusted.dispose();

      await open();
      final lateResult = tester.widget<Crop>(find.byType(Crop)).onCropped;
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      lateResult(CropSuccess(source));
      await waitFor(tester, () => results.length == 3);
      expect(find.text('Choose'), findsOneWidget);
      expect(results.last, isNull);
      expect(tester.takeException(), isNull);
    },
  );
}
