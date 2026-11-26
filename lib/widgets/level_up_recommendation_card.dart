import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show FlutterSecureKeyValueStorage, KeyValueStorage;

import '../models/user_profile.dart';
import '../models/workout_record_details.dart' show workoutLocalDate;
import '../services/digigym_api.dart';
import '../utils/measurement_units.dart';
import 'workout_glass_card.dart';

/// How many days of completing the recommended workout a user needs at their
/// current level before being offered the next one.
///
/// The target is a goal-based range of weeks, scaled by body weight, and read
/// as a number of days (weeks x 7):
///   * 150 lb or less  -> shortest time in the range
///   * 300 lb or more  -> longest time in the range (this also covers 400 lb+)
///   * in between      -> linear interpolation
abstract final class LevelProgression {
  static const lightWeightPounds = 150.0;
  static const heavyWeightPounds = 300.0;

  static String? nextLevel(String level) => switch (level) {
    'Beginner' => 'Intermediate',
    'Intermediate' => 'Advanced',
    _ => null,
  };

  /// Weeks needed to leave [level] for the next one, before weight scaling.
  /// Null when there is no next level (Advanced) or the goal is unknown.
  static ({int min, int max})? weeksRange({
    required String goal,
    required String level,
  }) {
    if (level != 'Beginner' && level != 'Intermediate') return null;
    final fromBeginner = level == 'Beginner';
    return switch (goal) {
      'Lose Weight' || 'Maintain Weight' =>
        fromBeginner ? (min: 8, max: 12) : (min: 10, max: 14),
      'Build Muscle' || 'Gain Weight' =>
        fromBeginner ? (min: 8, max: 12) : (min: 12, max: 16),
      _ => null,
    };
  }

  /// 0 at or below 150 lb, 1 at or above 300 lb. [kilograms] is the profile's
  /// stored unit. Invalid weights fall back to the shortest time.
  static double weightFactor(double kilograms) {
    if (!kilograms.isFinite || kilograms <= 0) return 0;
    final pounds = kilograms / MeasurementUnits.kilogramsPerPound;
    return ((pounds - lightWeightPounds) /
            (heavyWeightPounds - lightWeightPounds))
        .clamp(0.0, 1.0)
        .toDouble();
  }

  /// Days of completed recommended workouts needed at the current level, or
  /// null when no recommendation applies.
  static int? requiredWorkoutDays(UserProfile user) {
    final range = weeksRange(goal: user.fitnessGoal, level: user.fitnessLevel);
    if (range == null) return null;
    final weeks =
        range.min + (range.max - range.min) * weightFactor(user.weight);
    return (weeks * 7).round();
  }
}

/// The one stored value behind the level-up offer. It is replaced whenever the
/// level changes, whether in preferences or through the offer itself.
class LevelProgressRecord {
  final String level;

  /// Unique days the recommended workout was marked complete at [level].
  final int count;

  /// Local calendar day (yyyy-mm-dd) of the last counted completion.
  final String? lastDay;

  /// "Don't show again": hidden until the level changes.
  final bool hidden;

  const LevelProgressRecord({
    required this.level,
    required this.count,
    this.lastDay,
    this.hidden = false,
  });

  const LevelProgressRecord.fresh(this.level)
    : count = 0,
      lastDay = null,
      hidden = false;

  LevelProgressRecord copyWith({int? count, String? lastDay, bool? hidden}) =>
      LevelProgressRecord(
        level: level,
        count: count ?? this.count,
        lastDay: lastDay ?? this.lastDay,
        hidden: hidden ?? this.hidden,
      );

  Map<String, Object?> toJson() => {
    'level': level,
    'count': count,
    'lastDay': lastDay,
    'hidden': hidden,
  };

  static LevelProgressRecord? fromJson(Object? value) {
    if (value is! Map) return null;
    final level = value['level'];
    final count = value['count'];
    final lastDay = value['lastDay'];
    final hidden = value['hidden'];
    if (level is! String || count is! int || count < 0) return null;
    return LevelProgressRecord(
      level: level,
      count: count,
      lastDay: lastDay is String ? lastDay : null,
      hidden: hidden == true,
    );
  }
}

/// Owns the level-up counter for one account. Data stays on the device, so
/// nothing needs a network connection. If storage fails the offer simply never
/// appears; nothing else in the app is affected.
class LevelProgressController extends ChangeNotifier {
  final String accountKey;
  final KeyValueStorage? storage;

  LevelProgressController({required this.accountKey, this.storage});

  String get _key => 'digigym.level.progress.v2.$accountKey';

  Future<void>? _initialization;
  Future<void> _writes = Future.value();
  LevelProgressRecord? _record;
  bool _dismissedThisSession = false;
  bool _disposed = false;

  LevelProgressRecord? get record => _record;

  /// Loads the saved record. A missing record, or one saved for a different
  /// level (the level was changed while the app was closed), starts fresh.
  Future<void> initialize(String level) => _initialization ??= _load(level);

  Future<void> _load(String level) async {
    LevelProgressRecord? saved;
    try {
      final store = storage ?? FlutterSecureKeyValueStorage(null);
      final raw = await store.get(_key);
      if (raw != null) {
        try {
          saved = LevelProgressRecord.fromJson(jsonDecode(raw));
        } on FormatException {
          saved = null;
        }
      }
    } catch (_) {
      return; // Storage unavailable: stay hidden and keep everything else.
    }
    if (_disposed) return;
    if (saved != null && saved.level == level) {
      _record = saved;
    } else {
      _record = LevelProgressRecord.fresh(level);
      await _persist();
    }
    _notify();
  }

