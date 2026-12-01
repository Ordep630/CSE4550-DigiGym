import '../config/platform_features.dart';
import '../services/recommendation_preferences.dart';

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../services/digigym_api.dart';
import '../services/workout_start_preference.dart';
import '../services/local_profile_personalization.dart';
import '../services/nutrition_goal_preferences.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../theme/digigym_screen_theme.dart';
import '../widgets/dashboard_glass_card.dart';
import '../widgets/digigym_dialog.dart';
import '../widgets/profile_components.dart';
import '../widgets/demo_reset_card.dart';
import '../widgets/workout_app_bar.dart';
import '../widgets/duo_layout.dart';
import 'app_appearance_screen.dart';
import 'change_password_screen.dart';
import 'coming_soon_screen.dart';
import 'profile_details_screen.dart';
import 'edit_profile_screen.dart';
import 'workout_preferences_screen.dart';
import 'getting_started_screen.dart';
import 'nutrition_goals_screen.dart';

enum _ProfileDestination {
  details('Profile Details', Icons.person_outline),
  edit('Edit Profile', Icons.edit_outlined),
  preferences('Preferences', Icons.tune_rounded),
  notifications('Notifications', Icons.notifications_none_rounded),
  nutritionGoals('Nutrition Goals', Icons.track_changes_rounded),
  appearance('App Appearance', Icons.dark_mode_outlined),
  password('Change Password', Icons.lock_outline_rounded),
  support('Help & Support', Icons.help_outline_rounded);

  const _ProfileDestination(this.label, this.icon);

  final String label;
  final IconData icon;
}

class ProfilePage extends StatefulWidget {
  final Future<void> Function()? onResetDemo;
  final bool demoResetting;
  final String? avatarInitials;
  final UserProfile user;
  final Future<void> Function() onLogout;
  final Function(UserProfile) onUpdateProfile;
  final DigiGymApi api;
  final WorkoutStartPreference? workoutStartPreference;
  final LocalProfilePersonalization? personalization;
  final NutritionGoalPreferences? nutritionGoalPreferences;
  final ValueChanged<bool>? onCompactDetailChanged;

  const ProfilePage({
    super.key,
    this.avatarInitials,
    this.onResetDemo,
    this.demoResetting = false,
    required this.user,
    required this.onLogout,
    required this.onUpdateProfile,
    this.api = digiGymApi,
    this.workoutStartPreference,
    this.personalization,
    this.nutritionGoalPreferences,
    this.onCompactDetailChanged,
  });

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool isLoggingOut = false;
  var _selected = _ProfileDestination.edit;
  bool _destinationInitialized = false;
  _ProfileDestination get _defaultDestination =>
      (Theme.of(context).platform == TargetPlatform.iOS ||
          DigiGymFeatures.androidPresentation(context))
      ? _ProfileDestination.details
      : _ProfileDestination.edit;
  var _passwordSubmitting = false;
  var _editRevision = 0;
  LocalProfilePersonalization? _personalization;
  bool _ownsPersonalization = false;
  NutritionGoalPreferences? _nutritionGoals;
  bool _ownsNutritionGoals = false;
  // Only an explicit menu/card action opens a compact destination. The wide
  // default Details preview is presentation, not a navigation selection.
  bool _duoDetailOpen = false;
  _ProfileDestination get _duoDestination =>
      _duoDetailOpen ? _selected : _defaultDestination;
  bool? _duoWasWide;
  bool _duoEdited = false;
  final _duoContentKeys = <_ProfileDestination, GlobalKey>{};
  final _duoScrolls = <_ProfileDestination, ScrollController>{};
  final _duoCompactScrolls = <_ProfileDestination, ScrollController>{};
  LocalHistoryEntry? _duoHistory;
  bool _removingDuoHistory = false;
  bool _duoPresentationScheduled = false;
  bool _duoCompactPresentation = false;
  bool? _reportedCompactPresentation;

  bool get _isDuo => DigiGymFeatures.currentWorkflows(context);

