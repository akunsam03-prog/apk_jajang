import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../db/database_helper.dart';
import '../db/web_local_store.dart';

typedef DbRowMap = Map<String, Object?>;

enum AuthGateState {
  unauthenticated,
  active,
  expired,
  suspended,
  deviceRevoked,
  clockTampered,
  offlineGraceExpired,
}

class AuthSession {
  final String deviceId;
  final String username;
  final String fitur;
  final String accountStatus;
  final String batasAktif;
  final String pesanBlokir;
  final String lastVerifiedServerTime;
  final String lastVerifiedLocalTime;
  final bool isLoggedIn;

  const AuthSession({
    required this.deviceId,
    required this.username,
    required this.fitur,
    required this.accountStatus,
    required this.batasAktif,
    required this.pesanBlokir,
    required this.lastVerifiedServerTime,
    required this.lastVerifiedLocalTime,
    required this.isLoggedIn,
  });

  bool get isAdmin => fitur.toUpperCase().contains('ADMIN');

  int get remainingDays {
    if (batasAktif.isEmpty) return 0;
    final parsed = DateTime.tryParse(batasAktif);
    if (parsed == null) return 0;
    final endOfDay = DateTime(parsed.year, parsed.month, parsed.day, 23, 59, 59);
    final diff = endOfDay.difference(DateTime.now()).inDays;
    return diff < 0 ? 0 : diff;
  }

  DbRowMap toMap() => {
        'id': 1,
        'device_id': deviceId,
        'username': username,
        'fitur': fitur,
        'account_status': accountStatus,
        'batas_aktif': batasAktif,
        'pesan_blokir': pesanBlokir,
        'last_verified_server_time': lastVerifiedServerTime,
        'last_verified_local_time': lastVerifiedLocalTime,
        'is_logged_in': isLoggedIn ? 1 : 0,
      };

  factory AuthSession.fromMap(DbRowMap m) => AuthSession(
        deviceId: (m['device_id'] ?? '').toString(),
        username: (m['username'] ?? '').toString(),
        fitur: (m['fitur'] ?? 'ALL').toString(),
        accountStatus: (m['account_status'] ?? '').toString(),
        batasAktif: (m['batas_aktif'] ?? '').toString(),
        pesanBlokir: (m['pesan_blokir'] ?? '').toString(),
        lastVerifiedServerTime: (m['last_verified_server_time'] ?? '').toString(),
        lastVerifiedLocalTime: (m['last_verified_local_time'] ?? '').toString(),
        isLoggedIn: (m['is_logged_in'] ?? 0) == 1 || m['is_logged_in'] == true,
      );
}

class AuthResult {
  final bool ok;
  final AuthGateState state;
  final String message;
  final AuthSession? session;

  const AuthResult({
    required this.ok,
    required this.state,
    required this.message,
    this.session,
  });
}

