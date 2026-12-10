import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../state/auth_provider.dart';
import '../widgets/lunarellys_logo.dart';
import '../widgets/subscreen_mini_player.dart';

class YouTubeMusicLoginScreen extends ConsumerStatefulWidget {
  final bool popOnComplete;

  const YouTubeMusicLoginScreen({
    super.key,
    this.popOnComplete = true,
  });

  @override
  ConsumerState<YouTubeMusicLoginScreen> createState() =>
      _YouTubeMusicLoginScreenState();
}

class _YouTubeMusicLoginScreenState
    extends ConsumerState<YouTubeMusicLoginScreen> {
  static const String _ytmLoginUrl =
      'https://accounts.google.com/ServiceLogin?continue=https%3A%2F%2Fmusic.youtube.com%2F&hl=id&service=youtube&uilel=3';

  late final WebViewController _controller;
  double _progress = 0.08;
  bool _onYtmDomain = false;
  bool _completing = false;
  bool _completedOnce = false;

  bool _isAllowedLoginUri(Uri? uri) {
    if (uri == null) return false;
    if (uri.scheme.toLowerCase() == 'about' && uri.path == 'blank') return true;
    if (uri.scheme.toLowerCase() != 'https') return false;
    final host = uri.host.toLowerCase();
    if (host.isEmpty) return false;
    const exactHosts = <String>{
      'accounts.google.com',
      'accounts.youtube.com',
      'music.youtube.com',
      'www.youtube.com',
      'm.youtube.com',
      'youtube.com',
      'youtu.be',
      'myaccount.google.com',
    };
    const suffixHosts = <String>[
      '.google.com',
      '.gstatic.com',
      '.googleapis.com',
      '.googleusercontent.com',
      '.ggpht.com',
      '.youtube.com',
    ];
    return exactHosts.contains(host) || suffixHosts.any((s) => host.endsWith(s));
  }

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            if (_isAllowedLoginUri(uri)) {
              return NavigationDecision.navigate;
            }
            return NavigationDecision.prevent;
          },
          onProgress: (p) {
            if (!mounted) return;
            setState(() => _progress = (p / 100.0).clamp(0.0, 1.0));
          },
          onPageStarted: (url) {
            if (!mounted) return;
            final uri = Uri.tryParse(url);
            final isYtm = uri?.host.toLowerCase().contains('music.youtube.com') ?? false;
            if (isYtm != _onYtmDomain) {
              setState(() => _onYtmDomain = isYtm);
            }
          },
          onPageFinished: (url) async {
            if (!mounted) return;
            setState(() => _progress = 1.0);
            final uri = Uri.tryParse(url);
            final isYtm = uri?.host.toLowerCase().contains('music.youtube.com') ?? false;
            if (isYtm) {
              setState(() => _onYtmDomain = true);
              await _inspectYtmSessionAndMaybeComplete();
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(_ytmLoginUrl));
  }

  Future<Map<String, dynamic>> _extractAccountMeta() async {
    try {
      final raw = await _controller.runJavaScriptReturningResult(r'''
        (function() {
          try {
            var loggedIn = false;
            var email = '';
            var name = '';
            var picture = '';
            var accountKey = '';
            var visitorData = '';
            var cookie = String(document.cookie || '');
            var sapisid = '';

            var parts = cookie.split(';');
            for (var i = 0; i < parts.length; i++) {
              var p = parts[i].trim();
              if (p.indexOf('__Secure-3PAPISID=') === 0) {
                sapisid = p.substring('__Secure-3PAPISID='.length);
                break;
              } else if (p.indexOf('SAPISID=') === 0 && !sapisid) {
                sapisid = p.substring('SAPISID='.length);
              } else if (p.indexOf('__Secure-1PAPISID=') === 0 && !sapisid) {
                sapisid = p.substring('__Secure-1PAPISID='.length);
              }
            }

            if (window.ytcfg && typeof window.ytcfg.get === 'function') {
              loggedIn = !!window.ytcfg.get('LOGGED_IN');
              accountKey = String(window.ytcfg.get('DATASYNC_ID') || window.ytcfg.get('SESSION_INDEX') || '');
              visitorData = String(window.ytcfg.get('VISITOR_DATA') || '');
            }

            var avatarBtn = document.querySelector('ytmusic-settings-button img, button#avatar-btn img, a[href*="SignOut"] img');
            if (avatarBtn) {
              picture = avatarBtn.getAttribute('src') || '';
              if (avatarBtn.getAttribute('alt')) name = avatarBtn.getAttribute('alt') || '';
            }
            var activeSignIn = document.querySelector('a[href*="ServiceLogin"], ytmusic-nav-bar a.sign-in-link');
            if (!loggedIn && !activeSignIn && (avatarBtn || sapisid)) {
              loggedIn = true;
            }

            if (loggedIn && sapisid && !window.__archysAccountFetchStarted && window.crypto && window.crypto.subtle) {
              window.__archysAccountFetchStarted = true;
              (async function() {
                try {
                  var ts = Math.floor(Date.now() / 1000);
                  var origin = 'https://music.youtube.com';
                  var input = ts + ' ' + sapisid + ' ' + origin;
                  var buf = new TextEncoder().encode(input);
                  var digest = await window.crypto.subtle.digest('SHA-1', buf);
                  var hex = Array.from(new Uint8Array(digest))
                    .map(function(b) { return b.toString(16).padStart(2, '0'); })
                    .join('');
                  var resp = await fetch('/youtubei/v1/account/account_menu?prettyPrint=false', {
                    method: 'POST',
                    credentials: 'include',
                    headers: {
                      'Content-Type': 'application/json',
                      'Authorization': 'SAPISIDHASH ' + ts + '_' + hex,
                      'X-Origin': origin,
                      'X-Youtube-Client-Name': '67',
                      'X-Youtube-Client-Version': '1.20261117.06.00'
                    },
                    body: JSON.stringify({
                      context: {
                        client: {
                          clientName: 'WEB_REMIX',
                          clientVersion: '1.20261117.06.00',
                          hl: 'id',
                          gl: 'ID'
                        }
                      }
                    })
                  });
                  if (resp.ok) {
                    var data = await resp.json();
                    var actions = data && data.actions ? data.actions : [];
                    var header = null;
                    for (var j = 0; j < actions.length; j++) {
                      var h = actions[j] && actions[j].openPopupAction &&
                        actions[j].openPopupAction.popup &&
                        actions[j].openPopupAction.popup.multiPageMenuRenderer &&
                        actions[j].openPopupAction.popup.multiPageMenuRenderer.header &&
                        actions[j].openPopupAction.popup.multiPageMenuRenderer.header.activeAccountHeaderRenderer;
                      if (h) { header = h; break; }
                    }
                    if (header) {
                      var accName = (header.accountName && header.accountName.runs && header.accountName.runs[0] && header.accountName.runs[0].text) || '';
                      var accEmail = (header.email && header.email.runs && header.email.runs[0] && header.email.runs[0].text) ||
                        (header.channelHandle && header.channelHandle.runs && header.channelHandle.runs[0] && header.channelHandle.runs[0].text) || '';
                      var thumbs = (header.accountPhoto && header.accountPhoto.thumbnails) || [];
                      var accPic = thumbs.length ? (thumbs[thumbs.length - 1].url || '') : '';
                      window.__archysAccountMeta = {
                        name: accName,
                        email: accEmail,
                        picture: accPic,
                        done: true
                      };
                      return;
                    }
                  }
                } catch (err) {}
                window.__archysAccountMeta = { done: true };
              })();
            }

            if (window.__archysAccountMeta) {
              if (window.__archysAccountMeta.name) name = window.__archysAccountMeta.name;
              if (window.__archysAccountMeta.email) email = window.__archysAccountMeta.email;
              if (window.__archysAccountMeta.picture) picture = window.__archysAccountMeta.picture;
            }

            return JSON.stringify({
              loggedIn: loggedIn,
              email: email,
              name: name,
              picture: picture,
              accountKey: accountKey,
              cookie: cookie,
              sapisid: sapisid,
              visitorData: visitorData,
              accountMetaDone: !!(window.__archysAccountMeta && window.__archysAccountMeta.done)
            });
          } catch (e) {
            return JSON.stringify({ loggedIn: false });
          }
        })();
      ''');

      var str = raw.toString().trim();
      if (str.startsWith('"') && str.endsWith('"')) {
        final first = jsonDecode(str);
        if (first is String) str = first;
      }
      final decoded = jsonDecode(str);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return const {'loggedIn': false};
  }

  Future<void> _inspectYtmSessionAndMaybeComplete() async {
    if (_completedOnce || _completing) return;
    // Allow YouTube Music scripts brief moment to hydrate ytcfg after redirect
    await Future<void>.delayed(const Duration(milliseconds: 550));
    if (!mounted || _completedOnce || _completing) return;

    var meta = await _extractAccountMeta();
    if (meta['loggedIn'] == true) {
      for (var i = 0; i < 4 && meta['accountMetaDone'] != true; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        if (!mounted || _completedOnce || _completing) return;
        meta = await _extractAccountMeta();
      }
      await _finalizeLogin(
        email: (meta['email'] ?? '').toString(),
        name: (meta['name'] ?? '').toString(),
        picture: (meta['picture'] ?? '').toString(),
        accountKey: (meta['accountKey'] ?? '').toString(),
        cookie: (meta['cookie'] ?? '').toString(),
        sapisid: (meta['sapisid'] ?? '').toString(),
        visitorData: (meta['visitorData'] ?? '').toString(),
      );
    }
  }

  Future<void> _finalizeLogin({
    String? email,
    String? name,
    String? picture,
    String? accountKey,
    String? cookie,
    String? sapisid,
    String? visitorData,
  }) async {
    if (_completing || _completedOnce) return;
    setState(() => _completing = true);
    _completedOnce = true;

    try {
      await ref.read(authProvider.notifier).completeYouTubeMusicLogin(
            email: email,
            name: name,
            picture: picture,
            accountKey: accountKey,
            cookie: cookie,
            sapisid: sapisid,
            visitorData: visitorData,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Berhasil masuk dengan YouTube Music')),
      );
      if (widget.popOnComplete) {
        Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) setState(() => _completing = false);
    }
  }

  Future<void> _manualConfirm() async {
    var meta = await _extractAccountMeta();
    if (meta['accountMetaDone'] != true) {
      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (!mounted) return;
      meta = await _extractAccountMeta();
    }
    await _finalizeLogin(
      email: (meta['email'] ?? '').toString(),
      name: (meta['name'] ?? '').toString(),
      picture: (meta['picture'] ?? '').toString(),
      accountKey: (meta['accountKey'] ?? '').toString(),
      cookie: (meta['cookie'] ?? '').toString(),
      sapisid: (meta['sapisid'] ?? '').toString(),
      visitorData: (meta['visitorData'] ?? '').toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final bg = AppColors.bgOf(context);
    final ink = AppColors.inkOf(context);
    final border = AppColors.borderOf(context);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        leading: IconButton(
          icon: Icon(CupertinoIcons.chevron_back, color: ink),
          onPressed: () => Navigator.of(context).pop(false),
        ),
        title: Row(
          children: [
            const YouTubeMusicLogoIcon(size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Masuk ke YouTube Music',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 19.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.35,
                  color: ink,
                ),
              ),
            ),
          ],
        ),
        actions: [
          if (_onYtmDomain)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: TextButton(
                onPressed: _completing ? null : _manualConfirm,
                child: _completing
                    ? const CupertinoActivityIndicator(radius: 9)
                    : const Text(
                        'Selesai',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.iosBlue,
                        ),
                      ),
              ),
            ),
        ],
        bottom: _progress < 0.99
            ? PreferredSize(
                preferredSize: const Size.fromHeight(2.5),
                child: LinearProgressIndicator(
                  value: _progress,
                  minHeight: 2.5,
                  color: AppColors.ytRed,
                  backgroundColor: border.withAlpha(80),
                ),
              )
            : null,
      ),
      body: SubscreenMiniPlayerLayer(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          child: ClipPath.shape(
            shape: ContinuousRectangleBorder(
              borderRadius: BorderRadius.circular(58),
            ),
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: isDark ? const Color(0xFF141820) : Colors.white,
                shape: ContinuousRectangleBorder(
                  borderRadius: BorderRadius.circular(58),
                  side: BorderSide(
                    color: border.withAlpha(isDark ? 95 : 150),
                    width: 0.9,
                  ),
                ),
              ),
              child: WebViewWidget(controller: _controller),
            ),
          ),
        ),
      ),
    );
  }
}
