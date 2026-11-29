import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  AuthService({SupabaseClient? supabaseClient})
      : _explicitClient = supabaseClient;

  final SupabaseClient? _explicitClient;

  SupabaseClient get _client => _explicitClient ?? Supabase.instance.client;

  Stream<User?> get authStateChanges => _client.auth.onAuthStateChange
      .map((authState) => authState.session?.user ?? _client.auth.currentUser);

  User? get currentUser => _client.auth.currentUser;

  Future<void> register({
    required String parentName,
    required String email,
    required String password,
  }) async {
    final trimmedName = parentName.trim();
    final response = await _client.auth.signUp(
      email: email.trim().toLowerCase(),
      password: password,
      data: {'full_name': trimmedName},
    );

    if (response.session == null) {
      throw const AuthException(
        'Tài khoản đã được tạo nhưng cần xác nhận email (hoặc tắt Confirm Email trong Supabase Dashboard -> Authentication -> Providers -> Email).',
      );
    }
  }

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    await _client.auth.signInWithPassword(
      email: email.trim().toLowerCase(),
      password: password,
    );
  }

  Future<void> signInWithGoogle() async {
    await _client.auth.signInWithOAuth(OAuthProvider.google);
  }

  Future<void> sendPasswordResetEmail(String email) async {
    await _client.auth.resetPasswordForEmail(email.trim().toLowerCase());
  }

  Future<void> signOut() => _client.auth.signOut();
}
