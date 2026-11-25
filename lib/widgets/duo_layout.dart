import 'dart:async';
import 'dart:ui' show DisplayFeature, DisplayFeatureType;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum DeviceLayoutProfile {
  standard,
  iPhoneDuo;

  static Future<DeviceLayoutProfile> detect() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return standard;
    const channel = MethodChannel('digigym/device_layout');
    try {
      final model = await channel.invokeMethod<String>('hardwareModel');
      return model == 'iPhone19,4' ? iPhoneDuo : standard;
    } on PlatformException {
      return standard;
    } on MissingPluginException {
      return standard;
    }
  }
}

enum DuoNavigationEdge { left, right }

enum DuoDisplay { outer, inner }

enum DuoPose {
  closedPortrait,
  closedLandscapeUpperLeft,
  closedLandscapeLowerRight,
  expandedLandscape,
  expandedPortrait,
}

/// UIKit geometry in logical points relative to the full Flutter view.
class DuoNavigationRegions {
  const DuoNavigationRegions({
    required this.size,
    required this.safeArea,
    required this.edge,
    required this.display,
    required this.occlusions,
    this.divisions = const [],
  });

  final Size size;
  final EdgeInsets safeArea;
  final DuoNavigationEdge? edge;
  final DuoDisplay display;
  final List<Rect> occlusions;
  final List<Rect> divisions;

  static Stream<DuoNavigationRegions?> observe() =>
      const EventChannel('digigym/duo_navigation_regions')
          .receiveBroadcastStream()
          .map(_decode);

  static DuoNavigationRegions? _decode(Object? event) {
    const headerLength = 9;
    if (event is! List ||
        event.length < headerLength ||
        (event.length - headerLength) % 4 != 0 ||
        !event.every((value) => value is num && value.isFinite)) {
      return null;
    }
    final values = event.cast<num>();
    double point(int index) => values[index].toDouble();
    final edge = switch (point(6)) {
      1 => DuoNavigationEdge.left,
      2 => DuoNavigationEdge.right,
      _ => null,
    };
    final display = switch (point(7)) {
      1 => DuoDisplay.outer,
      2 => DuoDisplay.inner,
      _ => null,
    };
    final occlusionCount = values[8];
    final rectangleCount = (values.length - headerLength) ~/ 4;
    if ((edge == null && point(6) != 0) ||
        display == null ||
        values.take(6).any((value) => value < 0) ||
        occlusionCount < 0 ||
        occlusionCount > rectangleCount ||
        occlusionCount != occlusionCount.toInt()) {
      return null;
    }
    final rects = [
      for (var i = headerLength; i < values.length; i += 4)
        Rect.fromLTWH(point(i), point(i + 1), point(i + 2), point(i + 3)),
    ];
    if (rects.any((rect) => rect.width < 0 || rect.height < 0)) return null;
    return DuoNavigationRegions(
      size: Size(point(0), point(1)),
      safeArea: EdgeInsets.fromLTRB(point(2), point(3), point(4), point(5)),
      edge: edge,
      display: display,
      occlusions: rects.take(occlusionCount.toInt()).toList(),
      divisions: rects.skip(occlusionCount.toInt()).toList(),
    );
  }

  DuoPose? get pose => switch ((display, size.width > size.height, edge)) {
    (DuoDisplay.outer, false, DuoNavigationEdge.right) =>
      DuoPose.closedPortrait,
    (DuoDisplay.outer, true, DuoNavigationEdge.left) =>
      DuoPose.closedLandscapeUpperLeft,
    (DuoDisplay.outer, true, DuoNavigationEdge.right) =>
      DuoPose.closedLandscapeLowerRight,
    (
      DuoDisplay.inner,
      true,
      DuoNavigationEdge.left || DuoNavigationEdge.right,
    ) =>
      DuoPose.expandedLandscape,
    (DuoDisplay.inner, false, _) => DuoPose.expandedPortrait,
    _ => null,
  };

  // Flutter and UIKit can deliver rotation updates in different frames.
  bool matches(MediaQueryData viewport) =>
      (size.width - viewport.size.width).abs() <= .01 &&
      (size.height - viewport.size.height).abs() <= .01 &&
      safeArea == viewport.viewPadding;

