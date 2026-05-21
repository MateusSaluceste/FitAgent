import 'package:fit_agent/features/auth/services/auth_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AuthService.profileHasCompletedOnboarding', () {
    test('usa o valor real salvo no perfil', () {
      expect(
        AuthService.profileHasCompletedOnboarding({
          'onboarding_complete': true,
        }),
        isTrue,
      );
      expect(
        AuthService.profileHasCompletedOnboarding({
          'onboarding_complete': false,
        }),
        isFalse,
      );
    });

    test('perfil ausente nao conta como onboarding completo', () {
      expect(AuthService.profileHasCompletedOnboarding(null), isFalse);
      expect(AuthService.profileHasCompletedOnboarding({}), isFalse);
    });
  });
}
