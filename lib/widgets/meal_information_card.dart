import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../config/platform_features.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../theme/home_activity_colors.dart';
import '../theme/meals_theme.dart';
import 'duo_layout.dart';
import 'meal_nutrition_summary.dart';
import 'workout_glass_card.dart';

/// The same meal hierarchy for scheduled meals and confirmed food entries.
/// Callers retain all logging, scheduling and expansion behavior.
class MealInformationCard extends StatelessWidget {
  static const _compactPadding = EdgeInsets.fromLTRB(16, 8, 16, 12);

  const MealInformationCard({
    super.key,
    required this.name,
    required this.serving,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.trailing,
    this.footer,
    this.details,
    this.onTap,
    this.onTitleTap,
    this.servingKey,
    this.macrosKey,
    this.compactSpacing = false,
    this.contentOnly,
    this.loggedStatus,
    this.centerTrailing = false,
    this.titleColor,
  });

  final String name, serving, calories, protein, carbs, fat;
  final Widget? trailing, footer, details;
  final VoidCallback? onTap, onTitleTap;
  final Key? servingKey, macrosKey;
  final bool compactSpacing;

  /// Duo category containers opt in; omitted keeps the individual glass card.
  final bool? contentOnly;

  /// Duo diary items reserve the same action space before and after logging.
  final bool? loggedStatus;
  final bool centerTrailing;
  final Color? titleColor;

  static TextStyle? _loggedStyle(BuildContext context) =>
      Theme.of(context).textTheme.bodySmall?.copyWith(
        color: DigiGymActionColors.of(context),
        fontWeight: MediaQuery.boldTextOf(context)
            ? FontWeight.bold
            : FontWeight.w500,
      );

  static bool _foldedDiary(BuildContext context) =>
      !kIsWeb &&
      MealsTheme.usesWorkoutCardTypography(context) &&
      DigiGymFeatures.compactPresentation(context);

  /// Shared with the diary header's existing title/divider measurement.
  static double diaryActionWidth(BuildContext context) {
    if (_foldedDiary(context)) return kMinInteractiveDimension;
    final label = TextPainter(
      text: TextSpan(text: 'Logged', style: _loggedStyle(context)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = math.max(kMinInteractiveDimension, 16 + 4 + label.width);
    label.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final workoutTypography = MealsTheme.usesWorkoutCardTypography(context);
    final compact = compactSpacing && workoutTypography;
    final foldedDiary = loggedStatus != null && _foldedDiary(context);
    final statusWidth = workoutTypography && loggedStatus != null
        ? diaryActionWidth(context)
        : 0.0;
    final status = workoutTypography && loggedStatus == true
        ? Row(
            key: const ValueKey('meal-logged-status'),
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.check_circle_outline,
                color: DigiGymActionColors.of(context),
                size: 16,
              ),
              const SizedBox(width: 4),
              Text('Logged', style: _loggedStyle(context)),
            ],
          )
        : const SizedBox.shrink();
    final split = serving.indexOf(' ');
    final title = Text(
      name,
      style: theme.textTheme.titleMedium?.copyWith(
        fontFamily: workoutTypography ? DigiGymDashboardTheme.textFont : null,
        fontWeight: workoutTypography ? FontWeight.w600 : FontWeight.w800,
        height: 1.2,
        color: titleColor,
      ),
    );
    final heading = Row(
      children: [
        Expanded(child: title),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
    final caloriesText = Text(
      calories,
      style: theme.textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w600,
        color: HomeActivityColors.calories(theme.brightness),
      ),
    );
    final servingRow = Wrap(
      spacing: 5,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: split < 0 ? serving : serving.substring(0, split),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (split >= 0) TextSpan(text: serving.substring(split)),
            ],
          ),
          key: servingKey,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (foldedDiary && loggedStatus == true)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('·', style: theme.textTheme.bodySmall),
              const SizedBox(width: 5),
              caloriesText,
              const SizedBox(width: 8),
              status,
            ],
          )
        else ...[
          Text('·', style: theme.textTheme.bodySmall),
          caloriesText,
        ],
      ],
    );
    final macroBadges = MealMacroPills(
      key: macrosKey,
      protein: protein,
      carbs: carbs,
      fat: fat,
      workoutTypography: workoutTypography,
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (workoutTypography &&
            (compact || contentOnly == true || centerTrailing) &&
            (onTitleTap == null || contentOnly == true))
          _BalancedMealCardRows(
            compact: compact,
            direction: Directionality.of(context),
            centerAction:
                !foldedDiary &&
                (centerTrailing ||
                    DuoLayout.poseOf(context) == DuoPose.expandedLandscape),
            statusGutter: statusWidth,
            children: [
              onTitleTap == null
                  ? title
                  : InkWell(onTap: onTitleTap, child: title),
              servingRow,
              macroBadges,
              trailing ?? const SizedBox.shrink(),
              foldedDiary ? const SizedBox.shrink() : status,
            ],
          )
        else ...[
          if (onTitleTap == null)
            heading
          else
            InkWell(onTap: onTitleTap, child: heading),
          SizedBox(height: compact ? 4 : 8),
          servingRow,
          SizedBox(height: compact ? 8 : 12),
          macroBadges,
        ],
        if (footer != null) ...[const SizedBox(height: 8), footer!],
        if (details != null) ...[const SizedBox(height: 12), details!],
      ],
    );
    // Keep the meal body's exact padding and interactions when its category
    // supplies the single outer glass surface. Other callers keep their card.
    final padding = compact ? _compactPadding : const EdgeInsets.all(16);
    final body = onTap == null
        ? content
        : InkWell(onTap: onTap, child: content);
    if (contentOnly == true && workoutTypography) {
      return Padding(padding: padding, child: body);
    }
    return WorkoutGlassCard(padding: padding, child: body);
  }
}

