import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../screens/home_screen.dart';
import '../screens/login_screen.dart';
import '../models/user_profile.dart';
import '../theme/appearance_controller.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../widgets/duo_layout.dart';
import 'demo_environment.dart';
import 'demo_credentials.dart';
import 'demo_seed.dart';

/// Uses the existing five-tab shell. Ownership of [environment] transfers to
/// this root; Home retains ownership of its existing child controllers.
class DemoApp extends StatefulWidget {
  final DemoEnvironment environment;
  final DeviceLayoutProfile deviceProfile;
  final DuoNavigationRegions? navigationRegions;
  final Duration Function()? workoutMonotonicNow;

  const DemoApp({
    super.key,
    required this.environment,
    this.deviceProfile = DeviceLayoutProfile.standard,
    this.navigationRegions,
    this.workoutMonotonicNow,
  });

  @override
  State<DemoApp> createState() => _DemoAppState();
}

class _DemoAppState extends State<DemoApp> with WidgetsBindingObserver {
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  var _navigator = GlobalKey<NavigatorState>();
  StreamSubscription<DuoNavigationRegions?>? _navigationSubscription;
  DuoNavigationRegions? _navigationRegions;
  bool _signedIn = false;
  bool _homeCreated = false;

  Future<UserProfile> _authenticate(String email, String password) async {
    if (!DemoCredentials.accepts(email, password)) {
      throw StateError('Incorrect credentials.');
    }
    return widget.environment.profile;
  }

  void _enter(UserProfile _) {
    FocusManager.instance.primaryFocus?.unfocus();
    _messenger.currentState?.clearSnackBars();
    setState(() {
      _homeCreated = true;
      _signedIn = true;
    });
  }

  Future<void> _logout() async {
    FocusManager.instance.primaryFocus?.unfocus();
    _navigator.currentState?.popUntil((route) => route.isFirst);
    _messenger.currentState?.clearSnackBars();
    setState(() => _signedIn = false);
  }

  void _unavailable(String action) {
    _messenger.currentState
      ?..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('$action is unavailable offline.')),
      );
  }

  bool get _ownsNativeRegions =>
      widget.navigationRegions == null &&
      widget.deviceProfile == DeviceLayoutProfile.iPhoneDuo &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.iOS;

  void _observeNavigation() {
    if (!_ownsNativeRegions) return;
    // Keep one native EventChannel subscription across reset generations.
    // Disposing the old Home after mounting the new Home must not cancel the
    // replacement listener on the same platform channel.
    _navigationSubscription = DuoNavigationRegions.observe().listen(
      (regions) {
        if (mounted) setState(() => _navigationRegions = regions);
      },
      onError: (Object _) {
        if (mounted) setState(() => _navigationRegions = null);
      },
    );
  }

  Future<void> _resetDemo(DemoEnvironment environment, int generation) async {
    if (!mounted ||
        widget.environment != environment ||
        !environment.isCurrent(generation)) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    _navigator.currentState?.popUntil((route) => route.isFirst);
    _messenger.currentState?.clearSnackBars();
    final completion = environment.reset();
    // A new navigator also clears its route PageStorage. Otherwise the new
    // run could restore an old Workout subtab or scroll offset by account ID.
    setState(() => _navigator = GlobalKey<NavigatorState>());
    await completion;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _observeNavigation();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.environment.appearance.retryPersistence();
    }
  }

  @override
  void didUpdateWidget(DemoApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.deviceProfile != oldWidget.deviceProfile ||
        (widget.navigationRegions == null) !=
            (oldWidget.navigationRegions == null)) {
      unawaited(_navigationSubscription?.cancel());
      _navigationSubscription = null;
      _navigationRegions = null;
      _observeNavigation();
    }
    if (oldWidget.environment != widget.environment) {
      oldWidget.environment.dispose();
      _navigator = GlobalKey<NavigatorState>();
      _signedIn = false;
      _homeCreated = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_navigationSubscription?.cancel());
    widget.environment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final environment = widget.environment;
    final appearance = environment.appearance;
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
      scaffoldBackgroundColor: const Color(0xFFF5F7F5),
    );
    return ListenableBuilder(
      listenable: Listenable.merge([environment, appearance]),
      builder: (context, _) {
        final generation = environment.generation;
        return AppearanceScope(
          controller: appearance,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'DigiGym',
            scaffoldMessengerKey: _messenger,
            navigatorKey: _navigator,
            theme: DigiGymDashboardTheme.light(base),
            darkTheme: DigiGymDashboardTheme.dark(base),
            themeMode: appearance.mode,
            // Keep the navigator mounted across local logout. Hidden content
            // cannot paint, receive touches/focus, or expose semantics. Home
            // is created only after the first successful manual sign-in.
            builder: (context, child) => Stack(
              fit: StackFit.expand,
              children: [
                Offstage(
                  offstage: !_signedIn,
                  child: ExcludeFocus(
                    excluding: !_signedIn,
                    child: ExcludeSemantics(
                      excluding: !_signedIn,
                      child: TickerMode(enabled: _signedIn, child: child!),
                    ),
                  ),
                ),
                if (!_signedIn)
                  DuoPoseScope(
                    deviceProfile: widget.deviceProfile,
                    navigationRegions:
                        widget.navigationRegions ?? _navigationRegions,
                    observeNativeRegions: false,
                    child: HeroControllerScope.none(
                      child: Navigator(
                        key: const ValueKey('offline-login-navigator'),
                        onGenerateRoute: (_) => MaterialPageRoute<void>(
                          builder: (_) => LoginScreen(
                            key: const ValueKey('offline-login'),
                            authenticate: _authenticate,
                            onLogin: _enter,
                            onForgotPassword: () =>
                                _unavailable('Password recovery'),
                            onRegister: () => _unavailable('Registration'),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            home: !_homeCreated
                ? const SizedBox.shrink()
                : HomeScreen(
                    key: ValueKey((environment, generation)),
                    user: environment.profile,
                    avatarInitials: DemoSeed.avatarInitials,
                    dataSource: environment.repository,
                    clock: environment.clock.now,
                    workoutSessionStorage: environment.sessionStorage,
                    workoutPreferenceStorage: environment.preferenceStorage,
                    workoutMonotonicNow: widget.workoutMonotonicNow,
                    onUpdateProfile: (profile) {
                      if (environment.isCurrent(generation)) {
                        environment.updateProfile(profile);
                      }
                    },
                    onResetDemo: () => _resetDemo(environment, generation),
                    demoResetting: environment.resetting,
                    onLogout: _logout,
                    deviceProfile: widget.deviceProfile,
                    navigationRegions:
                        widget.navigationRegions ?? _navigationRegions,
                    observeNativeRegions: !_ownsNativeRegions,
                  ),
          ),
        );
      },
    );
  }
}