  Rect? pillFrame(MediaQueryData viewport) {
    final currentPose = pose;
    if (!matches(viewport) ||
        currentPose == null ||
        currentPose == DuoPose.expandedPortrait) {
      return null;
    }

    const width = DuoLayout.pillWidth;
    const height = DuoLayout.pillHeight;
    const margin = DuoLayout.pillEdge;
    final isLeft = edge == DuoNavigationEdge.left;
    final strip = isLeft
        ? Rect.fromLTWH(0, 0, safeArea.left, size.height)
        : Rect.fromLTWH(
            size.width - safeArea.right,
            0,
            safeArea.right,
            size.height,
          );

    // Prefer the broad edge occlusion that represents the status column.
    // Narrow camera rectangles do not define the column's alignment.
    var statusColumn = Rect.zero;
    for (final occlusion in occlusions) {
      final touchesEdge = isLeft
          ? occlusion.left <= 1
          : occlusion.right >= size.width - 1;
      final overlap = strip.intersect(occlusion);
      if (touchesEdge &&
          overlap.height > 0 &&
          overlap.width >= width &&
          overlap.width > statusColumn.width) {
        statusColumn = overlap;
      }
    }
    final column = statusColumn.isEmpty ? strip : statusColumn;
    // The indicators sit six points inward from the full strip's center on
    // Duo. A narrower reported column gives its own center without that bias.
    final opticalInset = column.width == strip.width
        ? math.min(6.0, math.max(0.0, (strip.width - width) / 2))
        : 0.0;
    final centerX = column.center.dx + (isLeft ? opticalInset : -opticalInset);

    final gestures = viewport.systemGestureInsets;
    var bottom =
        size.height -
        math.max(
          math.max(viewport.viewInsets.bottom, safeArea.bottom),
          gestures.bottom,
        ) -
        margin;
    if (currentPose == DuoPose.closedLandscapeLowerRight) {
      // The outer camera and system controls reserve the bottom of the rail
      // in this rotation. Use the upper edge of the reported reservation.
      final lowerRail = Rect.fromLTRB(
        centerX - width / 2,
        size.height / 2,
        centerX + width / 2,
        size.height,
      );
      final reservations = occlusions.where(lowerRail.overlaps);
      if (reservations.isEmpty) return null;
      for (final reservation in reservations) {
        bottom = math.min(bottom, reservation.top - margin);
      }
    }
    final frame = Rect.fromLTWH(
      centerX - width / 2,
      bottom - height,
      width,
      height,
    );
    if (!strip.contains(frame.topLeft) ||
        frame.right > strip.right ||
        frame.top < math.max(safeArea.top, gestures.top) ||
        frame.left < math.max(margin, gestures.left) ||
        frame.right > size.width - math.max(margin, gestures.right) ||
        occlusions.any(frame.overlaps) ||
        divisions.any(frame.overlaps)) {
      return null;
    }
    return frame;
  }
}

class DuoLayout extends InheritedWidget {
  const DuoLayout({
    super.key,
    required this.sideNavigation,
    this.expandedLandscape = false,
    this.pose,
    this.navigationRegions,
    required super.child,
  });

  static const pillWidth = 56.0;
  static const destinationHeight = 48.0;
  static const pillVerticalPadding = 6.0;
  static const pillEdge = 8.0;
  static const pillHeight = 5 * destinationHeight + 2 * pillVerticalPadding;
  static const columnGap = 20.0;

  /// The existing landscape content layouts are used in the approved poses.
  /// A new outer-display rail can coexist with the compact page layouts.
  final bool sideNavigation;
  final bool expandedLandscape;
  final DuoPose? pose;
  final DuoNavigationRegions? navigationRegions;

  static DuoPose? poseOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DuoLayout>()?.pose;

  static DuoNavigationRegions? regionsOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<DuoLayout>()
      ?.navigationRegions;

  static bool isOuterDisplay(BuildContext context) => switch (poseOf(context)) {
    DuoPose.closedPortrait ||
    DuoPose.closedLandscapeUpperLeft ||
    DuoPose.closedLandscapeLowerRight => true,
    _ => false,
  };

  static bool usesCompactTitles(BuildContext context) =>
      isOuterDisplay(context) || poseOf(context) == DuoPose.expandedPortrait;

