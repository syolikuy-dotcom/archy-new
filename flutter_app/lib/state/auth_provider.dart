import 'dart:async';
import 'dart:convert';
import 'package:app_links/app_links.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/music_models.dart';
import '../services/innertube_service.dart';
import 'settings_provider.dart';

class GoogleSignInLaunchResult {
  final bool launched;
  final bool oauthUnconfigured;
  final String? message;

  const GoogleSignInLaunchResult({
    this.launched = false,
    this.oauthUnconfigured = false,
    this.message,
  });
}

class AuthState {
  final AuthUser? user;
  final String? sessionToken;
  final bool onboardingCompleted;
  final bool initialPromptSeen;
  final bool isAuthenticating;
  final bool isSyncing;
  final String? lastSyncAt;
  final String? error;

  const AuthState({
    this.user,
    this.sessionToken,
    this.onboardingCompleted = false,
    this.initialPromptSeen = false,
    this.isAuthenticating = false,
    this.isSyncing = false,
    this.lastSyncAt,
    this.error,
  });

  bool get isSignedInGoogle =>
      user != null && !user!.isGuest && sessionToken != null && sessionToken!.isNotEmpty;

  AuthState copyWith({
    AuthUser? user,
    bool clearUser = false,
    String? sessionToken,
    bool clearToken = false,
    bool? onboardingCompleted,
    bool? initialPromptSeen,
    bool? isAuthenticating,
    bool? isSyncing,
    String? lastSyncAt,
    String? error,
    bool clearError = false,
  }) {
    return AuthState(
      user: clearUser ? null : (user ?? this.user),
      sessionToken: clearToken ? null : (sessionToken ?? this.sessionToken),
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      initialPromptSeen: initialPromptSeen ?? this.initialPromptSeen,
      isAuthenticating: isAuthenticating ?? this.isAuthenticating,
      isSyncing: isSyncing ?? this.isSyncing,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final SharedPreferences _prefs;
  final Ref _ref;
  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSub;

  AuthNotifier(this._prefs, this._ref) : super(const AuthState()) {
    _load();
    _initDeepLinks();
  }

  void _load() {
    final token = _prefs.getString('auth_session_token');
    final rawUser = _prefs.getString('auth_user_json');
    final done = _prefs.getBool('auth_onboarding_done') ?? false;
    final lastSync = _prefs.getString('auth_last_sync_at');

    AuthUser? savedUser;
    if (rawUser != null && rawUser.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawUser);
        if (decoded is Map<String, dynamic>) {
          savedUser = AuthUser.fromJson(decoded);
        }
      } catch (_) {}
    }

    final promptSeen =
        _prefs.getBool('auth_initial_prompt_seen') ?? (done || savedUser != null);

    state = AuthState(
      user: savedUser,
      sessionToken: token,
      onboardingCompleted: done,
      initialPromptSeen: promptSeen,
      lastSyncAt: lastSync,
    );

    if (token != null && token.isNotEmpty) {
      if (token == 'ytm-local-session' && savedUser != null && !savedUser.isGuest) {
        unawaited(ensureBackendSession());
      } else if (token != 'ytm-local-session') {
        unawaited(_refreshProfile(token));
      }
    }
  }

  void _initDeepLinks() {
    _appLinks.getInitialLink().then((uri) {
      if (uri != null) {
        _handleIncomingUri(uri);
      }
    }).catchError((_) {});

    _linkSub = _appLinks.uriLinkStream.listen((uri) {
      _handleIncomingUri(uri);
    }, onError: (_) {});
  }

  Future<void> _handleIncomingUri(Uri uri) async {
    if ((uri.scheme != 'archys' && uri.scheme != 'lunarellys') ||
        uri.host != 'auth') {
      return;
    }

    final err = uri.queryParameters['error'];
    if (err != null && err.isNotEmpty) {
      state = state.copyWith(
        isAuthenticating: false,
        error: 'Google sign-in was cancelled or could not be completed.',
      );
      return;
    }

    final token = uri.queryParameters['token'];
    if (token == null || token.isEmpty) return;

    final fallbackUser = AuthUser(
      id: 'google_pending',
      name: uri.queryParameters['name'] ?? 'Pendengar Archys',
      username: uri.queryParameters['username'] ?? '',
      email: uri.queryParameters['email'] ?? '',
      picture: uri.queryParameters['picture'] ?? '',
      showStatsInProfile: uri.queryParameters['showStats'] != 'false',
      isGuest: false,
    );

    await _persistSession(user: fallbackUser, token: token);
    state = state.copyWith(
      user: fallbackUser,
      sessionToken: token,
      onboardingCompleted: true,
      initialPromptSeen: true,
      isAuthenticating: false,
      clearError: true,
    );

    await _refreshProfile(token);
  }

