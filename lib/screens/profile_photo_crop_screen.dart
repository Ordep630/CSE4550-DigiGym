import 'dart:typed_data';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/material.dart';

import '../widgets/digigym_form_components.dart';
import '../widgets/profile_components.dart';

/// Normalize gallery formats/orientation before the crop editor decodes them.
/// The saved avatar is untouched until its separate Use Photo confirmation.
Future<Uint8List?> cropProfilePhoto(
  BuildContext context,
  Uint8List bytes,
) async {
  final codec = await ui.instantiateImageCodec(
    bytes,
    targetWidth: 1024,
    allowUpscaling: false,
  );
  late final Uint8List normalized;
  try {
    final frame = await codec.getNextFrame();
    try {
      final png = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) throw const FormatException('Could not read photo');
      normalized = png.buffer.asUint8List();
    } finally {
      frame.image.dispose();
    }
  } finally {
    codec.dispose();
  }
  if (!context.mounted) return null;
  return Navigator.of(context).push<Uint8List>(
    MaterialPageRoute(
      builder: (_) => ProfilePhotoCropScreen(image: normalized),
    ),
  );
}

/// A fixed square crop with pan/pinch zoom; returns actual cropped image bytes.
/// The existing picture screen supplies the circular preview and final save.
class ProfilePhotoCropScreen extends StatefulWidget {
  final Uint8List image;

  const ProfilePhotoCropScreen({super.key, required this.image});

  @override
  State<ProfilePhotoCropScreen> createState() => _ProfilePhotoCropScreenState();
}

class _ProfilePhotoCropScreenState extends State<ProfilePhotoCropScreen> {
  final _controller = CropController();
  final _imageCropper = _SquareCropper(defaultImageCropper);
  bool _ready = false;
  bool _cropping = false;
  String? _error;

  void _cropped(CropResult result) {
    // A late result after Back/Cancel must not pop the picture screen beneath us.
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    switch (result) {
      case CropSuccess(:final croppedImage):
        Navigator.of(context).pop(croppedImage);
      case CropFailure():
        setState(() {
          _cropping = false;
          _error = 'Could not crop this photo. Please try again or cancel.';
        });
    }
  }

  @override
  Widget build(BuildContext context) => ProfileDestinationScaffold(
    title: 'Crop Photo',
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Drag to position. Pinch to zoom in or out. '
            'Your square crop will be previewed as a circular avatar.',
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 1,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AbsorbPointer(
                    absorbing: _cropping,
                    // Crop supplies its own viewport size. Keep unrelated
                    // system text/inset changes from resetting its transform.
                    child: MediaQuery(
                      data: const MediaQueryData(),
                      child: Crop(
                        key: const ValueKey('profile-photo-crop'),
                        image: widget.image,
                        controller: _controller,
                        aspectRatio: 1,
                        initialRectBuilder: InitialRectBuilder.withBuilder(
                          (viewport, _) => Rect.fromCenter(
                            center: viewport.center,
                            width: viewport.width * .85,
                            height: viewport.height * .85,
                          ),
                        ),
                        interactive: true,
                        fixCropRect: true,
                        imageCropper: _imageCropper,
                        baseColor: Theme.of(context).colorScheme.surface,
                        maskColor: Colors.black.withValues(alpha: .6),
                        progressIndicator: const CircularProgressIndicator(),
                        onStatusChanged: (status) {
                          if (mounted &&
                              status == CropStatus.ready &&
                              !_ready) {
                            setState(() => _ready = true);
                          }
                        },
                        onCropped: _cropped,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_error != null) Text(_error!),
          const SizedBox(height: 16),
          DigiGymPrimaryButton(
            key: const ValueKey('preview-profile-crop'),
            label: 'Preview Photo',
            loading: _cropping,
            onPressed: !_ready || _cropping
                ? null
                : () {
                    setState(() {
                      _cropping = true;
                      _error = null;
                    });
                    _controller.crop();
                  },
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    ),
  );
}

/// Fractional source coordinates can otherwise truncate width/height one pixel
/// differently. Keep the stored result exactly square without stretching it.
class _SquareCropper<T> extends ImageCropper<T> {
  final ImageCropper<T> delegate;
  const _SquareCropper(this.delegate);

  @override
  RectValidator<T> get rectValidator => delegate.rectValidator;
  @override
  CircleCropper<T> get circleCropper => delegate.circleCropper;
  @override
  RectCropper<T> get rectCropper =>
      (original, {required topLeft, required size, required outputFormat}) =>
          delegate.rectCropper(
            original,
            topLeft: topLeft,
            size: Size.square(
              math.min(size.width, size.height).floorToDouble(),
            ),
            outputFormat: outputFormat,
          );
}