  static bool hasSideNavigation(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DuoLayout>()?.sideNavigation ??
      false;

  static bool hasExpandedLandscape(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<DuoLayout>()
          ?.expandedLandscape ??
      false;

  static bool isExpandedLandscapeSize(Size size) =>
      size.width >= 840 && size.height >= 560 && size.width > size.height;

  static bool fitsColumns(
    BuildContext context,
    double width, {
    required double firstMin,
    required double secondMin,
  }) =>
      hasSideNavigation(context) &&
      MediaQuery.textScalerOf(context).scale(14) <= 18.2 &&
      width >= firstMin + columnGap + secondMin;

  /// Keeps the approved column proportions on ordinary windows; a reported
  /// vertical hinge supplies the actual gap and pane widths instead.
  static ({double first, double gap, double second})? columns(
    BuildContext context,
    double width, {
    required double firstMin,
    required double secondMin,
    double firstFraction = .5,
    bool allowLargeText = false,
  }) {
    if (!(hasSideNavigation(context) ||
            (allowLargeText && hasExpandedLandscape(context))) ||
        width < firstMin + columnGap + secondMin ||
        (!allowLargeText &&
            MediaQuery.textScalerOf(context).scale(14) > 18.2)) {
      return null;
    }
    final media = MediaQuery.of(context);
    final hinge = DuoWindowGeometry.verticalSeparator(media);
    if (hinge != null) {
      final origin = (media.size.width - width) / 2;
      final first = hinge.left - origin - 10;
      final second = width - (hinge.right - origin) - 10;
      if (first < firstMin || second < secondMin) return null;
      return (first: first, gap: hinge.width + 20, second: second);
    }
    final first = ((width - columnGap) * firstFraction).clamp(
      firstMin,
      width - columnGap - secondMin,
    );
    return (first: first, gap: columnGap, second: width - columnGap - first);
  }

  static Widget pane(BuildContext context, Rect bounds, Widget child) {
    final media = MediaQuery.of(context);
    return media.displayFeatures.isEmpty
        ? child
        : MediaQuery(
            data: DuoWindowGeometry.mediaForRegion(media, bounds),
            child: child,
          );
  }

  /// A single header or detail list stays on one side of a reported hinge.
  static Widget safePanel(BuildContext context, Widget child) {
    final media = MediaQuery.of(context);
    final hinge = DuoWindowGeometry.verticalSeparator(media);
    if (hinge == null) return child;
    return LayoutBuilder(
      builder: (context, constraints) {
        final origin = (media.size.width - constraints.maxWidth) / 2;
        final width = hinge.left - origin - 10;
        return width > 0 && width < constraints.maxWidth
            ? Align(
                alignment: Alignment.topLeft,
                child: SizedBox(width: width, child: child),
              )
            : child;
      },
    );
  }

  @override
  bool updateShouldNotify(DuoLayout oldWidget) =>
      sideNavigation != oldWidget.sideNavigation ||
      expandedLandscape != oldWidget.expandedLandscape ||
      pose != oldWidget.pose ||
      navigationRegions != oldWidget.navigationRegions;
}

/// Shares verified native geometry across routes without replacing its stream
/// during login/logout. Demo supplies its existing root subscription's data.
class DuoPoseScope extends StatefulWidget {
  const DuoPoseScope({
    super.key,
    required this.deviceProfile,
    this.navigationRegions,
    this.observeNativeRegions = true,
    required this.child,
  });

  final DeviceLayoutProfile deviceProfile;
  final DuoNavigationRegions? navigationRegions;
  final bool observeNativeRegions;
  final Widget child;

  @override
  State<DuoPoseScope> createState() => _DuoPoseScopeState();
}

class _DuoPoseScopeState extends State<DuoPoseScope> {
  StreamSubscription<DuoNavigationRegions?>? _subscription;
  DuoNavigationRegions? _regions;

  void _observe() {
    if (!widget.observeNativeRegions ||
        widget.deviceProfile != DeviceLayoutProfile.iPhoneDuo ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    _subscription = DuoNavigationRegions.observe().listen(
      (regions) {
        if (mounted) setState(() => _regions = regions);
      },
      onError: (Object _) {
        if (mounted) setState(() => _regions = null);
      },
    );
  }

  @override
  void initState() {
    super.initState();
    _observe();
  }

  @override
  void didUpdateWidget(DuoPoseScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.deviceProfile != widget.deviceProfile ||
        oldWidget.observeNativeRegions != widget.observeNativeRegions) {
      unawaited(_subscription?.cancel());
      _subscription = null;
      _regions = null;
      _observe();
    }
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.deviceProfile == DeviceLayoutProfile.standard) {
      return widget.child;
    }
    final regions = widget.deviceProfile == DeviceLayoutProfile.iPhoneDuo
        ? widget.navigationRegions ?? _regions
        : null;
    return DuoLayout(
      sideNavigation: false,
      navigationRegions: regions,
      pose: regions?.matches(MediaQuery.of(context)) == true
          ? regions?.pose
          : null,
      child: widget.child,
    );
  }
}

/// Keeps both sections mounted when the window switches between layouts.
class DuoColumns extends StatelessWidget {
  const DuoColumns({
    super.key,
    required this.first,
    required this.second,
    required this.firstMin,
    required this.secondMin,
    this.firstFraction = .5,
    this.stackedGap = 20,
    this.fillHeight = false,
  });