  Future<void> _refreshProfile(String token) async {
    try {
      final api = _ref.read(apiClientProvider);
      final user = await api.getCurrentUser(token);
      if (user.id.isNotEmpty) {
        await _persistSession(user: user, token: token);
        state = state.copyWith(user: user, sessionToken: token);
      }
    } catch (_) {}
  }

  Future<bool> ensureBackendSession() async {
    final user = state.user;
    if (user == null || user.isGuest) return false;
    final token = state.sessionToken;
    if (token != null && token.isNotEmpty && token != 'ytm-local-session') {
      return true;
    }
    try {
      final api = _ref.read(apiClientProvider);
      final session = await api.createYtmSession(
        email: user.email.contains('@') ? user.email : null,
        name: user.name.trim().isNotEmpty ? user.name.trim() : null,
        picture: user.picture.trim().isNotEmpty ? user.picture.trim() : null,
        accountKey: user.id.isNotEmpty ? user.id : null,
      );
      if (session.token.isEmpty || session.token == 'ytm-local-session') {
        return false;
      }

      var resolvedUser = session.user;
      final wantsName = user.name.trim().isNotEmpty &&
          user.name.trim() != resolvedUser.name.trim();
      final wantsUsername = user.username.trim().isNotEmpty &&
          resolvedUser.username.trim().isEmpty;
      final wantsPicture = user.picture.trim().isNotEmpty &&
          resolvedUser.picture.trim().isEmpty;
      if (wantsName || wantsUsername || wantsPicture) {
        try {
          resolvedUser = await api.updateUserProfile(
            session.token,
            name: wantsName ? user.name.trim() : null,
            username: wantsUsername ? user.username.trim().toLowerCase() : null,
            picture: wantsPicture ? user.picture.trim() : null,
            showStatsInProfile: user.showStatsInProfile,
          );
        } catch (_) {}
      }

      await _persistSession(user: resolvedUser, token: session.token);
      state = state.copyWith(
        user: resolvedUser,
        sessionToken: session.token,
        onboardingCompleted: true,
        initialPromptSeen: true,
        clearError: true,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> refreshCurrentUser() async {
    final token = state.sessionToken;
    if (token == null || token.isEmpty) return;
    if (token == 'ytm-local-session') {
      await ensureBackendSession();
      return;
    }
    await _refreshProfile(token);
  }

  Future<void> _persistSession({required AuthUser user, String? token}) async {
    await _prefs.setString('auth_user_json', jsonEncode(user.toJson()));
    await _prefs.setBool('auth_onboarding_done', true);
    await _prefs.setBool('auth_initial_prompt_seen', true);
    if (token != null) {
      await _prefs.setString('auth_session_token', token);
    } else {
      await _prefs.remove('auth_session_token');
    }
  }

  Future<GoogleSignInLaunchResult> signInWithGoogle() async {
    state = state.copyWith(isAuthenticating: true, clearError: true);
    final api = _ref.read(apiClientProvider);
    try {
      final status = await api.getAuthStatus();
      if (!status.googleOAuthConfigured) {
        state = state.copyWith(isAuthenticating: false);
        return const GoogleSignInLaunchResult(
          launched: false,
          oauthUnconfigured: true,
          message: 'Google Sign-In is currently unavailable. Please continue as Guest for now.',
        );
      }

      final url = Uri.parse(api.buildGoogleLoginUrl());
      final opened = await launchUrl(url, mode: LaunchMode.externalApplication);
      if (!opened) {
        state = state.copyWith(
          isAuthenticating: false,
          error: 'Could not open browser for Google sign-in.',
        );
        return const GoogleSignInLaunchResult(
          launched: false,
          message: 'Could not open browser for Google sign-in.',
        );
      }

      state = state.copyWith(isAuthenticating: false);
      return const GoogleSignInLaunchResult(launched: true);
    } catch (_) {
      state = state.copyWith(
        isAuthenticating: false,
        error: 'Sign-in is temporarily unavailable. Check your connection or continue as Guest.',
      );
      return const GoogleSignInLaunchResult(
        launched: false,
        message: 'Sign-in is temporarily unavailable. Check your connection or continue as Guest.',
      );
    }
  }

  Future<void> completeYouTubeMusicLogin({
    String? email,
    String? name,
    String? picture,
    String? accountKey,
    String? cookie,
    String? sapisid,
    String? visitorData,
  }) async {
    state = state.copyWith(isAuthenticating: true, clearError: true);
    await InnerTubeService.saveYtmAuth(
      prefs: _prefs,
      cookie: cookie,
      sapisid: sapisid,
      visitorData: visitorData,
    );

    final cleanEmail = (email ?? '').trim();
    final cleanName = (name ?? '').trim();
    final cleanPic = (picture ?? '').trim();
    final api = _ref.read(apiClientProvider);

    try {
      final session = await api.createYtmSession(
        email: cleanEmail.isNotEmpty ? cleanEmail : null,
        name: cleanName.isNotEmpty ? cleanName : null,
        picture: cleanPic.isNotEmpty ? cleanPic : null,
        accountKey: accountKey,
      );
      if (session.token.isNotEmpty) {
        await _persistSession(user: session.user, token: session.token);
        state = state.copyWith(
          user: session.user,
          sessionToken: session.token,
          onboardingCompleted: true,
          initialPromptSeen: true,
          isAuthenticating: false,
          clearError: true,
        );
        return;
      }
    } catch (_) {}

    final localUser = AuthUser(
      id: cleanEmail.isNotEmpty
          ? 'ytm:$cleanEmail'
          : ((accountKey ?? '').trim().isNotEmpty ? 'ytm:${accountKey!.trim()}' : 'ytm_connected'),
      name: cleanName.isNotEmpty
          ? cleanName
          : (cleanEmail.isNotEmpty ? cleanEmail.split('@').first : 'YouTube Music'),
      email: cleanEmail.isNotEmpty ? cleanEmail : 'YouTube Music Terhubung',
      picture: cleanPic,
      isGuest: false,
    );
    await _persistSession(user: localUser, token: 'ytm-local-session');
    state = state.copyWith(
      user: localUser,
      sessionToken: 'ytm-local-session',
      onboardingCompleted: true,
      initialPromptSeen: true,
      isAuthenticating: false,
      clearError: true,
    );
  }

  Future<({bool available, String normalized, String? reason})>
      checkUsernameAvailability(String candidate) async {
    return _ref.read(apiClientProvider).checkUsernameAvailability(
          candidate,
          token: state.sessionToken,
        );
  }

  Future<AuthUser> updateProfile({
    String? name,
    String? username,
    String? picture,
    bool? showStatsInProfile,
  }) async {
    final current = state.user;
    if (state.sessionToken == 'ytm-local-session') {
      await ensureBackendSession();
    }
    final token = state.sessionToken;
    if (token != null && token.isNotEmpty && token != 'ytm-local-session') {
      final updated = await _ref.read(apiClientProvider).updateUserProfile(
            token,
            name: name,
            username: username,
            picture: picture,
            showStatsInProfile: showStatsInProfile,
          );
      await _persistSession(user: updated, token: token);
      state = state.copyWith(user: updated, clearError: true);
      return updated;
    }
    if (current != null) {
      final localUpdated = current.copyWith(
        name: name ?? current.name,
        username: username != null ? username.trim().toLowerCase() : current.username,
        picture: picture ?? current.picture,
        showStatsInProfile: showStatsInProfile ?? current.showStatsInProfile,
      );
      await _persistSession(user: localUpdated, token: token);
      state = state.copyWith(user: localUpdated, clearError: true);
      return localUpdated;
    }
    throw const MusicApiException('Silakan masuk terlebih dahulu.');
  }

  Future<void> deleteAccount() async {
    if (state.sessionToken == 'ytm-local-session') {
      await ensureBackendSession();
    }
    final token = state.sessionToken;
    if (token != null && token.isNotEmpty && token != 'ytm-local-session') {
      await _ref.read(apiClientProvider).deleteUserAccount(token);
    }
    await signOut();
  }

  Future<void> continueAsGuest() async {
    const guest = AuthUser(
      id: 'guest',
      name: 'Guest Listener',
      email: 'Local Device Profile',
      isGuest: true,
    );
    await _persistSession(user: guest, token: null);
    state = state.copyWith(
      user: guest,
      clearToken: true,
      onboardingCompleted: true,
      initialPromptSeen: true,
      isAuthenticating: false,
      clearError: true,
    );
  }

  Future<void> signOut() async {
    await InnerTubeService.clearYtmAuth(_prefs);
    await _prefs.remove('auth_session_token');
    await _prefs.remove('auth_user_json');
    await _prefs.setBool('auth_onboarding_done', true);
    await _prefs.setBool('auth_initial_prompt_seen', true);
    state = const AuthState(
      onboardingCompleted: true,
      initialPromptSeen: true,
    );
  }

  Future<void> adoptSession({
    required AuthUser user,
    required String token,
  }) async {
    await _persistSession(user: user, token: token);
    state = state.copyWith(
      user: user,
      sessionToken: token,
      onboardingCompleted: true,
      initialPromptSeen: true,
      clearError: true,
    );
  }

  void setSyncStatus({required bool syncing, String? lastSyncAt}) {
    if (lastSyncAt != null) {
      _prefs.setString('auth_last_sync_at', lastSyncAt);
    }
    state = state.copyWith(isSyncing: syncing, lastSyncAt: lastSyncAt);
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    super.dispose();
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref.watch(sharedPreferencesProvider), ref);
});
