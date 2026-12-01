import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../widgets/duo_layout.dart';

/// Functional capabilities are shared; layout and theme remain device-specific.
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

  /// Reuse compact routes on the inner portrait display without changing width.
  static bool compactDuo(BuildContext context) =>
      !kIsWeb &&
      Theme.of(context).platform == TargetPlatform.iOS &&
      DuoLayout.regionsOf(context) != null &&
      DuoLayout.usesCompactTitles(context);
}