  final Widget first;
  final Widget second;
  final double firstMin;
  final double secondMin;
  final double firstFraction;
  final double stackedGap;
  final bool fillHeight;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final columns = DuoLayout.columns(
        context,
        width,
        firstMin: firstMin,
        secondMin: secondMin,
        firstFraction: firstFraction,
        allowLargeText: fillHeight,
      );
      final firstWidth = columns?.first ?? width;
      final media = MediaQuery.of(context);
      final origin = (media.size.width - width) / 2;
      Widget region(Widget child, double left, double paneWidth) =>
          columns == null
          ? child
          : DuoLayout.pane(
              context,
              Rect.fromLTWH(left, 0, paneWidth, media.size.height),
              child,
            );
      return Flex(
        direction: columns != null ? Axis.horizontal : Axis.vertical,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: fillHeight && columns != null
            ? CrossAxisAlignment.stretch
            : CrossAxisAlignment.start,
        spacing: columns?.gap ?? stackedGap,
        children: [
          SizedBox(width: firstWidth, child: region(first, origin, firstWidth)),
          SizedBox(
            width: columns?.second ?? width,
            child: region(
              second,
              origin + firstWidth + (columns?.gap ?? 0),
              columns?.second ?? width,
            ),
          ),
        ],
      );
    },
  );
}

/// Android consumes Flutter's reported display features, never guessed device
/// coordinates. Native Duo geometry remains the reference for its status rail.
class DuoWindowGeometry {
  final Rect content;
  final Rect? rail;
  final DuoPose pose;
  const DuoWindowGeometry(this.content, this.rail, this.pose);

  /// Flutter removes region insets but deliberately retains global size and
  /// feature coordinates. Pane content needs those coordinates rebased as well.
  static MediaQueryData mediaForRegion(
    MediaQueryData media,
    Rect bounds,
  ) => media
      .removeDisplayFeatures(bounds)
      .copyWith(
        size: bounds.size,
        displayFeatures: [
          for (final feature in media.displayFeatures)
            if (bounds.overlaps(feature.bounds))
              DisplayFeature(
                bounds: feature.bounds.intersect(bounds).shift(-bounds.topLeft),
                type: feature.type,
                state: feature.state,
              ),
        ],
        systemGestureInsets: EdgeInsets.fromLTRB(
          math.max(0, media.systemGestureInsets.left - bounds.left),
          math.max(0, media.systemGestureInsets.top - bounds.top),
          math.max(
            0,
            media.systemGestureInsets.right - (media.size.width - bounds.right),
          ),
          math.max(
            0,
            media.systemGestureInsets.bottom -
                (media.size.height - bounds.bottom),
          ),
        ),
      );

  static Rect? verticalSeparator(MediaQueryData media) {
    for (final feature in media.displayFeatures) {
      if ((feature.type == DisplayFeatureType.hinge ||
              feature.type == DisplayFeatureType.fold) &&
          feature.bounds.height >= media.size.height * .8 &&
          feature.bounds.left > 0 &&
          feature.bounds.right < media.size.width) {
        return feature.bounds;
      }
    }
    return null;
  }

  static DuoWindowGeometry? resolve(
    MediaQueryData media, {
    DuoNavigationRegions? native,
  }) {
    final window = Offset.zero & media.size;
    final features = DisplayFeatureSubScreen.avoidBounds(media).toList();
    final regions = DisplayFeatureSubScreen.subScreensInBounds(
      window,
      features,
    ).toList();
    final hinge = verticalSeparator(media);
    final nativeInner =
        native?.matches(media) == true && native?.display == DuoDisplay.inner;
    final wide =
        (media.size.width >= 840 && media.size.height >= 560) ||
        nativeInner ||
        regions.length > 1;
    if (!wide) return null;
    var area = window;
    // Horizontal folds and very large text use a whole unobstructed region.
    // This is a safe stacked fallback, not a fabricated two-screen layout.
    if (regions.length > 1 &&
        (hinge == null ||
            media.textScaler.scale(14) > 18.2 ||
            regions.any((r) => r.width < 380))) {
      area = regions.reduce(
        (a, b) => a.width * a.height >= b.width * b.height ? a : b,
      );
    }
    area = Rect.fromLTRB(
      math.max(area.left, media.viewPadding.left),
      area.top,
      math.min(area.right, media.size.width - media.viewPadding.right),
      math.min(area.bottom, media.size.height - media.viewInsets.bottom),
    );
    final nativeRail = nativeInner ? native?.pillFrame(media) : null;
    Rect? rail = nativeRail;
    final bottom =
        math.min(
          area.bottom,
          media.size.height -
              math.max(
                media.viewPadding.bottom,
                media.systemGestureInsets.bottom,
              ),
        ) -
        DuoLayout.pillEdge;
    final candidate = Rect.fromLTWH(
      area.right - DuoLayout.pillWidth - DuoLayout.pillEdge,
      bottom - DuoLayout.pillHeight,
      DuoLayout.pillWidth,
      DuoLayout.pillHeight,
    );
    if (rail == null &&
        area.width >= 360 &&
        candidate.top >= math.max(area.top + 8, media.viewPadding.top) &&
        !features.any(candidate.overlaps)) {
      rail = candidate;
    }
    if (rail != null && nativeRail == null) {
      area = Rect.fromLTRB(
        area.left,
        area.top,
        rail.left - DuoLayout.pillEdge,
        area.bottom,
      );
    }
    if (hinge != null &&
        (hinge.left - area.left < 380 || area.right - hinge.right < 380)) {
      final usable = regions
          .map((r) => r.intersect(area))
          .where((r) => !r.isEmpty)
          .toList();
      if (usable.isNotEmpty) {
        area = usable.reduce(
          (a, b) => a.width * a.height >= b.width * b.height ? a : b,
        );
      }
    }
    return DuoWindowGeometry(
      area,
      rail,
      media.size.width > media.size.height
          ? DuoPose.expandedLandscape
          : DuoPose.expandedPortrait,
    );
  }
}

