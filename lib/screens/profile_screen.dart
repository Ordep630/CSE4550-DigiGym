import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../services/digigym_api.dart';
import '../services/workout_start_preference.dart';
import '../services/local_profile_personalization.dart';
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

enum _ProfileDestination {
  details('Profile Details', Icons.person_outline),
  edit('Edit Profile', Icons.edit_outlined),
  preferences('Preferences', Icons.tune_rounded),
  notifications('Notifications', Icons.notifications_none_rounded),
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
  });

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool isLoggingOut = false;
  var _selected = _ProfileDestination.edit;
  var _passwordSubmitting = false;
  var _editRevision = 0;
  LocalProfilePersonalization? _personalization;
  bool _ownsPersonalization = false;

  bool get _profile2Enabled =>
      !kIsWeb &&
      Theme.of(context).platform == TargetPlatform.android &&
      DuoLayout.poseOf(context) == null &&
      !DuoLayout.hasSideNavigation(context) &&
      !DuoLayout.hasExpandedLandscape(context);

  void _localChanged() {
    if (mounted) setState(() {});
  }

  void _releasePersonalization() {
    _personalization?.removeListener(_localChanged);
    if (_ownsPersonalization) _personalization?.dispose();
    _personalization = null;
    _ownsPersonalization = false;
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
    _bindPersonalization();
  }

  @override
  void dispose() {
    _releasePersonalization();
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
      _selected = _ProfileDestination.edit;
      _passwordSubmitting = false;
    }
    _bindPersonalization();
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
    setState(() => _editRevision++);
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Profile updated.')));
  }

  Widget _content(_ProfileDestination destination, {required bool embedded}) {
    final account = _account;
    return switch (destination) {
      _ProfileDestination.details => ProfileDetailsScreen(
        user: widget.user,
        avatarInitials: widget.avatarInitials,
        personalization: _personalization,
        embedded: embedded,
      ),
      _ProfileDestination.edit => EditProfileScreen(
        key: ValueKey((account, _editRevision)),
        user: widget.user,
        api: widget.api,
        onSaved: embedded ? _profileSaved : null,
      ),
      _ProfileDestination.preferences
          when widget.workoutStartPreference != null =>
        WorkoutPreferencesScreen(
          preference: widget.workoutStartPreference!,
          personalization: _personalization,
          embedded: embedded,
        ),
      _ProfileDestination.appearance => AppAppearanceScreen(embedded: embedded),
      _ProfileDestination.support when _profile2Enabled =>
        const GettingStartedScreen(),
      _ProfileDestination.password => ChangePasswordScreen(
        api: widget.api,
        embedded: embedded,
        onSubmittingChanged: embedded
            ? (submitting) {
                if (mounted && _account == account) {
                  setState(() => _passwordSubmitting = submitting);
                }
              }
            : null,
      ),
      _ => ComingSoonScreen(feature: destination.label, embedded: embedded),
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
        DuoLayout.poseOf(context) == null ||
        DigiGymScreenTheme.isLight(context),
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
      _ProfileDestination.notifications,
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
    return DashboardGlassCard(
      key: const ValueKey('profile-settings-menu'),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (embedded) section('ACCOUNT'),
          for (final (index, destination) in settings.indexed) ...[
            if (index > 0) divider,
            if (embedded && index == account.length) section('APP & SECURITY'),
            _menuRow(destination, embedded: embedded, selected: selected),
          ],
        ],
      ),
    );
  }

  Widget _workspace(ThemeData theme) {
    final media = MediaQuery.of(context);
    // Keep the home-indicator clearance in the scroll content so the
    // viewports clip at the display edge instead of at the safe-area line.
    final panePadding = EdgeInsets.only(
      top: 14,
      bottom:
          20 + math.max(media.padding.bottom, media.systemGestureInsets.bottom),
    );
    final selected =
        !_canChangePassword && _selected == _ProfileDestination.password
        ? _ProfileDestination.edit
        : _selected;
    final isEditing = selected == _ProfileDestination.edit;
    Widget detail(_ProfileDestination destination) => SingleChildScrollView(
      key: PageStorageKey(('duo-profile-detail', _account, destination)),
      primary: false,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: panePadding,
      child: DashboardGlassCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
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
            _content(destination, embedded: true),
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: DuoLayout.columnGap,
        children: [
          Expanded(
            flex: 38,
            child: ListView(
              key: PageStorageKey(('duo-profile-navigation', _account)),
              primary: false,
              padding: panePadding,
              children: [
                _identityCard(
                  theme,
                  isLoggingOut || _passwordSubmitting
                      ? null
                      : () =>
                            _open(_ProfileDestination.details, embedded: true),
                ),
                const SizedBox(height: 12),
                _menu(theme, embedded: true, selected: selected),
                const SizedBox(height: 16),
                _logoutCard(theme, embedded: true),
              ],
            ),
          ),
          Expanded(
            flex: 62,
            child: Stack(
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
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = DigiGymScreenTheme.route(context);
    final expanded = DuoLayout.hasExpandedLandscape(context);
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
                ? _workspace(theme)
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
