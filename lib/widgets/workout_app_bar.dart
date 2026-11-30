import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/digigym_dashboard_theme.dart';
import 'duo_layout.dart';

/// Let enlarged titles wrap instead of clipping inside a fixed toolbar height.
AppBar workoutAppBar(
  BuildContext context, {
  required String title,
  bool showBack = false,
  bool large = false,
  bool? centerTitle,
  bool lowerOnExpandedDuo = false,
  ThemeData? theme,
  Color? backColor,
  List<Widget> actions = const [],
}) {
  final style = (theme ?? Theme.of(context)).textTheme.titleLarge?.copyWith(
    fontSize: large ? 30 : 20,
    fontWeight: large ? FontWeight.w700 : FontWeight.w600,
    height: 1.2,
  );
  final painter =
      TextPainter(
        text: TextSpan(text: title, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(
        maxWidth: math.max(
          1,
          MediaQuery.sizeOf(context).width -
              (showBack ? 96 : 40) -
              actions.length * kMinInteractiveDimension,
        ),
      );
  // Centering the padded title shifts its text down 10 points. Keep the
  // existing toolbar height wherever the title and inset fit.
  // iPhone Duo alignment is applied once by the shared page/route inset.
  // Preserve the existing toolbar treatment for other expanded clients.
  final inset =
      lowerOnExpandedDuo &&
          DuoLayout.hasExpandedLandscape(context) &&
          Theme.of(context).platform != TargetPlatform.iOS
      ? 20.0
      : 0.0;
  final height = math.max(kToolbarHeight, painter.height + math.max(16, inset));
  painter.dispose();
  final heading = Text(title);
  return AppBar(
    centerTitle: centerTitle,
    automaticallyImplyLeading: showBack,
    leading: showBack
        ? BackButton(
            color:
                backColor ??
                DigiGymActionColors.forTheme(theme ?? Theme.of(context)),
          )
        : null,
    titleSpacing: 20,
    toolbarHeight: height,
    titleTextStyle: style,
    title: inset == 0
        ? heading
        : Padding(
            padding: EdgeInsets.only(top: inset),
            child: heading,
          ),
    actions: actions,
  );
}