/// Shared native landscape content alignment. The rail stays outside this inset.
/// Native status reservations scale with the active display, unlike a fixed
/// per-page toolbar offset. Folded, standard phones and dialogs are untouched.
class DuoHeaderInset extends StatelessWidget {
  const DuoHeaderInset({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (context.dependOnInheritedWidgetOfExactType<_HeaderInsetApplied>() !=
            null ||
        Theme.of(context).platform != TargetPlatform.iOS ||
        DuoLayout.poseOf(context) != DuoPose.expandedLandscape) {
      return child;
    }
    final regions = DuoLayout.regionsOf(context);
    final strip = regions == null
        ? 0.0
        : math.max(regions.safeArea.left, regions.safeArea.right);
    final inset = strip * .28;
    final media = MediaQuery.of(context);
    return _HeaderInsetApplied(
      child: MediaQuery(
        key: const ValueKey('duo-landscape-header-inset'),
        data: media.copyWith(
          padding: media.padding.copyWith(
            top: math.max(media.padding.top, inset),
          ),
        ),
        child: child,
      ),
    );
  }
}

class _HeaderInsetApplied extends InheritedWidget {
  const _HeaderInsetApplied({required super.child});
  @override
  bool updateShouldNotify(_HeaderInsetApplied oldWidget) => false;
}

/// Forms and pushed detail pages stay wholly within a reported display region.
/// Flutter's dialog routes already use this same sub-screen calculation.
class DuoSafeRoute extends StatelessWidget {
  final Widget child;
  const DuoSafeRoute({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if ((Theme.of(context).platform != TargetPlatform.android &&
            Theme.of(context).platform != TargetPlatform.iOS) ||
        media.displayFeatures.isEmpty) {
      return DuoHeaderInset(child: child);
    }
    final regions = DisplayFeatureSubScreen.subScreensInBounds(
      Offset.zero & media.size,
      DisplayFeatureSubScreen.avoidBounds(media),
    ).toList();
    if (regions.length < 2) return DuoHeaderInset(child: child);
    final bounds = regions.first;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        bounds.left,
        bounds.top,
        media.size.width - bounds.right,
        media.size.height - bounds.bottom,
      ),
      child: MediaQuery(
        data: DuoWindowGeometry.mediaForRegion(media, bounds),
        child: child,
      ),
    );
  }
}

/// Variable-height cards in reading order. Each card stays whole.
class DuoCardGrid extends StatelessWidget {
  const DuoCardGrid({
    super.key,
    required this.cards,
    required this.spacing,
    this.minCardWidth = 340,
  });

  final List<Widget> cards;
  final double spacing;
  final double minCardWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = DuoLayout.columns(
        context,
        constraints.maxWidth,
        firstMin: minCardWidth,
        secondMin: minCardWidth,
      );
      final width = columns?.first ?? constraints.maxWidth;
      return Wrap(
        spacing: columns?.gap ?? DuoLayout.columnGap,
        runSpacing: spacing,
        children: [
          for (var i = 0; i < cards.length; i++)
            SizedBox(
              width: i.isOdd ? columns?.second ?? width : width,
              child: cards[i],
            ),
        ],
      );
    },
  );
}
