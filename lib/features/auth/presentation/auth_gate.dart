import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/app_config.dart';
import '../../../navigation/main_shell.dart';
import '../../../state/app_state.dart';
import '../../onboarding/presentation/onboarding_screen.dart';
import '../../splash/presentation/splash_screen.dart';
import '../services/auth_service.dart';
import 'login_screen.dart';
import 'missing_config_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _splashFinished = false;

  @override
  Widget build(BuildContext context) {
    if (!AppConfig.supabaseConfigured) {
      return const MissingConfigScreen();
    }

    return StreamBuilder<AuthState>(
      stream: AuthService.instance.onAuthStateChange,
      builder: (context, _) {
        final session = AuthService.instance.currentSession;

        if (!_splashFinished) {
          return SplashScreen(
            key: const ValueKey('splash'),
            onFinished: () => setState(() => _splashFinished = true),
          );
        }

        if (session == null) {
          return const LoginScreen(key: ValueKey('login'));
        }

        return FutureBuilder<bool>(
          key: ValueKey('onboarding-check-${session.user.id}'),
          future: AuthService.instance.hasCompletedOnboarding(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            if (snapshot.data != true) {
              return ChangeNotifierProvider(
                key: const ValueKey('onboarding'),
                create: (_) => AppState()..initialize(),
                child: OnboardingScreen(
                  onComplete: (profile) async {
                    await AuthService.instance.completeOnboarding(
                      name: profile.name,
                      weightKg: profile.weightKg.toDouble(),
                      heightCm: profile.heightCm.toDouble(),
                      goal: profile.goal,
                      biotype: profile.biotype,
                      bodyType: profile.bodyType,
                      preferredDivision: profile.preferredDivision,
                      preferredMethodology: profile.preferredMethodology,
                      medicalRestrictions: profile.medicalRestrictions,
                    );
                    if (mounted) setState(() {});
                  },
                ),
              );
            }

            return ChangeNotifierProvider(
              key: ValueKey('shell-${session.user.id}'),
              create: (_) => AppState()..initialize(),
              child: const MainShell(),
            );
          },
        );
      },
    );
  }
}