  /// The user's level changed (preferences). Starts a new count for it.
  Future<void> syncLevel(String level) async {
    await _initialization;
    final record = _record;
    if (record == null || record.level == level) return;
    await resetForLevel(level);
  }

  /// Clears the count, the "don't show again" choice and any dismissal.
  Future<void> resetForLevel(String level) async {
    _record = LevelProgressRecord.fresh(level);
    _dismissedThisSession = false;
    _notify();
    await _persist();
  }

  /// Called when the recommended workout is marked complete. Adds at most one
  /// per calendar day.
  Future<void> recordCompletion(DateTime completedAt) async {
    await _initialization;
    final record = _record;
    if (record == null || record.hidden) return;
    final day = _dayKey(completedAt);
    if (record.lastDay == day) return;
    _record = record.copyWith(count: record.count + 1, lastDay: day);
    _notify();
    await _persist();
  }

  /// "Dismiss": hidden until the next login session. Nothing is stored.
  void dismissForSession() {
    _dismissedThisSession = true;
    _notify();
  }

  /// "Don't show again": hidden until the level changes.
  Future<void> hideUntilLevelChanges() async {
    final record = _record;
    if (record == null) return;
    _record = record.copyWith(hidden: true);
    _notify();
    await _persist();
  }

  bool isDue(UserProfile user) {
    final record = _record;
    if (record == null ||
        record.hidden ||
        _dismissedThisSession ||
        record.level != user.fitnessLevel) {
      return false;
    }
    final required = LevelProgression.requiredWorkoutDays(user);
    return required != null && record.count >= required;
  }

  static String _dayKey(DateTime time) {
    final day = workoutLocalDate(time);
    String two(int value) => value.toString().padLeft(2, '0');
    return '${day.year.toString().padLeft(4, '0')}-${two(day.month)}-${two(day.day)}';
  }

  Future<void> _persist() {
    final record = _record;
    if (record == null) return Future.value();
    final writing = _writes.then((_) async {
      try {
        final store = storage ?? FlutterSecureKeyValueStorage(null);
        await store.set(_key, jsonEncode(record.toJson()));
      } catch (_) {
        // Best effort: a failed write only loses progress after a restart.
      }
    });
    _writes = writing;
    return writing;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// A small card for the Workout page. It stays hidden until the user has
/// completed the recommended workout on enough days at their current level.
/// "Level up" saves the next level, so the recommended plan updates.
class LevelUpRecommendationCard extends StatefulWidget {
  final UserProfile user;
  final DigiGymApi api;
  final LevelProgressController controller;
  final ValueChanged<UserProfile>? onUpdateProfile;

  const LevelUpRecommendationCard({
    super.key,
    required this.user,
    required this.controller,
    this.api = digiGymApi,
    this.onUpdateProfile,
  });

  @override
  State<LevelUpRecommendationCard> createState() =>
      _LevelUpRecommendationCardState();
}

class _LevelUpRecommendationCardState extends State<LevelUpRecommendationCard> {
  bool _busy = false;

  Future<void> _levelUp() async {
    final user = widget.user;
    final next = LevelProgression.nextLevel(user.fitnessLevel);
    if (next == null || _busy) return;
    setState(() => _busy = true);
    try {
      var updated = UserProfile(
        accountId: user.accountId,
        name: user.name,
        email: user.email,
        age: user.age,
        height: user.height,
        weight: user.weight,
        fitnessLevel: next,
        fitnessGoal: user.fitnessGoal,
        workoutTime: user.workoutTime,
        dietaryPreference: user.dietaryPreference,
        bodyType: user.bodyType,
        isDemo: user.isDemo,
      );
      // The demo account is intentionally local-only.
      if (!user.isDemo) updated = await widget.api.updateProfile(updated);
      await widget.controller.resetForLevel(updated.fitnessLevel);
      if (!mounted) return;
      setState(() => _busy = false);
      widget.onUpdateProfile?.call(updated);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('Moved up to ${updated.fitnessLevel}.')),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Could not update your level. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final user = widget.user;
        final next = LevelProgression.nextLevel(user.fitnessLevel);
        if (next == null || !widget.controller.isDue(user)) {
          return const SizedBox.shrink();
        }
        final theme = Theme.of(context);
        return WorkoutGlassCard(
          key: const ValueKey('level-up-card'),
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.trending_up_rounded,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Ready for a level up?',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'You have been at this level for quite some time and you may '
                'be ready for a level up. Moving up to $next adds more '
                'challenging workouts.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  alignment: WrapAlignment.end,
                  children: [
                    TextButton(
                      key: const ValueKey('level-up-hide'),
                      onPressed: _busy
                          ? null
                          : () => unawaited(
                              widget.controller.hideUntilLevelChanges(),
                            ),
                      child: const Text("Don't show again"),
                    ),
                    TextButton(
                      key: const ValueKey('level-up-dismiss'),
                      onPressed: _busy
                          ? null
                          : widget.controller.dismissForSession,
                      child: const Text('Dismiss'),
                    ),
                    FilledButton(
                      key: const ValueKey('level-up-accept'),
                      onPressed: _busy ? null : _levelUp,
                      child: Text(_busy ? 'Updating…' : 'Level up'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