/// Balance the middle row against the title's actual bounds, rather than the
/// taller invisible logging target. Meal text and card extents stay fixed.
class _BalancedMealCardRows extends MultiChildRenderObjectWidget {
  const _BalancedMealCardRows({
    required this.compact,
    required this.direction,
    required this.centerAction,
    required this.statusGutter,
    required super.children,
  });

  final bool compact;
  final TextDirection direction;
  final bool centerAction;
  final double statusGutter;

  @override
  _RenderBalancedMealCardRows createRenderObject(BuildContext context) =>
      _RenderBalancedMealCardRows(
        direction,
        centerAction,
        compact,
        statusGutter,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderBalancedMealCardRows renderObject,
  ) {
    renderObject
      ..compact = compact
      ..direction = direction
      ..centerAction = centerAction
      ..statusGutter = statusGutter;
  }
}

class _MealCardRowData extends ContainerBoxParentData<RenderBox> {}

class _RenderBalancedMealCardRows extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _MealCardRowData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _MealCardRowData> {
  _RenderBalancedMealCardRows(
    this._direction,
    this._centerAction,
    this._compact,
    this._statusGutter,
  );

  // A retained render object starts with the original compact spacing.
  bool? _compact;
  set compact(bool value) {
    if (_compact == value) return;
    _compact = value;
    markNeedsLayout();
  }

  // Existing render objects can predate this flag during a hot reload.
  bool? _centerAction;
  set centerAction(bool value) {
    if (_centerAction == value) return;
    _centerAction = value;
    markNeedsLayout();
  }

  double? _statusGutter;
  set statusGutter(double value) {
    if (_statusGutter == value) return;
    _statusGutter = value;
    markNeedsLayout();
  }

