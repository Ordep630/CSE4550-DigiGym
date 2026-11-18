import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../screens/home_screen.dart';
import '../theme/appearance_controller.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../widgets/duo_layout.dart';
import 'demo_environment.dart';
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
            title: 'DigiGym Demo',
            scaffoldMessengerKey: _messenger,
            navigatorKey: _navigator,
            theme: DigiGymDashboardTheme.light(base),
            darkTheme: DigiGymDashboardTheme.dark(base),
            themeMode: appearance.mode,
            home: HomeScreen(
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
              onLogout: () async {
                // The demo Profile replaces Log Out with Reset Demo. There is
                // no authentication session to clear, even if called in error.
                throw UnsupportedError(
                  'The offline demo has no login session.',
                );
              },
              deviceProfile: widget.deviceProfile,
              navigationRegions: widget.navigationRegions ?? _navigationRegions,
              observeNativeRegions: !_ownsNativeRegions,
            ),
          ),
        );
      },
    );
  }
}
