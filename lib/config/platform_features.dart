import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../widgets/duo_layout.dart';

/// Shared native workflows and compact presentation; Duo geometry stays separate.
class DigiGymFeatures {
  static bool currentWorkflows(
    BuildContext context, {
    DeviceLayoutProfile? deviceProfile,
  }) =>
      !kIsWeb &&
      (Theme.of(context).platform == TargetPlatform.android ||
          (Theme.of(context).platform == TargetPlatform.iOS &&
              (deviceProfile == DeviceLayoutProfile.iPhoneDuo ||
                  DuoLayout.regionsOf(context) != null)));

  static bool androidPresentation(BuildContext context) =>
      !kIsWeb && Theme.of(context).platform == TargetPlatform.android;

  /// Android reuses the approved portrait widgets without adopting Duo geometry.
  static bool compactPresentation(BuildContext context) =>
      (androidPresentation(context) &&
          MediaQuery.orientationOf(context) == Orientation.portrait) ||
      compactDuo(context);

  /// Reuse compact routes on the inner portrait display without changing width.
  static bool compactDuo(BuildContext context) =>
      !kIsWeb &&
      Theme.of(context).platform == TargetPlatform.iOS &&
      DuoLayout.regionsOf(context) != null &&
      DuoLayout.usesCompactTitles(context);
}