  TextDirection _direction;
  set direction(TextDirection value) {
    if (_direction == value) return;
    _direction = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _MealCardRowData) {
      child.parentData = _MealCardRowData();
    }
  }

  Size _layoutRows(
    BoxConstraints constraints,
    ChildLayouter layoutChild, {
    required bool position,
  }) {
    assert(constraints.hasBoundedWidth);
    final [title, serving, macros, action, status] = getChildrenAsList();
    final width = constraints.maxWidth;
    final actionSize = layoutChild(
      action,
      BoxConstraints(maxHeight: constraints.maxHeight),
    );
    final gutter = math.max(actionSize.width, _statusGutter ?? 0);
    final actionGap = gutter > 0 ? 8.0 : 0.0;
    final titleSize = layoutChild(
      title,
      BoxConstraints.tightFor(width: math.max(0, width - gutter - actionGap)),
    );
    final fullWidth = BoxConstraints.tightFor(width: width);
    final servingSize = layoutChild(
      serving,
      (_statusGutter ?? 0) > 0 ? BoxConstraints(maxWidth: width) : fullWidth,
    );
    final statusSize = layoutChild(status, BoxConstraints(maxWidth: width));
    final macroSize = layoutChild(macros, fullWidth);
    final headingHeight = math.max(titleSize.height, actionSize.height);
    final titleTop = (headingHeight - titleSize.height) / 2;
    // Keep title, badges, action and natural height fixed. Logged entries
    // retain their existing 8 + 12 gaps; planned meals retain 4 + 8.
    final compact = _compact != false;
    final macroTop =
        headingHeight +
        (compact ? 4 : 8) +
        servingSize.height +
        (compact ? 8 : 12);
    final contentHeight = macroTop + macroSize.height;
    if (position) {
      final titleBounds = _textBounds(title);
      final servingBounds = _textBounds(serving);
      // Balance visible text, excluding each font's extra line-box leading.
      final servingTop =
          (titleTop +
              titleBounds.bottom +
              macroTop -
              servingBounds.top -
              servingBounds.bottom) /
          2;
      void place(RenderBox child, double x, double y) =>
          (child.parentData! as _MealCardRowData).offset = Offset(x, y);
      final rtl = _direction == TextDirection.rtl;
      place(title, rtl ? gutter + actionGap : 0, titleTop);
      place(
        serving,
        rtl && (_statusGutter ?? 0) > 0 ? width - servingSize.width : 0,
        servingTop,
      );
      place(macros, 0, macroTop);
      // Include the actual outer insets when centering in the full card.
      // Folded diary actions share the title row; unfolded diary actions
      // stay centered in the full meal content.
      final padding = compact
          ? MealInformationCard._compactPadding
          : const EdgeInsets.all(16);
      final actionTop = _centerAction == true
          ? (contentHeight + padding.bottom - padding.top - actionSize.height) /
                2
          : (headingHeight - actionSize.height) / 2;
      place(action, rtl ? 0 : width - actionSize.width, actionTop);
      final inlineStatus =
          statusSize.width > 0 &&
          servingSize.width + 8 + statusSize.width <=
              width - actionSize.width - actionGap &&
          statusSize.height <= servingSize.height;
      // Status never contributes another row or changes the meal's height.
      // When the serving line is full, use its already-reserved action gutter.
      place(
        status,
        inlineStatus
            ? (rtl
                  ? width - servingSize.width - 8 - statusSize.width
                  : servingSize.width + 8)
            : (rtl ? 0 : width - statusSize.width),
        inlineStatus
            ? servingTop + (servingSize.height - statusSize.height) / 2
            : math.max(0, (actionTop - statusSize.height) / 2),
      );
    }
    return constraints.constrain(Size(width, contentHeight));
  }

  Rect _textBounds(RenderBox root) {
    Rect? bounds;
    void visit(RenderObject child) {
      if (child is RenderParagraph) {
        final selection = TextSelection(
          baseOffset: 0,
          extentOffset: child.text
              .toPlainText(includeSemanticsLabels: false)
              .length,
        );
        for (final box in child.getBoxesForSelection(selection)) {
          final rect = MatrixUtils.transformRect(
            child.getTransformTo(root),
            box.toRect(),
          );
          bounds = bounds?.expandToInclude(rect) ?? rect;
        }
      } else {
        child.visitChildren(visit);
      }
    }

    visit(root);
    return bounds ?? Offset.zero & root.size;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => _layoutRows(
    constraints,
    ChildLayoutHelper.dryLayoutChild,
    position: false,
  );

  @override
  void performLayout() {
    size = _layoutRows(
      constraints,
      ChildLayoutHelper.layoutChild,
      position: true,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
