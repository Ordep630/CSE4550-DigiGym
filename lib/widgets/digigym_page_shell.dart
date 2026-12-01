import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/digigym_screen_theme.dart';
import 'digigym_atmospheric_background.dart';

/// Scoped page styling; applying it never changes sibling routes or main tabs.
class DigiGymPageShell extends StatelessWidget {
  final Widget child;
  final bool bottomSafeArea;
  final bool paintBackground;

  const DigiGymPageShell({
    super.key,
    required this.child,
    this.bottomSafeArea = true,
    this.paintBackground = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = DigiGymScreenTheme.route(context);
    final scaffold = Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(bottom: bottomSafeArea, child: child),
    );
    return Theme(
      data: theme,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: theme.brightness == Brightness.light
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light,
        child: paintBackground
            ? DigiGymAtmosphericBackground(child: scaffold)
            : scaffold,
      ),
    );
  }
}
