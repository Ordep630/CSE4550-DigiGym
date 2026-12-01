import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../services/nutrition_goal_preferences.dart';
import '../utils/calorie_format.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../utils/measurement_units.dart';
import 'dashboard_glass_card.dart';
import 'profile_components.dart';
import 'soft_glow_icon.dart';
import 'dashboard_information_dialogs.dart';

/// Width-responsive content only. This makes no assumptions about Duo regions,
/// a hinge, navigation placement, profile persistence, or editing permissions.
class ProfileFitnessDashboard extends StatelessWidget {
  final UserProfile user;
  final ImageProvider? image;
  final String? initials;
  final VoidCallback? onEditPhoto;
  final bool showEmail;
  final bool emailPreferenceReady;
  final bool preferHorizontalHeader;
  final bool groupedLists;
  final bool showIdentity;
  final bool showAvatar;
  final NutritionGoalPreferences? nutritionGoals;

  const ProfileFitnessDashboard({
    super.key,
    required this.user,
    this.image,
    this.initials,
    this.onEditPhoto,
    this.showEmail = true,
    this.emailPreferenceReady = true,
    this.preferHorizontalHeader = false,
    this.groupedLists = false,
    this.showIdentity = true,
    this.showAvatar = true,
    this.nutritionGoals,
  });

