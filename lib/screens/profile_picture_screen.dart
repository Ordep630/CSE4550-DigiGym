import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;

import '../services/local_profile_personalization.dart';
import '../widgets/dashboard_glass_card.dart';
import '../widgets/digigym_form_components.dart';
import '../widgets/profile_components.dart';
import 'profile_photo_crop_screen.dart';

class ProfilePictureScreen extends StatefulWidget {
  final LocalProfilePersonalization personalization;
  final String name;
  final String? initials;
  final ProfilePhotoPicker? picker;
  final Future<Uint8List?> Function(BuildContext, Uint8List)? cropPhoto;
  const ProfilePictureScreen({
    super.key,
    required this.personalization,
    required this.name,
    this.initials,
    this.picker,
    this.cropPhoto,
  });
  @override
  State<ProfilePictureScreen> createState() => _ProfilePictureScreenState();
}

class _ProfilePictureScreenState extends State<ProfilePictureScreen> {
  Uint8List? _preview;
  bool _picking = true;
  String? _error;
  late final _picker =
      widget.picker ??
      ProfilePhotoPicker(ownerKey: widget.personalization.ownerKey);

  @override
  void initState() {
    super.initState();
    _recover();
  }

  Future<void> _recover() async {
    try {
      final bytes = await _picker.recover();
      if (bytes != null) await _previewPhoto(bytes);
    } catch (_) {
      if (mounted) setState(() => _error = 'Please select your picture again.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _previewPhoto(Uint8List bytes) async {
    await LocalProfilePersonalization.validatePhoto(bytes);
    if (!mounted) return;
    final cropped = await (widget.cropPhoto ?? cropProfilePhoto)(
      context,
      bytes,
    );
    if (cropped == null) return;
    await LocalProfilePersonalization.validatePhoto(cropped);
    if (mounted) {
      setState(() {
        _preview = cropped;
        _error = null;
      });
    }
  }

  Future<void> _choose() async {
    if (_picking || widget.personalization.busy) return;
    setState(() => _picking = true);
    try {
      final bytes = await _picker.choose();
      if (bytes != null) await _previewPhoto(bytes);
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _error = error.code.contains('access_denied')
              ? 'Photos access is unavailable. Allow photo access in '
                    '${Theme.of(context).platform == TargetPlatform.iOS ? 'iOS' : 'Android'} Settings and try again.'
              : 'Could not open Photos. Please try again.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not open that picture. Please choose another photo.',
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save() async {
    final bytes = _preview;
    if (bytes == null || widget.personalization.busy) return;
    if (await widget.personalization.setPhoto(bytes) && mounted) {
      setState(() => _preview = null);
    }
  }

  @override
  Widget build(BuildContext context) => ProfileDestinationScaffold(
    title: 'Profile Picture',
    child: ListenableBuilder(
      listenable: widget.personalization,
      builder: (context, _) {
        final c = widget.personalization;
        final bytes = _preview ?? c.avatarBytes;
        final enabled = c.ready && !c.busy && !_picking;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            DashboardGlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: ProfileAvatar(
                      key: const ValueKey('profile-picture-preview'),
                      size: 160,
                      name: widget.name,
                      initials: widget.initials,
                      image: bytes == null ? null : MemoryImage(bytes),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Your picture stays on this device for this account. '
                    'It is not uploaded. Position and zoom your photo, then review the circular preview before saving.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  OutlinedButton.icon(
                    key: const ValueKey('choose-profile-photo'),
                    onPressed: enabled ? _choose : null,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Choose from Photos'),
                  ),
                  if (_preview != null) ...[
                    const SizedBox(height: 12),
                    DigiGymPrimaryButton(
                      key: const ValueKey('confirm-profile-photo'),
                      label: 'Use Photo',
                      onPressed: enabled ? _save : null,
                      loading: c.busy,
                    ),
                    TextButton(
                      onPressed: enabled
                          ? () => setState(() => _preview = null)
                          : null,
                      child: const Text('Cancel Selection'),
                    ),
                  ] else if (c.avatarBytes != null || c.error != null)
                    TextButton.icon(
                      key: const ValueKey('remove-profile-photo'),
                      onPressed: enabled ? c.removePhoto : null,
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: const Text('Remove Photo'),
                    ),
                  if (!c.ready)
                    TextButton(
                      onPressed: c.retryLoading,
                      child: const Text('Retry Local Settings'),
                    ),
                  if (_error != null || c.error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error ?? c.error!,
                      semanticsLabel: _error ?? c.error!,
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}
