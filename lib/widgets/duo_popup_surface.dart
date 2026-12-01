import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../config/platform_features.dart';
import '../theme/digigym_dashboard_theme.dart';
import 'dashboard_glass_card.dart';
import 'duo_layout.dart';

/// Matches Quick Log's glass on current native popup surfaces. The original
/// child theme is restored so controls and nested cards keep their own styling.
class DuoPopupSurface extends StatelessWidget {
  final DashboardGlassCard surface;
  final ThemeData? referenceTheme;

  const DuoPopupSurface({
    super.key,
    required this.surface,
    this.referenceTheme,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!DigiGymFeatures.androidPresentation(context) &&
        (kIsWeb ||
            theme.platform != TargetPlatform.iOS ||
            DuoLayout.regionsOf(context) == null ||
            DuoLayout.poseOf(context) == null)) {
      return surface;
    }
    final reference = DigiGymDashboardTheme.bmiDialog(
      DigiGymDashboardTheme.content(
        DigiGymDashboardTheme.resolve(referenceTheme ?? theme),
      ),
    ).extension<DigiGymSurfaces>()!;
    final existing = DigiGymSurfaces.of(context);
    final paintTheme = theme.copyWith(
      extensions: [
        ...theme.extensions.values.where((value) => value is! DigiGymSurfaces),
        existing.copyWith(
          glass: reference.glass,
          glassLighting: reference.glassLighting,
          glassEdge: reference.glassEdge,
          glassShadow: reference.glassShadow,
        ),
      ],
    );
    return Theme(
      data: paintTheme,
      child: DashboardGlassCard(
        key: surface.key,
        padding: surface.padding,
        margin: surface.margin,
        cornerRadius: surface.cornerRadius,
        surfaceOpacity: reference.bmiSurfaceOpacity,
        backdropSigma: reference.bmiBackdropSigma,
        lightingOpacity: 1,
        variant: surface.variant,
        child: Theme(data: theme, child: surface.child),
      ),
    );
  }
}