  String _text(String value) => value.trim().isEmpty ? 'Not set' : value;
  bool _measurement(double value) => value.isFinite && value > 0;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1080),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final theme = Theme.of(context);
          final wide =
              constraints.maxWidth >= 820 &&
              MediaQuery.textScalerOf(context).scale(14) <= 21;
          final horizontalHeader =
              wide ||
              (preferHorizontalHeader &&
                  constraints.maxWidth >= 420 &&
                  MediaQuery.textScalerOf(context).scale(14) <= 18.2);
          final avatarSize = wide
              ? 144.0
              : constraints.maxWidth < 300
              ? 140.0
              : 152.0;
          final accent = DigiGymSurfaces.of(context).accent;
          final avatar = Semantics(
            image: true,
            label: 'Profile picture for ${user.name}',
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: accent.withValues(alpha: .20)),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: .07),
                    blurRadius: 18,
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: ProfileAvatar(
                  key: const ValueKey('profile-details-avatar'),
                  size: avatarSize,
                  name: user.name,
                  initials: initials,
                  image: image,
                ),
              ),
            ),
          );
          final editableAvatar = Stack(
            clipBehavior: Clip.none,
            children: [
              avatar,
              if (onEditPhoto != null)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Semantics(
                    key: const ValueKey('edit-profile-picture'),
                    label: 'Edit Photo',
                    button: true,
                    onTap: onEditPhoto,
                    excludeSemantics: true,
                    child: Tooltip(
                      message: 'Edit Photo',
                      child: SizedBox.square(
                        dimension: 48,
                        child: Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: onEditPhoto,
                            child: Center(
                              child: SizedBox.square(
                                dimension: 38,
                                child: DashboardGlassCard(
                                  key: const ValueKey('profile-photo-camera'),
                                  variant: DashboardGlassVariant.pearl,
                                  cornerRadius: 19,
                                  padding: EdgeInsets.zero,
                                  child: Icon(
                                    Icons.camera_alt_outlined,
                                    size: 19,
                                    color: accent,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
          final identity = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: horizontalHeader
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              Text(
                _text(user.name),
                key: const ValueKey('profile-details-name'),
                textAlign: horizontalHeader
                    ? TextAlign.start
                    : TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontSize: 26,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                !emailPreferenceReady
                    ? 'Preference unavailable'
                    : showEmail
                    ? _text(user.email)
                    : 'Hidden in Preferences',
                key: const ValueKey('profile-details-email'),
                textAlign: horizontalHeader
                    ? TextAlign.start
                    : TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 14,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          );
          final header = !showAvatar
              ? KeyedSubtree(
                  key: const ValueKey('profile-dashboard-compact-identity'),
                  child: identity,
                )
              : horizontalHeader
              ? Row(
                  key: const ValueKey('profile-dashboard-header-wide'),
                  children: [
                    editableAvatar,
                    const SizedBox(width: 24),
                    Expanded(child: identity),
                  ],
                )
              : Column(
                  key: const ValueKey('profile-dashboard-header-phone'),
                  children: [
                    editableAvatar,
                    const SizedBox(height: 12),
                    identity,
                  ],
                );
          Widget section(String title, Widget child) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              child,
            ],
          );
          Widget grid(List<ProfileDashboardTile> tiles) => groupedLists
              ? ProfileGroupedList(tiles: tiles, bmi: user.bmi)
              : Column(
                  children: [
                    for (var row = 0; row < tiles.length; row += 2) ...[
                      if (row > 0) const SizedBox(height: 12),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: tiles[row]),
                            const SizedBox(width: 12),
                            Expanded(child: tiles[row + 1]),
                          ],
                        ),
                      ),
                    ],
                  ],
                );
          final body = section(
            'Body Stats',
            grid([
              ProfileDashboardTile(
                id: 'height',
                label: 'Height',
                icon: Icons.height_rounded,
                value: _measurement(user.height)
                    ? MeasurementUnits.formatHeight(user.height)
                    : 'Not set',
                numeric: true,
              ),
              ProfileDashboardTile(
                id: 'weight',
                label: 'Weight',
                icon: Icons.monitor_weight_outlined,
                value: _measurement(user.weight)
                    ? MeasurementUnits.formatWeight(user.weight)
                    : 'Not set',
                numeric: true,
              ),
              ProfileDashboardTile(
                id: 'body-type',
                label: 'Body Type',
                icon: Icons.accessibility_new_rounded,
                value: _text(user.bodyType),
              ),
              ProfileDashboardTile(
                id: 'bmi',
                label: 'BMI',
                icon: Icons.insights_rounded,
                value:
                    _measurement(user.height) &&
                        _measurement(user.weight) &&
                        user.bmi.isFinite
                    ? user.bmi.toStringAsFixed(1)
                    : 'Not set',
                numeric: true,
              ),
            ]),
          );
          final fitness = section(
            'Fitness Profile',
            grid([
              ProfileDashboardTile(
                id: 'goal',
                label: 'Fitness Goal',
                icon: Icons.fitness_center_rounded,
                value: _text(user.fitnessGoal),
              ),
              ProfileDashboardTile(
                id: 'level',
                label: 'Fitness Level',
                icon: Icons.bar_chart_rounded,
                value: _text(user.fitnessLevel),
              ),
              ProfileDashboardTile(
                id: 'time',
                label: 'Workout Time',
                icon: Icons.timer_outlined,
                value: user.workoutTime > 0
                    ? '${user.workoutTime} minutes'
                    : 'Not set',
              ),
              ProfileDashboardTile(
                id: 'diet',
                label: 'Diet Preference',
                icon: Icons.eco_outlined,
                value: _text(user.dietaryPreference),
              ),
            ]),
          );
          return Column(
            key: const ValueKey('profile-fitness-dashboard'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showIdentity) ...[header, const SizedBox(height: 24)],
              if (wide && !groupedLists)
                Row(
                  key: const ValueKey('profile-dashboard-sections-wide'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 45, child: body),
                    const SizedBox(width: 24),
                    Expanded(flex: 55, child: fitness),
                  ],
                )
              else ...[
                body,
                const SizedBox(height: 24),
                fitness,
              ],
              if (groupedLists) ...[
                const SizedBox(height: 24),
                section(
                  'Nutrition Goals',
                  ProfileNutritionGoalsCard(
                    accountId: user.accountId,
                    controller: nutritionGoals,
                    suggestedCalories: user.estimatedCalories,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    ),
  );
}

/// Read-only, content-driven glass tile. A minimum height keeps the normal grid
/// substantial; larger text and long preferences can grow instead of clipping.
class ProfileDashboardTile extends StatelessWidget {
  final String id;
  final String label;
  final String value;
  final IconData icon;
  final bool numeric;
  const ProfileDashboardTile({
    super.key,
    required this.id,
    required this.label,
    required this.value,
    required this.icon,
    this.numeric = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final glyph = SoftGlowIcon(
      icon: icon,
      color: DigiGymSurfaces.of(context).accent,
      size: 24,
      iconSize: 21,
      glowIntensity: .35,
    );
    final valueWidget = Text(
      value,
      style: theme.textTheme.titleMedium?.copyWith(
        fontSize: numeric && value != 'Not set' ? 28 : 18,
        height: 1.25,
        fontWeight: FontWeight.w600,
      ),
    );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        valueWidget,
        const SizedBox(height: 5),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
    return DashboardGlassCard(
      key: ValueKey('profile-stat-$id'),
      variant: DashboardGlassVariant.pearl,
      cornerRadius: 20,
      padding: EdgeInsets.zero,
      child: ProfileGlassLighting(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 118),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [glyph, const SizedBox(height: 8), details],
            ),
          ),
        ),
      ),
    );
  }
}