  // Posture changes update presentation, not the route stack or destination.
  // One local back entry gives the compact page normal Back behavior. It is
  // removed without closing the detail when the master/detail layout returns.
  void _syncDuoPresentation(bool compactDetail) {
    _duoCompactPresentation = compactDetail;
    if (_duoPresentationScheduled) return;
    _duoPresentationScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _duoPresentationScheduled = false;
      if (!mounted) return;
      if (_duoCompactPresentation && _duoHistory == null) {
        final route = ModalRoute.of(context);
        if (route != null) {
          _duoHistory = LocalHistoryEntry(
            onRemove: () {
              _duoHistory = null;
              if (!_removingDuoHistory && mounted) {
                FocusScope.of(context).unfocus();
                setState(() => _duoDetailOpen = false);
              }
            },
          );
          route.addLocalHistoryEntry(_duoHistory!);
        }
      } else if (!_duoCompactPresentation) {
        _removeDuoHistory();
      }
      if (_reportedCompactPresentation != _duoCompactPresentation) {
        _reportedCompactPresentation = _duoCompactPresentation;
        widget.onCompactDetailChanged?.call(_duoCompactPresentation);
      }
    });
  }

  void _removeDuoHistory() {
    _removingDuoHistory = true;
    _duoHistory?.remove();
    _duoHistory = null;
    _removingDuoHistory = false;
  }

  bool get _profile2Enabled =>
      !kIsWeb &&
      (Theme.of(context).platform == TargetPlatform.android ||
          (Theme.of(context).platform == TargetPlatform.iOS &&
              !widget.user.isDemo));

  void _localChanged() {
    if (mounted) setState(() {});
  }

  void _releasePersonalization() {
    _personalization?.removeListener(_localChanged);
    if (_ownsPersonalization) _personalization?.dispose();
    _personalization = null;
    _ownsPersonalization = false;
  }

  void _releaseNutritionGoals() {
    if (_ownsNutritionGoals) _nutritionGoals?.dispose();
    _nutritionGoals = null;
    _ownsNutritionGoals = false;
  }

  void _bindNutritionGoals() {
    final id = widget.user.accountId;
    final injected = widget.nutritionGoalPreferences;
    if (widget.user.isDemo ||
        !NutritionGoalPreferences.isAccountId(id) ||
        widget.api.authenticatedAccountId != id ||
        (injected != null && injected.accountId != id)) {
      _releaseNutritionGoals();
      return;
    }
    if (_nutritionGoals?.accountId == id &&
        (injected == null || identical(injected, _nutritionGoals))) {
      return;
    }
    _releaseNutritionGoals();
    _nutritionGoals = injected ?? NutritionGoalPreferences(accountId: id!);
    _ownsNutritionGoals = injected == null;
    unawaited(_nutritionGoals!.initialize());
  }

  void _bindPersonalization() {
    final id = widget.user.accountId?.trim();
    final injected = widget.personalization;
    if (!_profile2Enabled ||
        id == null ||
        id.isEmpty ||
        (injected != null && injected.accountId != id)) {
      _releasePersonalization();
      return;
    }
    if (_personalization?.accountId == id &&
        (injected == null || identical(injected, _personalization))) {
      return;
    }
    _releasePersonalization();
    _personalization = injected ?? LocalProfilePersonalization(accountId: id);
    _ownsPersonalization = injected == null;
    _personalization!.addListener(_localChanged);
    unawaited(_personalization!.initialize());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_destinationInitialized) {
      _selected = _defaultDestination;
      _destinationInitialized = true;
    }
    _bindPersonalization();
    _bindNutritionGoals();
  }

  @override
  void dispose() {
    _removeDuoHistory();
    for (final scroll in [
      ..._duoScrolls.values,
      ..._duoCompactScrolls.values,
    ]) {
      scroll.dispose();
    }
    _releasePersonalization();
    _releaseNutritionGoals();
    super.dispose();
  }

  String get _account => widget.user.accountId ?? widget.user.email;

  bool get _canChangePassword =>
      widget.user.accountId != null &&
      !widget.user.isDemo &&
      widget.api.authenticatedAccountId == widget.user.accountId;

  @override
  void didUpdateWidget(ProfilePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.user.accountId ?? oldWidget.user.email) != _account) {
      _selected = _defaultDestination;
      _passwordSubmitting = false;
      _duoDetailOpen = false;
      _duoWasWide = null;
      _duoEdited = false;
      _duoContentKeys.clear();
    }
    _bindPersonalization();
    _bindNutritionGoals();
  }

  Future<void> editProfile(BuildContext context) async {
    final updatedUser = await Navigator.push<UserProfile>(
      context,
      MaterialPageRoute(
        builder: (_) => EditProfileScreen(user: widget.user, api: widget.api),
      ),
    );

    if (updatedUser != null) {
      widget.onUpdateProfile(updatedUser);
    }
  }

  Future<void> logout() async {
    final light = DigiGymScreenTheme.isLight(context);
    final destructive = light
        ? Theme.of(context).colorScheme.error
        : DigiGymDarkColors.destructive;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => DigiGymDialog(
        title: 'Log Out',
        translucentSurface: light,
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
            },
            child: const Text('Cancel'),
          ),

          TextButton(
            key: const ValueKey('confirm-logout'),
            style: TextButton.styleFrom(foregroundColor: destructive),
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            child: Text(
              'Log Out',
              style: TextStyle(
                shadows: light
                    ? null
                    : [
                        Shadow(
                          color: DigiGymDarkColors.destructive.withValues(
                            alpha: .45,
                          ),
                          blurRadius: 6,
                        ),
                        Shadow(
                          color: DigiGymDarkColors.destructive.withValues(
                            alpha: .18,
                          ),
                          blurRadius: 12,
                        ),
                      ],
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      isLoggingOut = true;
    });

    try {
      await widget.onLogout();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to log out. Check your connection and retry.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isLoggingOut = false;
        });
      }
    }
  }

  bool _isComingSoon(_ProfileDestination destination) =>
      destination == _ProfileDestination.notifications ||
      (destination == _ProfileDestination.support && !_profile2Enabled) ||
      (destination == _ProfileDestination.preferences &&
          widget.workoutStartPreference == null);

  void _profileSaved(UserProfile user) {
    widget.onUpdateProfile(user);
    setState(() {
      _editRevision++;
      _duoContentKeys.remove(_ProfileDestination.edit);
      if (_duoWasWide == false) _duoDetailOpen = false;
    });
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Profile updated.')));
  }

  Widget _content(
    _ProfileDestination destination, {
    required bool embedded,
    Key? contentKey,
    bool coordinated = false,
  }) {
    final account = _account;
    return switch (destination) {
      _ProfileDestination.details => ProfileDetailsScreen(
        key: contentKey,
        user: widget.user,
        avatarInitials: widget.avatarInitials,
        personalization: _personalization,
        nutritionGoals: _nutritionGoals,
        embedded: embedded,
      ),
      _ProfileDestination.edit => EditProfileScreen(
        key: contentKey ?? ValueKey((account, _editRevision)),
        user: widget.user,
        api: widget.api,
        onSaved: embedded || coordinated ? _profileSaved : null,
        embedded: coordinated ? embedded : null,
      ),
      _ProfileDestination.preferences
          when widget.workoutStartPreference != null =>
        WorkoutPreferencesScreen(
          key: contentKey,
          preference: widget.workoutStartPreference!,
          recommendations: RecommendationPreferencesScope.maybeOf(context),
          personalization: _personalization,
          embedded: embedded,
        ),
      _ProfileDestination.appearance => AppAppearanceScreen(
        key: contentKey,
        embedded: embedded,
      ),
      _ProfileDestination.nutritionGoals => NutritionGoalsScreen(
        key: contentKey ?? ValueKey(('nutrition-goals', account)),
        user: widget.user,
        preference: _nutritionGoals,
        embedded: embedded,
      ),
      _ProfileDestination.support when _profile2Enabled => GettingStartedScreen(
        key: contentKey,
        embedded: coordinated && embedded,
      ),
      _ProfileDestination.password => ChangePasswordScreen(
        key: contentKey,
        api: widget.api,
        embedded: embedded,
        onSubmittingChanged: embedded || coordinated
            ? (submitting) {
                if (mounted && _account == account) {
                  setState(() => _passwordSubmitting = submitting);
                }
              }
            : null,
      ),
      _ => ComingSoonScreen(
        key: contentKey,
        feature: destination.label,
        embedded: embedded,
      ),
    };
  }

  Widget _avatar() {
    final image = _personalization?.avatarBytes;
    return ProfileAvatar(
      name: widget.user.name,
      size: 74,
      initials: widget.avatarInitials,
      image: image == null ? null : MemoryImage(image),
    );
  }

  void _open(_ProfileDestination destination, {required bool embedded}) {
    if (_isDuo) {
      if (_passwordSubmitting) return;
      FocusScope.of(context).unfocus();
      setState(() {
        _selected = destination;
        _duoDetailOpen = true;
        if (destination == _ProfileDestination.edit) _duoEdited = true;
      });
      return;
    }
    if (embedded) {
      if (_passwordSubmitting || _selected == destination) return;
      FocusScope.of(context).unfocus();
      setState(() => _selected = destination);
      return;
    }
    if (destination == _ProfileDestination.edit) {
      editProfile(context);
      return;
    }
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        settings: _isComingSoon(destination)
            ? RouteSettings(name: '/profile/${destination.label.toLowerCase()}')
            : null,
        builder: (_) => _content(destination, embedded: false),
      ),
    );
  }

  Widget _identityCard(
    ThemeData theme,
    VoidCallback? onDetails,
  ) => ProfileUpperLighting(
    // The tab shell already supplies Workout's shared page backdrop. This
    // broad card shadow was tinting the surrounding Duo page green.
    enabled:
        !DigiGymFeatures.androidPresentation(context) &&
        (DuoLayout.poseOf(context) == null ||
            DigiGymScreenTheme.isLight(context)),
    child: DashboardGlassCard(
      key: const ValueKey('profile-user-card'),
      padding: EdgeInsets.zero,
      child: ProfileGlassLighting(
        child: Semantics(
          button: true,
          enabled: !isLoggingOut,
          onTap: onDetails,
          label: _profile2Enabled
              ? 'View profile details'
              : 'View profile details for ${widget.user.name}, ${widget.user.email}',
          excludeSemantics: !_profile2Enabled,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              excludeFromSemantics: true,
              onTap: onDetails,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 21,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final identity = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.user.name,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (!_profile2Enabled ||
                            _personalization == null ||
                            (_personalization!.ready &&
                                _personalization!.showEmail)) ...[
                          const SizedBox(height: 4),
                          Text(
                            widget.user.email,
                            style: TextStyle(
                              fontSize: 13,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                        if (_profile2Enabled &&
                            widget.user.isDemo &&
                            (widget.user.fitnessGoal.trim().isNotEmpty ||
                                widget.user.fitnessLevel
                                    .trim()
                                    .isNotEmpty)) ...[
                          const SizedBox(height: 8),
                          if (widget.user.fitnessGoal.trim().isNotEmpty)
                            Text(
                              'Fitness Goal: ${widget.user.fitnessGoal}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          if (widget.user.fitnessLevel.trim().isNotEmpty)
                            Text(
                              'Experience: ${widget.user.fitnessLevel}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ],
                    );
                    final chevron = Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: theme.colorScheme.onSurfaceVariant,
                    );
                    // Give account text the full width at accessible
                    // scales instead of squeezing it beside an avatar.
                    if (MediaQuery.textScalerOf(context).scale(19) > 28 &&
                        constraints.maxWidth < 400) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(children: [_avatar(), Spacer(), chevron]),
                          const SizedBox(height: 12),
                          identity,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        _avatar(),
                        const SizedBox(width: 16),
                        Expanded(child: identity),
                        const SizedBox(width: 8),
                        chevron,
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _menuRow(
    _ProfileDestination destination, {
    required bool embedded,
    _ProfileDestination? selected,
  }) => ProfileMenuRow(
    key: ValueKey(
      destination == _ProfileDestination.password
          ? 'profile-change-password'
          : destination == _ProfileDestination.nutritionGoals
          ? 'profile-menu-nutrition-goals'
          : 'profile-menu-${destination.name}',
    ),
    label: destination.label,
    icon: destination.icon,
    compact: embedded,
    selected: embedded ? destination == selected : null,
    onTap: isLoggingOut || (embedded && _passwordSubmitting)
        ? null
        : () => _open(destination, embedded: embedded),
  );

  Widget _logoutCard(ThemeData theme, {bool embedded = false}) {
    final reset = widget.onResetDemo;
    final light = theme.brightness == Brightness.light;
    final card = DashboardGlassCard(
      padding: EdgeInsets.zero,
      child: ProfileMenuRow(
        key: const ValueKey('profile-logout'),
        label: 'Log Out',
        icon: Icons.logout_rounded,
        color: light ? theme.colorScheme.error : DigiGymDarkColors.destructive,
        glow: !light,
        compact: embedded,
        loading: isLoggingOut,
        onTap: isLoggingOut || (embedded && _passwordSubmitting)
            ? null
            : logout,
      ),
    );
    if (reset == null) return card;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DemoResetCard(
          onReset: reset,
          compact: embedded,
          resetting: widget.demoResetting,
        ),
        const SizedBox(height: 12),
        card,
      ],
    );
  }

  Widget _menu(
    ThemeData theme, {
    bool embedded = false,
    _ProfileDestination? selected,
  }) {
    const account = [
      _ProfileDestination.edit,
      _ProfileDestination.preferences,
      _ProfileDestination.nutritionGoals,
    ];
    final app = [
      _ProfileDestination.appearance,
      if (_canChangePassword) _ProfileDestination.password,
      _ProfileDestination.support,
    ];
    const divider = Divider(height: 1, indent: 16, endIndent: 16);
    Widget section(String label) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Semantics(
        header: true,
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            letterSpacing: 1.1,
          ),
        ),
      ),
    );
    final settings = [...account, ...app];
    final showSections =
        embedded || (_isDuo && DigiGymFeatures.compactPresentation(context));
    return DashboardGlassCard(
      key: const ValueKey('profile-settings-menu'),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showSections) section('ACCOUNT'),
          for (final (index, destination) in settings.indexed) ...[
            if (index > 0) divider,
            if (showSections && index == account.length)
              section('APP & SECURITY'),
            _menuRow(destination, embedded: embedded, selected: selected),
          ],
        ],
      ),
    );
  }

  Widget _workspace(ThemeData theme, {Widget? coordinatedDetail}) {
    final media = MediaQuery.of(context);
    // Keep the home-indicator clearance in the scroll content so the
    // viewports clip at the display edge instead of at the safe-area line.
    final panePadding = EdgeInsets.only(
      top: 14,
      bottom:
          20 + math.max(media.padding.bottom, media.systemGestureInsets.bottom),
    );
    final destination = _isDuo ? _duoDestination : _selected;
    final selected =
        !_canChangePassword && destination == _ProfileDestination.password
        ? _ProfileDestination.edit
        : destination;
    final isEditing = selected == _ProfileDestination.edit;
    Widget detail(_ProfileDestination destination) => SingleChildScrollView(
      key: PageStorageKey(('duo-profile-detail', _account, destination)),
      primary: false,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: panePadding,
      child: _ProfileDetailSurface(
        plain:
            Theme.of(context).platform == TargetPlatform.iOS &&
            destination == _ProfileDestination.details,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!(Theme.of(context).platform == TargetPlatform.iOS &&
                destination == _ProfileDestination.details)) ...[
              Semantics(
                header: true,
                child: Text(
                  destination.label,
                  key: const ValueKey('duo-profile-detail-heading'),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            _content(destination, embedded: true),
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: DuoColumns(
        firstMin: 280,
        secondMin: 360,
        firstFraction: .38,
        fillHeight: true,
        first: ListView(
          key: PageStorageKey(('duo-profile-navigation', _account)),
          primary: false,
          padding: panePadding,
          children: [
            _identityCard(
              theme,
              isLoggingOut || _passwordSubmitting
                  ? null
                  : () => _open(_ProfileDestination.details, embedded: true),
            ),
            const SizedBox(height: 12),
            if (_profile2Enabled && !widget.user.isDemo) ...[
              Text(
                'Settings',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
            ],
            _menu(theme, embedded: true, selected: selected),
            const SizedBox(height: 16),
            _logoutCard(theme, embedded: true),
          ],
        ),
        second:
            coordinatedDetail ??
            Stack(
              key: const ValueKey('duo-profile-detail'),
              fit: StackFit.expand,
              children: [
                // Keep a profile draft while browsing settings. The password
                // form is mounted only when it is the selected detail.
                Offstage(
                  offstage: !isEditing,
                  child: ExcludeFocus(
                    excluding: !isEditing,
                    child: detail(_ProfileDestination.edit),
                  ),
                ),
                if (!isEditing) detail(selected),
              ],
            ),
      ),
    );
  }

  Widget _duoPane(_ProfileDestination destination, {required bool wide}) {
    final content = _content(
      destination,
      embedded: wide,
      coordinated: true,
      contentKey: _duoContentKeys.putIfAbsent(destination, () => GlobalKey()),
    );
    if (!wide) {
      return ProfileDestinationViewport(
        inheritBackground: DigiGymFeatures.compactPresentation(context),
        // A retained offstage Edit form must not attach to the visible page's
        // primary controller. Keyboard scrolling targets just this destination.
        child: PrimaryScrollController(
          controller: _duoCompactScrolls.putIfAbsent(
            destination,
            () => ScrollController(),
          ),
          child: content,
        ),
      );
    }
    final media = MediaQuery.of(context);
    final theme = Theme.of(context);
    return SingleChildScrollView(
      key: PageStorageKey(('duo-profile-detail', _account, destination)),
      controller: _duoScrolls.putIfAbsent(
        destination,
        () => ScrollController(),
      ),
      primary: false,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(
        top: 14,
        bottom:
            20 +
            math.max(media.padding.bottom, media.systemGestureInsets.bottom),
      ),
      child: _ProfileDetailSurface(
        plain: destination == _ProfileDestination.details,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (destination != _ProfileDestination.details) ...[
              Semantics(
                header: true,
                child: Text(
                  destination.label,
                  key: const ValueKey('duo-profile-detail-heading'),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            content,
          ],
        ),
      ),
    );
  }

  Widget _duoDetailStack({required bool wide}) {
    final selected =
        !_canChangePassword && _duoDestination == _ProfileDestination.password
        ? _ProfileDestination.edit
        : _duoDestination;
    final visible = wide || _duoDetailOpen;
    return Stack(
      key: const ValueKey('duo-profile-detail'),
      fit: StackFit.expand,
      children: [
        if (_duoEdited || (visible && selected == _ProfileDestination.edit))
          Offstage(
            offstage: !visible || selected != _ProfileDestination.edit,
            child: ExcludeFocus(
              excluding: !visible || selected != _ProfileDestination.edit,
              child: _duoPane(_ProfileDestination.edit, wide: wide),
            ),
          ),
        if (visible && selected != _ProfileDestination.edit)
          _duoPane(selected, wide: wide),
      ],
    );
  }

  Widget _duoBuild(BuildContext context) => Theme(
    data: DigiGymScreenTheme.route(context),
    child: LayoutBuilder(
      builder: (context, constraints) {
        // A stale native posture can arrive one frame before its matching size.
        // Only use bounded column viewports when the actual width supports them.
        final wide =
            DuoLayout.hasExpandedLandscape(context) &&
            DuoLayout.columns(
                  context,
                  constraints.maxWidth - 40,
                  firstMin: 280,
                  secondMin: 360,
                  firstFraction: .38,
                  allowLargeText: true,
                ) !=
                null;
        _duoWasWide = wide;
        final compactDetail = !wide && _duoDetailOpen;
        _syncDuoPresentation(compactDetail);
        return PopScope(
          canPop: !_passwordSubmitting,
          child: wide
              ? _legacyBuild(
                  context,
                  expandedOverride: true,
                  coordinatedDetail: _duoDetailStack(wide: true),
                )
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    if (!compactDetail)
                      _legacyBuild(context, expandedOverride: false),
                    _duoDetailStack(wide: false),
                  ],
                ),
        );
      },
    ),
  );

  @override
  Widget build(BuildContext context) =>
      _isDuo ? _duoBuild(context) : _legacyBuild(context);

  Widget _legacyBuild(
    BuildContext context, {
    bool? expandedOverride,
    Widget? coordinatedDetail,
  }) {
    final theme = DigiGymScreenTheme.route(context);
    final expanded =
        expandedOverride ?? DuoLayout.hasExpandedLandscape(context);
    return Theme(
      data: theme,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: workoutAppBar(
          context,
          title: 'Profile',
          large: true,
          lowerOnExpandedDuo: true,
          centerTitle:
              expanded ||
                  DuoLayout.hasSideNavigation(context) ||
                  DuoLayout.usesCompactTitles(context)
              ? false
              : null,
          theme: theme,
        ),
        body: SizedBox.expand(
          child: SafeArea(
            top: false,
            bottom: false,
            child: expanded
                ? _workspace(theme, coordinatedDetail: coordinatedDetail)
                : SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      20,
                      20,
                      20 + MediaQuery.paddingOf(context).bottom,
                    ),
                    child: DuoColumns(
                      firstMin: 320,
                      secondMin: 320,
                      stackedGap: 24,
                      first: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _identityCard(
                            theme,
                            isLoggingOut
                                ? null
                                : () => _open(
                                    _ProfileDestination.details,
                                    embedded: false,
                                  ),
                          ),
                        ],
                      ),
                      second: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_profile2Enabled && !widget.user.isDemo) ...[
                            Semantics(
                              header: true,
                              child: Text(
                                'Settings',
                                key: const ValueKey('profile-settings-heading'),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          _menu(theme),
                          const SizedBox(height: 16),
                          _logoutCard(theme),
                        ],
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _ProfileDetailSurface extends StatelessWidget {
  final bool plain;
  final Widget child;
  const _ProfileDetailSurface({required this.plain, required this.child});
  @override
  Widget build(BuildContext context) => plain
      ? Padding(padding: const EdgeInsets.all(20), child: child)
      : DashboardGlassCard(padding: const EdgeInsets.all(20), child: child);
}
