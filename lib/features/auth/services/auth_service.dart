import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/app_config.dart';
import '../../../core/services/supabase_data_service.dart';

class AuthService {
  AuthService._();
  static final instance = AuthService._();

  SupabaseClient get _client => Supabase.instance.client;

  Session? get currentSession => _client.auth.currentSession;
  User? get currentUser => _client.auth.currentUser;
  bool get isSignedIn => currentSession != null;
  String? get accessToken => currentSession?.accessToken;
  Stream<AuthState> get onAuthStateChange => _client.auth.onAuthStateChange;

  static bool profileHasCompletedOnboarding(Map<String, dynamic>? profile) {
    if (profile == null || !profile.containsKey('onboarding_complete')) {
      return false;
    }
    return profile['onboarding_complete'] == true;
  }

  Future<bool> hasCompletedOnboarding() async {
    final user = currentUser;
    if (user == null) return false;

    final profile = await SupabaseDataService().loadProfile(user.id);
    return profileHasCompletedOnboarding(profile);
  }

  Future<void> sendMagicLink(String email) async {
    final redirect = AppConfig.magicLinkRedirect.isEmpty
        ? null
        : AppConfig.magicLinkRedirect;
    await _client.auth.signInWithOtp(
      email: email.trim().toLowerCase(),
      emailRedirectTo: redirect,
      shouldCreateUser: true,
    );
  }

  Future<void> verifyEmailOtp({
    required String email,
    required String token,
  }) async {
    await _client.auth.verifyOTP(
      email: email.trim().toLowerCase(),
      token: token.trim(),
      type: OtpType.email,
    );
  }

  Future<void> completeOnboarding({
    required String name,
    required double weightKg,
    required double heightCm,
    required String goal,
    String? biotype,
    String? bodyType,
    String? preferredDivision,
    String? preferredMethodology,
    String? medicalRestrictions,
    List<String>? dietaryRestrictions,
  }) async {
    final user = currentUser;
    if (user == null) return;

    await SupabaseDataService().saveProfile(
      userId: user.id,
      name: name,
      weightKg: weightKg,
      heightCm: heightCm,
      goal: goal,
      dietaryRestrictions: dietaryRestrictions,
      biotype: biotype,
      bodyType: bodyType,
      preferredDivision: preferredDivision,
      preferredMethodology: preferredMethodology,
      medicalRestrictions: medicalRestrictions,
    );
  }

  Future<void> signOut() => _client.auth.signOut();
}
