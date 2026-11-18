/// Presentation-only credentials. No tokens, persistence, or backend access.
abstract final class DemoCredentials {
  static const email = 'demo@digigym.test';
  static const password = 'DigiGymDemo!';

  static bool accepts(String email, String password) =>
      email == DemoCredentials.email && password == DemoCredentials.password;
}
