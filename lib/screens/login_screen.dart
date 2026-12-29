import 'package:flutter/material.dart';
import '../services/auth_service.dart';

class LoginScreen extends StatefulWidget {
  final VoidCallback onLoginSuccess;
  const LoginScreen({super.key, required this.onLoginSuccess});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const _navy = Color(0xFF0F1E3A);
  static const _gold = Color(0xFFC9A227);
  static const _border = Color(0xFFE2E8F0);

  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  String? _errorMsg;

  @override
  void dispose() {
    _userCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _errorMsg = null;
    });
    final res = await AuthService.instance.login(_userCtrl.text, _passCtrl.text);
    if (!mounted) return;
    setState(() => _loading = false);
    if (res.ok) {
      widget.onLoginSuccess();
    } else {
      setState(() => _errorMsg = res.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _border),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                      decoration: const BoxDecoration(
                        color: _navy,
                        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 78,
                            height: 78,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.black,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: _gold, width: 2),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.asset(
                                'assets/images/logo_spb.jpg',
                                fit: BoxFit.cover,
                                errorBuilder: (ctx, err, st) => const Icon(Icons.business, color: _gold, size: 36),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'CV SURYAMAN PUTRA BANTARDAWA',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Sistem Manajemen Unit, Modal & Piutang',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: _gold, fontSize: 11.5, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Masuk ke Aplikasi',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _navy),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Gunakan akun yang terdaftar untuk mengakses data Anda.',
                            style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
                          ),
                          const SizedBox(height: 18),
                          TextField(
                            controller: _userCtrl,
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              labelText: 'Username',
                              prefixIcon: const Icon(Icons.person_outline, size: 20),
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _passCtrl,
                            obscureText: _obscure,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(Icons.lock_outline, size: 20),
                              suffixIcon: IconButton(
                                icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
                                onPressed: () => setState(() => _obscure = !_obscure),
                              ),
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                          if (_errorMsg != null) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFFFECACA)),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.error_outline, color: Color(0xFFDC2626), size: 18),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _errorMsg!,
                                      style: const TextStyle(fontSize: 12.5, color: Color(0xFF991B1B)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          FilledButton.icon(
                            onPressed: _loading ? null : _submit,
                            style: FilledButton.styleFrom(
                              backgroundColor: _navy,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: _loading
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : const Icon(Icons.login_rounded, color: _gold, size: 20),
                            label: Text(
                              _loading ? 'Memverifikasi...' : 'MASUK APLIKASI',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LicenseLockScreen extends StatefulWidget {
  final AuthGateState state;
  final AuthSession session;
  final VoidCallback onUnlocked;
  final VoidCallback onLoggedOut;

  const LicenseLockScreen({
    super.key,
    required this.state,
    required this.session,
    required this.onUnlocked,
    required this.onLoggedOut,
  });

  @override
  State<LicenseLockScreen> createState() => _LicenseLockScreenState();
}

class _LicenseLockScreenState extends State<LicenseLockScreen> {
  static const _navy = Color(0xFF0F1E3A);
  static const _gold = Color(0xFFC9A227);

  bool _checking = false;
  String? _statusMsg;

  String get _title {
    switch (widget.state) {
      case AuthGateState.expired:
        return 'Masa Aktif Berakhir';
      case AuthGateState.suspended:
        return 'Akun Dinonaktifkan';
      case AuthGateState.deviceRevoked:
        return 'Perangkat Direset Admin';
      case AuthGateState.clockTampered:
        return 'Jam Perangkat Tidak Sesuai';
      case AuthGateState.offlineGraceExpired:
        return 'Verifikasi Internet Diperlukan';
      default:
        return 'Akses Terkunci';
    }
  }

  String get _description {
    switch (widget.state) {
      case AuthGateState.clockTampered:
        return 'Tanggal/jam perangkat terdeteksi dimundurkan. Perbaiki jam otomatis perangkat lalu hubungkan internet untuk verifikasi ulang.';
      case AuthGateState.offlineGraceExpired:
        return 'Aplikasi sudah digunakan secara offline lebih dari 3 hari. Hubungkan internet sebentar lalu tekan "Cek Ulang Status" untuk melanjutkan.';
      case AuthGateState.deviceRevoked:
        return 'Perangkat ini telah dilepas oleh Admin. Silakan klik "Ganti Akun / Login Ulang" untuk masuk kembali.';
      default:
        return widget.session.pesanBlokir.isNotEmpty
            ? widget.session.pesanBlokir
            : 'Masa aktif sewa aplikasi telah berakhir. Hubungi Admin untuk perpanjangan. Seluruh data lokal Anda tetap aman.';
    }
  }

  Future<void> _recheckOnline() async {
    setState(() {
      _checking = true;
      _statusMsg = null;
    });
    final res = await AuthService.instance.verifySessionOnline();
    if (!mounted) return;
    setState(() => _checking = false);

    if (res == null) {
      setState(() => _statusMsg = 'Tidak dapat terhubung ke server. Pastikan koneksi internet aktif.');
      return;
    }
    if (res.ok) {
      widget.onUnlocked();
    } else {
      setState(() => _statusMsg = res.message.isNotEmpty ? res.message : 'Status akun masih terkunci.');
    }
  }

  Future<void> _logout() async {
    await AuthService.instance.logout();
    if (!mounted) return;
    widget.onLoggedOut();
  }

  @override
  Widget build(BuildContext context) {
    final isWarning = widget.state == AuthGateState.offlineGraceExpired ||
        widget.state == AuthGateState.clockTampered;
    final accent = isWarning ? const Color(0xFFD97706) : const Color(0xFFDC2626);

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isWarning ? Icons.wifi_tethering_error_rounded : Icons.lock_clock_rounded,
                        size: 42,
                        color: accent,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: _navy),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _description,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade700, height: 1.45),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        children: [
                          Text(
                            'Akun: ${widget.session.username}  |  Batas Aktif: ${widget.session.batasAktif.isEmpty ? '-' : widget.session.batasAktif}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _navy),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Data lokal Anda tetap tersimpan aman di perangkat ini.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    ),
                    if (_statusMsg != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _statusMsg!,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: accent, fontWeight: FontWeight.w600),
                      ),
                    ],
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _checking ? null : _recheckOnline,
                        style: FilledButton.styleFrom(
                          backgroundColor: _navy,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: _checking
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.refresh_rounded, color: _gold, size: 19),
                        label: Text(
                          _checking ? 'Memeriksa Server...' : 'Cek Ulang Status (Online)',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _logout,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _navy,
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.logout_rounded, size: 18),
                        label: const Text('Ganti Akun / Login Ulang'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}