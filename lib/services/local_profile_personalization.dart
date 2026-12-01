import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show FlutterSecureKeyValueStorage, KeyValueStorage;
import 'package:uuid/uuid.dart';

/// Device-local Profile settings. Identity comes from the auth UUID, never email.
class LocalProfilePersonalization extends ChangeNotifier {
  static const maxImageBytes = 8 * 1024 * 1024;
  final String accountId;
  final KeyValueStorage _storage;
  final Future<Directory> Function() _directory;
  final Future<void> Function(Uint8List) _validate;
  late final String ownerKey = const Uuid().v5(
    Namespace.url.value,
    'digigym.profile.account:$accountId',
  );
  String get storageKey => 'digigym.profile.local.v1.$ownerKey';
  Future<void>? _initialization;
  Future<void> _writes = Future.value();
  bool _closed = false;
  bool ready = false;
  bool busy = false;
  bool showEmail = true;
  Uint8List? avatarBytes;
  String? error;
  String? _filename;

  LocalProfilePersonalization({
    required this.accountId,
    KeyValueStorage? storage,
    Future<Directory> Function()? directory,
    Future<void> Function(Uint8List)? validate,
  }) : assert(accountId.trim().isNotEmpty),
       _storage = storage ?? FlutterSecureKeyValueStorage(null),
       _directory = directory ?? getApplicationSupportDirectory,
       _validate = validate ?? validatePhoto;

  static Future<void> validatePhoto(Uint8List bytes) async {
    if (bytes.isEmpty || bytes.length > maxImageBytes) {
      throw const FormatException('Unsupported picture size');
    }
    final codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: 512,
      allowUpscaling: false,
    );
    try {
      final frame = await codec.getNextFrame();
      frame.image.dispose();
    } finally {
      codec.dispose();
    }
  }

  void _changed() {
    if (!_closed) notifyListeners();
  }

  Future<Directory> _folder() async =>
      Directory('${(await _directory()).path}/profile_pictures/$ownerKey');

  Future<void> initialize() => _initialization ??= _load();

  Future<void> _load() async {
    try {
      final raw = await _storage.get(storageKey);
      if (_closed) return;
      final data = raw == null
          ? <String, dynamic>{}
          : jsonDecode(raw) as Map<String, dynamic>;
      final name = data['avatar'] as String?;
      if (name != null && !RegExp(r'^[a-f0-9-]{36}\.img$').hasMatch(name)) {
        throw const FormatException('Invalid local photo reference');
      }
      Uint8List? bytes;
      String? imageError;
      if (name != null) {
        try {
          final file = File('${(await _folder()).path}/$name');
          if (await file.length() > maxImageBytes) {
            throw const FormatException('Picture too large');
          }
          bytes = await file.readAsBytes();
          await _validate(bytes);
        } catch (_) {
          bytes = null;
          imageError = 'Saved picture is unavailable. Choose another photo.';
        }
      }
      if (_closed) return;
      _filename = name;
      avatarBytes = bytes;
      showEmail = data['showEmail'] as bool? ?? true;
      ready = true;
      error = imageError;
    } catch (_) {
      if (_closed) return;
      ready = false;
      showEmail = false;
      avatarBytes = null;
      error = 'Could not read local Profile settings. Please retry.';
    }
    _changed();
  }

  Future<void> retryLoading() {
    _initialization = null;
    return initialize();
  }

  Future<void> _metadata(String? name, bool email) => _storage.set(
    storageKey,
    jsonEncode({'version': 1, 'avatar': name, 'showEmail': email}),
  );

  Future<void> _delete(String? name) async {
    if (name == null) return;
    try {
      await File('${(await _folder()).path}/$name').delete();
    } catch (_) {
      // An orphaned private file must not invalidate a committed preference.
    }
  }

  Future<bool> _edit(Future<void> Function() action) {
    final result = _writes.then((_) async {
      await initialize();
      if (_closed || !ready) return false;
      busy = true;
      _changed();
      try {
        await action();
        error = null;
        return !_closed;
      } catch (_) {
        error = 'Could not save on this device. Your previous settings remain.';
        return false;
      } finally {
        busy = false;
        _changed();
      }
    });
    _writes = result.then((_) {});
    return result;
  }

  Future<bool> setPhoto(Uint8List value) {
    final bytes = Uint8List.fromList(value);
    return _edit(() async {
      await _validate(bytes);
      final folder = await _folder();
      await folder.create(recursive: true);
      final name = '${const Uuid().v4()}.img';
      final file = File('${folder.path}/$name');
      try {
        await file.writeAsBytes(bytes, flush: true);
        if (_closed) {
          await _delete(name);
          return;
        }
        await _metadata(name, showEmail);
      } catch (_) {
        await _delete(name);
        rethrow;
      }
      final previous = _filename;
      _filename = name;
      avatarBytes = bytes;
      await _delete(previous);
    });
  }

  Future<bool> removePhoto() => _edit(() async {
    await _metadata(null, showEmail);
    final previous = _filename;
    _filename = null;
    avatarBytes = null;
    await _delete(previous);
  });

  Future<bool> setShowEmail(bool value) => _edit(() async {
    await _metadata(_filename, value);
    showEmail = value;
  });

  @override
  void dispose() {
    _closed = true;
    avatarBytes = null;
    super.dispose();
  }
}

/// Lost Android picker results are previewed only for their initiating account.
class ProfilePhotoPicker {
  static const pendingOwnerKey = 'digigym.profile.photoPicker.owner.v1';
  final String ownerKey;
  final KeyValueStorage _storage;
  final Future<XFile?> Function() _pick;
  final Future<LostDataResponse> Function() _recover;

  ProfilePhotoPicker({
    required this.ownerKey,
    KeyValueStorage? storage,
    Future<XFile?> Function()? pick,
    Future<LostDataResponse> Function()? recover,
  }) : _storage = storage ?? FlutterSecureKeyValueStorage(null),
       _pick =
           pick ??
           (() => ImagePicker().pickImage(
             source: ImageSource.gallery,
             maxWidth: 1024,
             maxHeight: 1024,
             imageQuality: 90,
             requestFullMetadata: false,
           )),
       _recover =
           recover ??
           (() async {
             // Only Android can lose a picker result when its activity is killed.
             if (defaultTargetPlatform != TargetPlatform.android) {
               return LostDataResponse.empty();
             }
             return ImagePicker().retrieveLostData();
           });

  Future<Uint8List?> choose() async {
    await _storage.set(pendingOwnerKey, ownerKey);
    try {
      final file = await _pick();
      return file == null ? null : await file.readAsBytes();
    } finally {
      if (await _storage.get(pendingOwnerKey) == ownerKey) {
        await _storage.set(pendingOwnerKey, null);
      }
    }
  }

  Future<Uint8List?> recover() async {
    final owner = await _storage.get(pendingOwnerKey);
    if (owner == null) return null;
    final result = await _recover();
    await _storage.set(pendingOwnerKey, null);
    if (owner != ownerKey || result.files?.isNotEmpty != true) return null;
    return result.files!.first.readAsBytes();
  }
}
