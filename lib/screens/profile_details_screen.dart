import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../config/platform_features.dart';
import '../models/user_profile.dart';
import '../services/local_profile_personalization.dart';
import '../services/nutrition_goal_preferences.dart';
import 'profile_picture_screen.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../utils/measurement_units.dart';
import '../widgets/dashboard_glass_card.dart';
import '../widgets/profile_components.dart';
import '../widgets/profile_information.dart';
import '../widgets/profile_fitness_dashboard.dart';

/// Reads the same profile supplied by HomeScreen, without copying or persisting it.
class ProfileDetailsScreen extends StatelessWidget {
  final UserProfile user;
  final bool embedded;
  final String? avatarInitials;
  final ImageProvider? avatarImage;
  final LocalProfilePersonalization? personalization;
  final NutritionGoalPreferences? nutritionGoals;

  const ProfileDetailsScreen({
    super.key,
    required this.user,
    this.embedded = false,
    this.avatarInitials,
    this.avatarImage,
    this.personalization,
    this.nutritionGoals,
  });

  @override
  Widget build(BuildContext context) {
    final dashboard =
        !kIsWeb &&
        !user.isDemo &&
        (Theme.of(context).platform == TargetPlatform.android ||
            Theme.of(context).platform == TargetPlatform.iOS);
    if (dashboard) {
      final media = MediaQuery.of(context);
      final foldedDuo = DigiGymFeatures.compactDuo(context);
      // Folded Duo reserves its safe inset inside the scroll content so the
      // viewport reaches the display edge. Other destinations keep their
      // existing outer SafeArea and only add uncovered gesture clearance.
      final bottomClearance = foldedDuo
          ? 24.0 +
                math.max(
                  media.viewPadding.bottom,
                  math.max(
                    media.padding.bottom,
                    media.systemGestureInsets.bottom,
                  ),
                )
          : 32.0 +
                math.max(
                  0.0,
                  media.systemGestureInsets.bottom - media.padding.bottom,
                );
      final local = personalization?.accountId == user.accountId
          ? personalization
          : null;
      Widget content() => ProfileFitnessDashboard(
        user: user,
        initials: avatarInitials,
        image: local == null
            ? avatarImage
            : local.avatarBytes == null
            ? null
            : MemoryImage(local.avatarBytes!),
        showEmail: local?.showEmail ?? true,
        emailPreferenceReady: local?.ready ?? true,
        preferHorizontalHeader: embedded,
        groupedLists:
            (Theme.of(context).platform == TargetPlatform.iOS ||
            DigiGymFeatures.androidPresentation(context)),
        showIdentity:
            !embedded ||
            !(Theme.of(context).platform == TargetPlatform.iOS ||
                DigiGymFeatures.androidPresentation(context)),
        showAvatar: !foldedDuo && !DigiGymFeatures.androidPresentation(context),
        nutritionGoals: nutritionGoals?.accountId == user.accountId
            ? nutritionGoals
            : null,
        onEditPhoto: local == null || DigiGymFeatures.currentWorkflows(context)
            ? null
            : () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => ProfilePictureScreen(
                    personalization: local,
                    name: user.name,
                    initials: avatarInitials,
                  ),
                ),
              ),
      );
      if (embedded) {
        return local == null
            ? content()
            : ListenableBuilder(
                listenable: local,
                builder: (_, _) => content(),
              );
      }
      return ProfileDestinationScaffold(
        title: 'Profile Details',
        // Keep the viewport at the display edge. Reserve the bottom inset in
        // scroll content, rather than clipping the viewport above a fixed band.
        useBottomSafeArea: !foldedDuo,
        child: SingleChildScrollView(
          key: const PageStorageKey('profile-details-dashboard-scroll'),
          padding: EdgeInsets.fromLTRB(20, 20, 20, bottomClearance),
          child: local == null
              ? content()
              : ListenableBuilder(
                  listenable: local,
                  builder: (_, _) => content(),
                ),
        ),
      );
    }
    final rows = [
      ProfileInformation(title: 'Name', value: user.name, connected: true),
      ProfileInformation(title: 'Email', value: user.email, connected: true),
      ProfileInformation(
        title: 'Age',
        value: '${user.age} years',
        connected: true,
      ),
      ProfileInformation(
        title: 'Height',
        value: MeasurementUnits.formatHeight(user.height),
        connected: true,
      ),
      ProfileInformation(
        title: 'Weight',
        value: MeasurementUnits.formatWeight(user.weight),
        connected: true,
      ),
      ProfileInformation(
        title: 'BMI',
        value: user.bmi.toStringAsFixed(1),
        connected: true,
      ),
      ProfileInformation(
        title: 'Fitness Level',
        value: user.fitnessLevel,
        connected: true,
        valueColor: DigiGymFitnessLevelColors.forLevel(user.fitnessLevel),
      ),
      ProfileInformation(
        title: 'Fitness Goal',
        value: user.fitnessGoal,
        connected: true,
      ),
      ProfileInformation(
        title: 'Workout Time',
        value: '${user.workoutTime} minutes',
        connected: true,
      ),
      ProfileInformation(
        title: 'Diet',
        value: user.dietaryPreference,
        connected: true,
      ),
      if (user.bodyType.trim().isNotEmpty)
        ProfileInformation(
          title: 'Body Type',
          value: user.bodyType,
          connected: true,
        ),
    ];
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (personalization case final local?)
          ListenableBuilder(
            listenable: local,
            builder: (context, _) => Column(
              children: [
                ProfileAvatar(
                  size: 100,
                  name: user.name,
                  initials: avatarInitials,
                  image: local.avatarBytes == null
                      ? null
                      : MemoryImage(local.avatarBytes!),
                ),
                if (Theme.of(context).platform != TargetPlatform.iOS)
                  TextButton.icon(
                    key: const ValueKey('edit-profile-picture'),
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => ProfilePictureScreen(
                          personalization: local,
                          name: user.name,
                          initials: avatarInitials,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit Photo'),
                  ),
              ],
            ),
          )
        else
          Center(
            child: ProfileAvatar(
              size: 100,
              name: user.name,
              initials: avatarInitials,
              image: avatarImage,
            ),
          ),
        const SizedBox(height: 24),
        DashboardGlassCard(
          key: const ValueKey('profile-details-panel'),
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0)
                  const Divider(
                    height: 1,
                    thickness: .6,
                    indent: 16,
                    endIndent: 16,
                  ),
                rows[i],
              ],
            ],
          ),
        ),
      ],
    );
    return embedded
        ? details
        : ProfileDestinationScaffold(
            title: 'Profile Details',
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: details,
            ),
          );
  }
}
