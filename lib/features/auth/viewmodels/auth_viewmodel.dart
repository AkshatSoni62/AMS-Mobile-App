import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import '../../../core/auth_failure.dart';
import '../../../data/models/user_session.dart';
import '../../../data/repositories/auth_repository.dart';

enum AuthStatus { initializing, signedOut, loading, signedIn }

/// Everything the auth screens need to know, in one immutable object.
class AuthState {
  const AuthState({
    this.status = AuthStatus.initializing,
    this.session,
    this.errorMessage,
    this.busy = false,
  });

  final AuthStatus status;
  final UserSession? session;
  final String? errorMessage;
  final bool busy;

  bool get isLoading => busy || status == AuthStatus.loading;

  AuthState copyWith({
    AuthStatus? status,
    UserSession? session,
    String? errorMessage,
    bool? busy,
    bool clearSession = false,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      session: clearSession ? null : (session ?? this.session),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      busy: busy ?? this.busy,
    );
  }
}

final authRepositoryProvider =
    Provider<AuthRepository>((ref) => AuthRepository());

final authViewModelProvider =
    NotifierProvider<AuthViewModel, AuthState>(AuthViewModel.new);

class AuthViewModel extends Notifier<AuthState> {
  StreamSubscription<User?>? _sub;
  bool _disposed = false;

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  @override
  AuthState build() {
    _disposed = false;
    _sub = _repo.authStateChanges().listen(_onAuthChanged);
    ref.onDispose(() {
      _disposed = true;
      _sub?.cancel();
    });
    return const AuthState();
  }

  // Runs at app start (session restore), after login and after logout.
  Future<void> _onAuthChanged(User? user) async {
    if (_disposed) return;

    if (user == null) {
      state = state.copyWith(status: AuthStatus.signedOut, clearSession: true);
      return;
    }

    state = state.copyWith(status: AuthStatus.loading);
    try {
      final session = await _repo.loadSession(user.uid);
      if (_disposed) return;
      state = state.copyWith(
        status: AuthStatus.signedIn,
        session: session,
        clearError: true,
      );
    } on AuthFailure catch (e) {
      await _fail(e.message);
    } on FirebaseException catch (e) {
      await _fail(_isOffline(e.code)
          ? 'No internet connection. Please check your network.'
          : 'Could not load your account (${e.code}).');
    } catch (_) {
      await _fail('Something went wrong. Please try again.');
    }
  }

  // Show the message, then sign out so the login screen appears.
  Future<void> _fail(String message) async {
    if (_disposed) return;
    state = state.copyWith(errorMessage: message);
    await _repo.signOut();
  }

  Future<void> login(String email, String password) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      await _repo.signIn(email, password);
    } on FirebaseAuthException catch (e) {
      if (!_disposed) state = state.copyWith(errorMessage: _authMessage(e.code));
    } catch (_) {
      if (!_disposed) {
        state = state.copyWith(
            errorMessage: 'Something went wrong. Please try again.');
      }
    }
    if (!_disposed) state = state.copyWith(busy: false);
  }

  /// Returns an error message, or null when the email was sent.
  Future<String?> sendPasswordReset(String email) async {
    try {
      await _repo.sendPasswordReset(email);
      return null;
    } on FirebaseAuthException catch (e) {
      return _authMessage(e.code);
    } catch (_) {
      return 'Something went wrong. Please try again.';
    }
  }

  Future<void> logout() => _repo.signOut();

  /// Reloads the session from Firestore (used after the profile is edited,
  /// so the new name shows everywhere in the app).
  Future<void> refreshSession() async {
    final current = state.session;
    if (current == null) return;
    try {
      final fresh =
          await _repo.loadSession(current.uid, preferredOrgId: current.orgId);
      if (!_disposed) state = state.copyWith(session: fresh);
    } catch (_) {
      // Keep the old session if reloading fails.
    }
  }

  /// Switches the active organization for a multi-org user.
  /// Returns an error message, or null when it worked.
  Future<String?> switchOrganization(String orgId) async {
    final current = state.session;
    if (current == null || current.orgId == orgId) return null;

    state = state.copyWith(busy: true, clearError: true);
    try {
      final fresh = await _repo.loadSession(current.uid, preferredOrgId: orgId);
      if (!_disposed) state = state.copyWith(session: fresh);
      try {
        await _repo.saveLastOrg(current.uid, orgId);
      } catch (e) {
        debugPrint('SAVE LAST ORG: $e');
      }
      return null;
    } on AuthFailure catch (e) {
      return e.message;
    } catch (_) {
      return 'Could not switch organization. Please try again.';
    } finally {
      if (!_disposed) state = state.copyWith(busy: false);
    }
  }

  bool _isOffline(String code) =>
      code == 'unavailable' || code == 'network-request-failed';

  String _authMessage(String code) {
    switch (code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Incorrect email or password.';
      case 'invalid-email':
        return 'Enter a valid email address.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Try again later or reset your password.';
      case 'network-request-failed':
        return 'No internet connection. Please check your network.';
      default:
        return 'Could not sign in ($code).';
    }
  }
}
