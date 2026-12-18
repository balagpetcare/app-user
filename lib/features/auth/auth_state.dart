import 'auth_api.dart';
import 'auth_models.dart';

class AuthState {
  const AuthState({this.user, this.loading = false, this.error});
  final AuthUser? user;
  final bool loading;
  final String? error;

  AuthState loadingState() => AuthState(user: user, loading: true);
  AuthState success(AuthUser value) => AuthState(user: value);
  AuthState failure(Object value) =>
      AuthState(user: user, error: value.toString());
  AuthState signedOut() => const AuthState();
}

class AuthSession {
  AuthSession(this.api);
  final AuthApi api;
  AuthState state = const AuthState();

  Future<AuthUser> load() async {
    state = state.loadingState();
    try {
      final user = await api.me();
      state = state.success(user);
      return user;
    } catch (error) {
      state = state.failure(error);
      rethrow;
    }
  }

  Future<void> logout() async {
    state = state.loadingState();
    try {
      await api.logout();
      state = state.signedOut();
    } catch (error) {
      state = state.failure(error);
      rethrow;
    }
  }
}
