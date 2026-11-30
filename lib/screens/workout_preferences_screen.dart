import '../services/recommendation_preferences.dart';

import 'package:flutter/material.dart';

import '../services/workout_start_preference.dart';
import '../services/local_profile_personalization.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../widgets/dashboard_glass_card.dart';
import '../widgets/profile_components.dart';

class WorkoutPreferencesScreen extends StatefulWidget {
  final WorkoutStartPreference preference;
  final bool embedded;
  final LocalProfilePersonalization? personalization;

  const WorkoutPreferencesScreen({
    super.key,
    required this.preference,
    this.embedded = false,
    this.personalization,
  });

  @override
  State<WorkoutPreferencesScreen> createState() =>
      _WorkoutPreferencesScreenState();
}

class _WorkoutPreferencesScreenState extends State<WorkoutPreferencesScreen> {
  bool? _enabled;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    widget.preference.confirmationEnabled().then((enabled) {
      if (mounted) setState(() => _enabled = enabled);
    });
  }

  Future<void> _setConfirmation(bool enabled) async {
    setState(() => _saving = true);
    try {
      await widget.preference.setConfirmationEnabled(enabled);
      if (mounted) setState(() => _enabled = enabled);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save the workout preference. Try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget settings(BuildContext context) {
      final surfaces = DigiGymSurfaces.of(context);
      final confirmation = DashboardGlassCard(
        padding: EdgeInsets.zero,
        child: SwitchListTile(
          key: const ValueKey('confirm-before-starting-workouts'),
          title: const Text('Confirm Before Starting Workouts'),
          value: _enabled ?? true,
          onChanged: _enabled == null || _saving ? null : _setConfirmation,
          activeTrackColor: surfaces.accent,
          activeThumbColor: surfaces.onAccent,
        ),
      );
      final local = widget.personalization;
      final recommendations =
          RecommendationPreferencesScope.isNativeDuo(context)
          ? RecommendationPreferencesScope.maybeOf(context)
          : null;
      if (local == null && recommendations == null) return confirmation;
      Widget recommendationToggle({
        required String id,
        required String title,
        required bool value,
        required Future<bool> Function(bool) save,
      }) => DashboardGlassCard(
        padding: EdgeInsets.zero,
        child: SwitchListTile(
          key: ValueKey(id),
          title: Text(title),
          value: value,
          onChanged: recommendations!.ready && !recommendations.busy
              ? save
              : null,
          activeTrackColor: surfaces.accent,
          activeThumbColor: surfaces.onAccent,
        ),
      );
      Widget heading(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(letterSpacing: 1.1),
        ),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (local != null) ...[
            heading('PROFILE'),
            DashboardGlassCard(
              padding: EdgeInsets.zero,
              child: SwitchListTile(
                key: const ValueKey('show-email-on-profile'),
                title: const Text('Show Email on Profile Card'),
                subtitle: const Text(
                  'Only affects the main Profile card on this device.',
                ),
                value: local.ready && local.showEmail,
                onChanged: !local.ready || local.busy
                    ? null
                    : local.setShowEmail,
                activeTrackColor: surfaces.accent,
                activeThumbColor: surfaces.onAccent,
              ),
            ),
            if (local.error != null) ...[
              const SizedBox(height: 8),
              Text(local.error!),
            ],
            const SizedBox(height: 20),
          ],
          heading('WORKOUTS'),
          confirmation,
          if (recommendations != null) ...[
            const SizedBox(height: 10),
            recommendationToggle(
              id: 'show-workout-recommendations',
              title: 'Show Workout Recommendations',
              value: recommendations.showWorkouts,
              save: recommendations.setShowWorkouts,
            ),
            const SizedBox(height: 20),
            heading('MEALS'),
            recommendationToggle(
              id: 'show-meal-recommendations',
              title: 'Show Meal Recommendations',
              value: recommendations.showMeals,
              save: recommendations.setShowMeals,
            ),
            if (recommendations.error != null) ...[
              const SizedBox(height: 8),
              Text(recommendations.error!),
              if (!recommendations.ready)
                TextButton(
                  onPressed: recommendations.retryLoading,
                  child: const Text('Retry settings'),
                ),
            ],
          ],
        ],
      );
    }

    final local = widget.personalization;
    final controls = local == null
        ? Builder(builder: settings)
        : ListenableBuilder(
            listenable: local,
            builder: (context, _) => settings(context),
          );
    return widget.embedded
        ? controls
        : ProfileDestinationScaffold(
            title: 'Preferences',
            child: ListView(
              padding: ProfileDestinationViewport.scrollPadding(context),
              children: [controls],
            ),
          );
  }
}