class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  static const String webAppUrl =
      'https://script.google.com/macros/s/AKfycbyVjfVWl_xqUX4W5decGmyFASrOHK0hGOBPRomF-joheDktPiqEKYT7YrNlrH9-O4nd_A/exec';
  static const String _webSessionKey = 'spb_web_session_v1';
  static const int offlineGraceHours = 72; // 3 hari
  static const int clockTamperToleranceHours = 2;

  AuthSession? _webSession;
  AuthSession? _cachedSession;

  AuthSession? get currentSession => _cachedSession;
  bool get isAdmin => _cachedSession?.isAdmin ?? false;

  String get platformLabel {
    if (kIsWeb) return 'PWA Web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'Android APK';
      case TargetPlatform.windows:
        return 'Windows EXE';
      case TargetPlatform.iOS:
        return 'iOS';
      case TargetPlatform.macOS:
        return 'macOS';
      case TargetPlatform.linux:
        return 'Linux';
      case TargetPlatform.fuchsia:
        return 'Fuchsia';
    }
  }

  String _generateDeviceId() {
    final prefix = kIsWeb
        ? 'WEB'
        : (defaultTargetPlatform == TargetPlatform.windows ? 'WIN' : 'AND');
    final rng = Random();
    final randHex = List.generate(6, (_) => rng.nextInt(16).toRadixString(16)).join().toUpperCase();
    final ts = DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase();
    return '$prefix-$ts-$randHex';
  }

  Future<void> _ensureTable() async {
    if (kIsWeb) return;
    final db = await DatabaseHelper.instance.database;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_session (
        id INTEGER PRIMARY KEY,
        device_id TEXT NOT NULL,
        username TEXT NOT NULL DEFAULT '',
        fitur TEXT NOT NULL DEFAULT 'ALL',
        account_status TEXT NOT NULL DEFAULT '',
        batas_aktif TEXT NOT NULL DEFAULT '',
        pesan_blokir TEXT NOT NULL DEFAULT '',
        last_verified_server_time TEXT NOT NULL DEFAULT '',
        last_verified_local_time TEXT NOT NULL DEFAULT '',
        is_logged_in INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  Future<AuthSession> loadSession() async {
    if (kIsWeb) {
      if (_webSession == null) {
        final saved = await WebLocalStore.loadJsonMap(_webSessionKey);
        if (saved != null) {
          _webSession = AuthSession.fromMap(saved);
        }
      }
      if (_webSession == null || _webSession!.deviceId.isEmpty) {
        final prev = _webSession;
        _webSession = AuthSession(
          deviceId: _generateDeviceId(),
          username: prev?.username ?? '',
          fitur: prev?.fitur ?? 'ALL',
          accountStatus: prev?.accountStatus ?? '',
          batasAktif: prev?.batasAktif ?? '',
          pesanBlokir: prev?.pesanBlokir ?? '',
          lastVerifiedServerTime: prev?.lastVerifiedServerTime ?? '',
          lastVerifiedLocalTime: prev?.lastVerifiedLocalTime ?? '',
          isLoggedIn: prev?.isLoggedIn ?? false,
        );
        await WebLocalStore.saveJsonMap(_webSessionKey, _webSession!.toMap());
      }
      _cachedSession = _webSession;
      return _webSession!;
    }

    await _ensureTable();
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('app_session', where: 'id = 1', limit: 1);
    if (rows.isEmpty) {
      final fresh = AuthSession(
        deviceId: _generateDeviceId(),
        username: '',
        fitur: 'ALL',
        accountStatus: '',
        batasAktif: '',
        pesanBlokir: '',
        lastVerifiedServerTime: '',
        lastVerifiedLocalTime: '',
        isLoggedIn: false,
      );
      await db.insert('app_session', fresh.toMap());
      _cachedSession = fresh;
      return fresh;
    }

    var session = AuthSession.fromMap(rows.first);
    if (session.deviceId.isEmpty) {
      session = AuthSession(
        deviceId: _generateDeviceId(),
        username: session.username,
        fitur: session.fitur,
        accountStatus: session.accountStatus,
        batasAktif: session.batasAktif,
        pesanBlokir: session.pesanBlokir,
        lastVerifiedServerTime: session.lastVerifiedServerTime,
        lastVerifiedLocalTime: session.lastVerifiedLocalTime,
        isLoggedIn: session.isLoggedIn,
      );
      await _saveSession(session);
    }
    _cachedSession = session;
    return session;
  }

  Future<void> _saveSession(AuthSession session) async {
    _cachedSession = session;
    if (kIsWeb) {
      _webSession = session;
      await WebLocalStore.saveJsonMap(_webSessionKey, session.toMap());
      return;
    }
    await _ensureTable();
    final db = await DatabaseHelper.instance.database;
    final existing = await db.query('app_session', where: 'id = 1', limit: 1);
    if (existing.isEmpty) {
      await db.insert('app_session', session.toMap());
    } else {
      await db.update('app_session', session.toMap(), where: 'id = 1');
    }
  }

  AuthGateState evaluateLocalSession(AuthSession s) {
    if (!s.isLoggedIn || s.username.isEmpty) {
      return AuthGateState.unauthenticated;
    }

    final st = s.accountStatus.toUpperCase();
    if (st == 'DEVICE_REVOKED') return AuthGateState.deviceRevoked;
    if (st == 'EXPIRED') return AuthGateState.expired;
    if (st.isNotEmpty && st != 'AKTIF') return AuthGateState.suspended;

    final nowUtc = DateTime.now().toUtc();

    if (s.lastVerifiedServerTime.isNotEmpty) {
      final lastServer = DateTime.tryParse(s.lastVerifiedServerTime)?.toUtc();
      if (lastServer != null &&
          nowUtc.isBefore(lastServer.subtract(const Duration(hours: clockTamperToleranceHours)))) {
        return AuthGateState.clockTampered;
      }
    }

    if (s.batasAktif.isNotEmpty) {
      final parsed = DateTime.tryParse(s.batasAktif);
      if (parsed != null) {
        final endOfDay = DateTime(parsed.year, parsed.month, parsed.day, 23, 59, 59);
        if (DateTime.now().isAfter(endOfDay)) {
          return AuthGateState.expired;
        }
      }
    }

    if (s.lastVerifiedLocalTime.isNotEmpty) {
      final lastLocal = DateTime.tryParse(s.lastVerifiedLocalTime)?.toUtc();
      if (lastLocal != null && nowUtc.difference(lastLocal).inHours >= offlineGraceHours) {
        return AuthGateState.offlineGraceExpired;
      }
    }

    return AuthGateState.active;
  }

  Future<JsonMap> _postToAppsScript(JsonMap body) async {
    final uri = Uri.parse(webAppUrl);
    final res = await http
        .post(
          uri,
          headers: const {'Content-Type': 'text/plain; charset=utf-8'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 20));

    String rawBody = res.body;
    if (res.statusCode == 302 || res.statusCode == 301 || res.statusCode == 307) {
      final loc = res.headers['location'];
      if (loc != null && loc.isNotEmpty) {
        final follow = await http.get(Uri.parse(loc)).timeout(const Duration(seconds: 20));
        rawBody = follow.body;
      }
    } else if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Server HTTP ${res.statusCode}');
    }

    final decoded = jsonDecode(rawBody);
    if (decoded is JsonMap) return decoded;
    throw Exception('Format respons server tidak valid.');
  }

  Future<AuthResult> login(String username, String password) async {
    final cleanUser = username.trim();
    if (cleanUser.isEmpty || password.isEmpty) {
      return const AuthResult(
        ok: false,
        state: AuthGateState.unauthenticated,
        message: 'Username dan password wajib diisi.',
      );
    }

    final current = await loadSession();
    try {
      final resp = await _postToAppsScript({
        'action': 'login',
        'name': cleanUser,
        'pw': password,
        'device_id': current.deviceId,
        'platform': platformLabel,
      });

      final status = (resp['status'] ?? '').toString();
      final code = (resp['code'] ?? '').toString();
      final msg = (resp['message'] ?? 'Login gagal.').toString();

      if (status == 'ok') {
        final nowIso = DateTime.now().toUtc().toIso8601String();
        final updated = AuthSession(
          deviceId: current.deviceId,
          username: (resp['name'] ?? cleanUser).toString(),
          fitur: (resp['fitur'] ?? 'ALL').toString(),
          accountStatus: (resp['account_status'] ?? 'AKTIF').toString(),
          batasAktif: (resp['batas_aktif'] ?? '').toString(),
          pesanBlokir: (resp['pesan_blokir'] ?? '').toString(),
          lastVerifiedServerTime: (resp['server_time'] ?? nowIso).toString(),
          lastVerifiedLocalTime: nowIso,
          isLoggedIn: true,
        );
        await _saveSession(updated);
        return AuthResult(
          ok: true,
          state: AuthGateState.active,
          message: 'Selamat datang, ${updated.username}!',
          session: updated,
        );
      }

      if (status == 'blocked') {
        final blockedState = code == 'EXPIRED' ? AuthGateState.expired : AuthGateState.suspended;
        return AuthResult(ok: false, state: blockedState, message: msg);
      }

      return AuthResult(ok: false, state: AuthGateState.unauthenticated, message: msg);
    } catch (e) {
      return AuthResult(
        ok: false,
        state: AuthGateState.unauthenticated,
        message: 'Gagal terhubung ke server. Periksa koneksi internet Anda lalu coba lagi.',
      );
    }
  }

  Future<AuthResult?> verifySessionOnline() async {
    final current = await loadSession();
    if (!current.isLoggedIn || current.username.isEmpty) {
      return const AuthResult(
        ok: false,
        state: AuthGateState.unauthenticated,
        message: 'Belum login.',
      );
    }

    try {
      final resp = await _postToAppsScript({
        'action': 'verify_session',
        'name': current.username,
        'device_id': current.deviceId,
        'platform': platformLabel,
      });

      final status = (resp['status'] ?? '').toString();
      final code = (resp['code'] ?? '').toString();
      final msg = (resp['message'] ?? '').toString();
      final nowIso = DateTime.now().toUtc().toIso8601String();

      if (status == 'ok') {
        final updated = AuthSession(
          deviceId: current.deviceId,
          username: (resp['name'] ?? current.username).toString(),
          fitur: (resp['fitur'] ?? current.fitur).toString(),
          accountStatus: (resp['account_status'] ?? 'AKTIF').toString(),
          batasAktif: (resp['batas_aktif'] ?? current.batasAktif).toString(),
          pesanBlokir: (resp['pesan_blokir'] ?? current.pesanBlokir).toString(),
          lastVerifiedServerTime: (resp['server_time'] ?? nowIso).toString(),
          lastVerifiedLocalTime: nowIso,
          isLoggedIn: true,
        );
        await _saveSession(updated);
        return AuthResult(
          ok: true,
          state: AuthGateState.active,
          message: 'Masa aktif terverifikasi.',
          session: updated,
        );
      }

      if (status == 'blocked') {
        final newStatus = code == 'DEVICE_REVOKED'
            ? 'DEVICE_REVOKED'
            : (code == 'EXPIRED' ? 'EXPIRED' : 'SUSPEND');
        final updated = AuthSession(
          deviceId: current.deviceId,
          username: current.username,
          fitur: current.fitur,
          accountStatus: newStatus,
          batasAktif: (resp['batas_aktif'] ?? current.batasAktif).toString(),
          pesanBlokir: msg.isNotEmpty ? msg : current.pesanBlokir,
          lastVerifiedServerTime: (resp['server_time'] ?? nowIso).toString(),
          lastVerifiedLocalTime: nowIso,
          isLoggedIn: true,
        );
        await _saveSession(updated);
        final state = code == 'DEVICE_REVOKED'
            ? AuthGateState.deviceRevoked
            : (code == 'EXPIRED' ? AuthGateState.expired : AuthGateState.suspended);
        return AuthResult(ok: false, state: state, message: updated.pesanBlokir, session: updated);
      }

      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> logout() async {
    final current = await loadSession();
    final cleared = AuthSession(
      deviceId: current.deviceId,
      username: '',
      fitur: 'ALL',
      accountStatus: '',
      batasAktif: '',
      pesanBlokir: '',
      lastVerifiedServerTime: '',
      lastVerifiedLocalTime: '',
      isLoggedIn: false,
    );
    await _saveSession(cleared);
  }
}