/// Readable groups share profile row spacing, glass, and information controls.
class ProfileGroupedList extends StatelessWidget {
  final List<ProfileDashboardTile> tiles;
  final double bmi;
  final Map<String, VoidCallback> informationActions;
  final Map<String, String> valueHints;
  const ProfileGroupedList({
    super.key,
    required this.tiles,
    required this.bmi,
    this.informationActions = const {},
    this.valueHints = const {},
  });
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DashboardGlassCard(
      key: ValueKey('profile-group-${tiles.first.id}'),
      variant: DashboardGlassVariant.pearl,
      padding: EdgeInsets.zero,
      child: ProfileGlassLighting(
        child: Column(
          children: [
            for (var i = 0; i < tiles.length; i++) ...[
              if (i > 0)
                const Divider(
                  height: 1,
                  thickness: .6,
                  indent: 14,
                  endIndent: 14,
                ),
              Material(
                type: MaterialType.transparency,
                child: InkWell(
                  key: ValueKey('profile-stat-${tiles[i].id}'),
                  onTap:
                      informationActions[tiles[i].id] ??
                      (tiles[i].id == 'bmi'
                          ? () => showDashboardBmiDialog(context, bmi: bmi)
                          : null),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          SoftGlowIcon(
                            icon: tiles[i].icon,
                            color: DigiGymSurfaces.of(context).accent,
                            size: 24,
                            iconSize: 21,
                            glowIntensity: .35,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 45,
                            child: Text(
                              tiles[i].label,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 55,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  tiles[i].value,
                                  textAlign: TextAlign.right,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (valueHints[tiles[i].id]
                                    case final String hint)
                                  Text(
                                    hint,
                                    textAlign: TextAlign.right,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (tiles[i].id == 'bmi' ||
                              informationActions.containsKey(tiles[i].id)) ...[
                            const SizedBox(width: 6),
                            Icon(
                              Icons.info_outline,
                              size: 15,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A read-only view of the same account's saved overrides and calorie suggestion.
/// It never reads food intake or invents suggested macro targets.
class ProfileNutritionGoalsCard extends StatelessWidget {
  const ProfileNutritionGoalsCard({
    super.key,
    required this.accountId,
    required this.controller,
    required this.suggestedCalories,
  });

  final String? accountId;
  final NutritionGoalPreferences? controller;
  final int suggestedCalories;

  @override
  Widget build(BuildContext context) {
    final owned = accountId != null && controller?.accountId == accountId
        ? controller
        : null;
    return owned == null
        ? _content(context, null)
        : ListenableBuilder(
            listenable: owned,
            builder: (context, _) => _content(context, owned),
          );
  }

  Widget _content(BuildContext context, NutritionGoalPreferences? goals) {
    final ready = goals?.ready == true;
    final values = goals?.values;
    final unavailable = goals == null || goals.error != null
        ? 'Unavailable'
        : 'Loading…';
    String grams(double? value) => value == null
        ? 'Not set'
        : '${value == value.truncateToDouble() ? value.toStringAsFixed(0) : value} g';
    final rows = [
      ProfileDashboardTile(
        id: 'nutrition-calories',
        label: 'Calories',
        icon: Icons.local_fire_department_outlined,
        value: ready
            ? CalorieFormat.format(
                values!.effectiveCalories(suggestedCalories),
                grouped: true,
              )
            : unavailable,
      ),
      ProfileDashboardTile(
        id: 'nutrition-protein',
        label: 'Protein',
        icon: Icons.fitness_center_outlined,
        value: ready ? grams(values!.proteinGrams) : unavailable,
      ),
      ProfileDashboardTile(
        id: 'nutrition-carbohydrates',
        label: 'Carbohydrates',
        icon: Icons.grain_outlined,
        value: ready ? grams(values!.carbohydrateGrams) : unavailable,
      ),
      ProfileDashboardTile(
        id: 'nutrition-fat',
        label: 'Fat',
        icon: Icons.water_drop_outlined,
        value: ready ? grams(values!.fatGrams) : unavailable,
      ),
    ];
    return KeyedSubtree(
      key: const ValueKey('profile-nutrition-goals'),
      child: ProfileGroupedList(
        tiles: rows,
        bmi: double.nan,
        valueHints: {
          if (ready && values!.calories == null)
            'nutrition-calories': 'Suggested',
        },
        informationActions: {
          for (final topic in ProfileNutritionTopic.values)
            'nutrition-${topic.name}': () =>
                showProfileNutritionInformationDialog(context, topic),
        },
      ),
    );
  }
}
