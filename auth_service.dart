import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  final _client = Supabase.instance.client;

  User? get currentUser => _client.auth.currentUser;
  bool get isLoggedIn => currentUser != null;
  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  /// برای ثبت‌نام/ورود با موبایل، یک ایمیل ساختگی یکتا می‌سازیم
  static String phoneToEmail(String phone) {
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    return '$digits@phone.tamasyar.local';
  }

  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    String? fullName,
  }) async {
    final res = await _client.auth.signUp(
      email: email.trim(),
      password: password,
      data: fullName != null ? {'full_name': fullName} : null,
    );
    if (res.user != null) {
      await _ensureProfile(res.user!.id, fullName: fullName);
    }
    return res;
  }

  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) {
    return _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<AuthResponse> signUpWithPhone({
    required String phone,
    required String password,
    String? fullName,
  }) async {
    final email = phoneToEmail(phone);
    final res = await _client.auth.signUp(
      email: email,
      password: password,
      data: {
        if (fullName != null) 'full_name': fullName,
        'phone': phone,
      },
    );
    if (res.user != null) {
      await _ensureProfile(
        res.user!.id,
        fullName: fullName,
        phone: phone,
      );
    }
    return res;
  }

  Future<AuthResponse> signInWithPhone({
    required String phone,
    required String password,
  }) {
    return _client.auth.signInWithPassword(
      email: phoneToEmail(phone),
      password: password,
    );
  }

  Future<void> signOut() => _client.auth.signOut();

  Future<void> _ensureProfile(
    String userId, {
    String? fullName,
    String? phone,
  }) async {
    try {
      await _client.from('profiles').upsert({
        'id': userId,
        if (fullName != null) 'full_name': fullName,
        if (phone != null) 'phone': phone,
      });
    } catch (_) {
      // اگر پروفایل از قبل باشد یا خطا رخ دهد، اپ ادامه می‌دهد
    }
  }
}
