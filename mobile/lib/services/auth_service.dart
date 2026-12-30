import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'storage_service.dart';

bool _isNetworkFailure(Object error) {
  final text = error.toString().toLowerCase();
  return text.contains('socketexception') ||
      text.contains('clientexception') ||
      text.contains('handshakerequest') ||
      text.contains('connection') ||
      text.contains('network') ||
      text.contains('timeout') ||
      text.contains('failed to host');
}

/// Résultat d'une opération d'authentification (F01).
class AuthResult {
  final String email;

  /// Faux si une confirmation par e-mail est encore requise (Supabase).
  final bool sessionCreated;

  /// Vrai si l'authentification utilise le compte démo local plutôt que
  /// Supabase Auth (aucun projet Supabase configuré).
  final bool isDemo;

  final bool consentGiven;

  const AuthResult({
    required this.email,
    this.sessionCreated = true,
    this.isDemo = false,
    this.consentGiven = true,
  });
}

class AuthException implements Exception {
  /// Code lisible : invalid_email | password_short | account_exists |
  /// wrong_credentials | no_account | generic | consent_required
  final String code;
  const AuthException(this.code);

  @override
  String toString() => 'AuthException($code)';
}

abstract class AuthService {
  Future<AuthResult> signIn({required String email, required String password});
  Future<AuthResult> signUp({
    required String email,
    required String password,
    required bool consent,
  });
  Future<void> signOut();
  String? get currentEmail;
  bool get isDemo;

  /// Jeton d'accès de la session Supabase (null hors session / mode démo).
  String? get accessToken;

  /// Rôle administrateur lu dans `app_metadata` (contexte de confiance
  /// serveur). `user_metadata`, modifiable par le client, n'est jamais lu.
  /// Le backend revérifie systématiquement ce rôle avant toute action admin.
  bool get isAdmin;

  /// Tente de renouveler la session (jeton expiré). Vrai si un nouveau jeton
  /// est disponible.
  Future<bool> refreshSession();
}

/// Authentification Supabase Auth (F01) — utilisée dès que
/// SUPABASE_URL / SUPABASE_PUBLISHABLE_KEY sont fournis via --dart-define.
class SupabaseAuthService implements AuthService {
  sb.GoTrueClient get _auth => sb.Supabase.instance.client.auth;

  @override
  bool get isDemo => false;

  @override
  String? get currentEmail => _auth.currentUser?.email;

  @override
  String? get accessToken {
    try {
      return _auth.currentSession?.accessToken;
    } catch (_) {
      return null;
    }
  }

  @override
  bool get isAdmin {
    final metadata = _auth.currentUser?.appMetadata;
    return metadata != null && metadata['role'] == 'admin';
  }

  @override
  Future<bool> refreshSession() async {
    try {
      final res = await _auth.refreshSession();
      return res.session?.accessToken != null;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final res = await _auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final user = res.user;
      if (user == null) throw const AuthException('wrong_credentials');
      return AuthResult(email: user.email ?? email.trim());
    } on sb.AuthException catch (e) {
      final code = (e.code ?? '').toLowerCase();
      final status = e.statusCode is int ? e.statusCode as int : null;
      if (code == 'invalid_credentials' || status == 401) {
        throw const AuthException('wrong_credentials');
      }
      if (status == null || status >= 500) {
        throw const AuthException('network');
      }
      throw const AuthException('generic');
    } catch (e) {
      if (_isNetworkFailure(e)) throw const AuthException('network');
      throw const AuthException('wrong_credentials');
    }
  }

  @override
  Future<AuthResult> signUp({
    required String email,
    required String password,
    required bool consent,
  }) async {
    if (!consent) throw const AuthException('consent_required');
    try {
      final res = await _auth.signUp(email: email.trim(), password: password);
      final user = res.user;
      if (user == null) throw const AuthException('generic');
      return AuthResult(
        email: user.email ?? email.trim(),
        sessionCreated: res.session != null,
        consentGiven: consent,
      );
    } on sb.AuthException catch (e) {
      final code = (e.code ?? '').toLowerCase();
      final status = e.statusCode is int ? e.statusCode as int : null;
      if (code == 'user_already_exists' ||
          code == 'email_exists' ||
          (status == 422 && code.contains('exists'))) {
        throw const AuthException('account_exists');
      }
      if (status == null || status >= 500) {
        throw const AuthException('network');
      }
      throw const AuthException('generic');
    } catch (e) {
      if (_isNetworkFailure(e)) throw const AuthException('network');
      throw const AuthException('generic');
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (_) {
      // Déconnexion locale même en cas d'échec réseau.
    }
  }
}

/// Compte démo local, actif tant qu'aucun projet Supabase n'est configuré.
/// Permet de démontrer F01/F02 de bout en bout sur l'appareil.
class LocalAuthService implements AuthService {
  final StorageService _storage;
  String? _currentEmail;

  LocalAuthService(this._storage);

  @override
  bool get isDemo => true;

  @override
  String? get currentEmail => _currentEmail ?? _storage.sessionEmail;

  /// Le mode démo local ne dispose d'aucun jeton ni rôle serveur : l'espace
  /// d'administration y est toujours refusé.
  @override
  String? get accessToken => null;

  @override
  bool get isAdmin => false;

  @override
  Future<bool> refreshSession() async => false;

  LocalAuthService withRestoredSession(String? email) {
    _currentEmail = email;
    return this;
  }

  @override
  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    final normalized = email.trim().toLowerCase();
    final storedEmail = _storage.demoEmail;
    if (storedEmail == null) throw const AuthException('no_account');
    if (storedEmail != normalized ||
        _storage.demoPasswordHash != StorageService.demoHash(password)) {
      throw const AuthException('wrong_credentials');
    }
    _currentEmail = normalized;
    await _storage.saveSessionEmail(normalized);
    return AuthResult(email: normalized, isDemo: true);
  }

  @override
  Future<AuthResult> signUp({
    required String email,
    required String password,
    required bool consent,
  }) async {
    if (!consent) throw const AuthException('consent_required');
    final normalized = email.trim().toLowerCase();
    if (_storage.demoEmail == normalized) {
      throw const AuthException('account_exists');
    }
    await _storage.saveDemoAccount(normalized, password, consent);
    _currentEmail = normalized;
    await _storage.saveSessionEmail(normalized);
    return AuthResult(email: normalized, isDemo: true, consentGiven: consent);
  }

  @override
  Future<void> signOut() async {
    _currentEmail = null;
    await _storage.clearSession();
  }
}
