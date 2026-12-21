import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/mehru_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/inventory_provider.dart';
import 'providers/rental_provider.dart';
import 'providers/favourites_provider.dart';
import 'providers/lender_provider.dart';
import 'providers/marketplace_provider.dart';
import 'providers/onboarding_provider.dart';
import 'providers/profile_provider.dart';
import 'screens/auth/email_verification_screen.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/auth/welcome_screen.dart';
import 'screens/navigation/main_navigation_shell.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/profile/account_mode_screen.dart';
import 'screens/profile/profile_completion_screen.dart';
import 'screens/splash/splash_screen.dart';

class MehruApp extends StatelessWidget {
  const MehruApp({
    super.key,
    required this.firebaseReady,
    this.authProviderOverride,
    this.onboardingProviderOverride,
  });

  final bool firebaseReady;
  final AuthProvider? authProviderOverride;
  final OnboardingProvider? onboardingProviderOverride;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<InventoryProvider>(create: (_) => InventoryProvider()),
        Provider<RentalProvider>(create: (_) => RentalProvider()),
        ChangeNotifierProvider<OnboardingProvider>(
          create: (_) {
            if (onboardingProviderOverride != null) {
              return onboardingProviderOverride!;
            }
            return OnboardingProvider()..load();
          },
        ),
        ChangeNotifierProvider<AuthProvider>(
          create: (_) =>
              authProviderOverride ??
              AuthProvider(firebaseReady: firebaseReady),
        ),
        ChangeNotifierProvider<ProfileProvider>(
          create: (_) => ProfileProvider(),
        ),
        ChangeNotifierProvider<LenderProvider>(create: (_) => LenderProvider()),
        ChangeNotifierProvider<MarketplaceProvider>(
          create: (_) => MarketplaceProvider(),
        ),
        ChangeNotifierProvider<FavouritesProvider>(
          create: (_) => FavouritesProvider(),
        ),
      ],
      child: MaterialApp(
        title: 'Mehru',
        debugShowCheckedModeBanner: false,
        theme: MehruTheme.lightTheme,
        home: const _MehruRootGate(),
      ),
    );
  }
}

/// Automatically routes the user based on onboarding completion,
/// authentication status, email verification, profile completion, and mode selection.
class _MehruRootGate extends StatefulWidget {
  const _MehruRootGate();

  @override
  State<_MehruRootGate> createState() => _MehruRootGateState();
}

class _MehruRootGateState extends State<_MehruRootGate> {
  bool _minSplashElapsed = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (mounted) {
        setState(() => _minSplashElapsed = true);
      }
    });
  }

  void _openLogin(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (navContext) => LoginScreen(
          onForgotPassword: () {
            Navigator.of(navContext).push(
              MaterialPageRoute<void>(
                builder: (_) => const ForgotPasswordScreen(),
              ),
            );
          },
          onSwitchToRegister: () {
            Navigator.of(navContext).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) =>
                    RegisterScreen(onSwitchToLogin: () => _openLogin(context)),
              ),
            );
          },
        ),
      ),
    );
  }

  void _openRegister(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (navContext) => RegisterScreen(
          onSwitchToLogin: () {
            Navigator.of(navContext).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => LoginScreen(
                  onForgotPassword: () {
                    Navigator.of(navContext).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ForgotPasswordScreen(),
                      ),
                    );
                  },
                  onSwitchToRegister: () => _openRegister(context),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final onboarding = context.watch<OnboardingProvider>();
    final auth = context.watch<AuthProvider>();

    final isInitializing =
        !_minSplashElapsed ||
        !onboarding.isLoaded ||
        auth.flowState == AuthFlowState.initializing;

    Widget child;
    if (isInitializing) {
      child = const SplashScreen(key: ValueKey('splash'));
    } else if (!onboarding.isCompleted) {
      child = OnboardingScreen(
        key: const ValueKey('onboarding'),
        onLoginTap: () => _openLogin(context),
      );
    } else {
      switch (auth.flowState) {
        case AuthFlowState.initializing:
          child = const SplashScreen(key: ValueKey('splash'));
        case AuthFlowState.unauthenticated:
          child = WelcomeScreen(
            key: const ValueKey('welcome'),
            onSignIn: () => _openLogin(context),
            onCreateAccount: () => _openRegister(context),
          );
        case AuthFlowState.needsEmailVerification:
          child = const EmailVerificationScreen(key: ValueKey('verify'));
        case AuthFlowState.needsProfileCompletion:
          child = const ProfileCompletionScreen(key: ValueKey('profile'));
        case AuthFlowState.needsModeSelection:
          child = const AccountModeScreen(key: ValueKey('mode'));
        case AuthFlowState.authenticated:
          child = const MainNavigationShell(key: ValueKey('main_shell'));
      }
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: child,
    );
  }
}
