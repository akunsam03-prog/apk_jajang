import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'screens/unit_demo_screen.dart';
import 'screens/piutang_screen.dart';
import 'screens/foto_bukti_screen.dart';
import 'screens/stok_part_screen.dart';
import 'screens/kas_operasional_screen.dart';
import 'screens/laporan_screen.dart';
import 'screens/other_menus_screen.dart';
import 'screens/login_screen.dart';
import 'services/auth_service.dart';
import 'services/gdrive_sync_service.dart';

const Color kNavyPrimary = Color(0xFF0F1E3A);
const Color kGoldAccent = Color(0xFFC9A227);
const Color kBgLight = Color(0xFFF4F6FA);
const Color kBorderSubtle = Color(0xFFE2E8F0);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.macOS)) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  runApp(const ApkJajangApp());
}

class ApkJajangApp extends StatelessWidget {
  const ApkJajangApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: kNavyPrimary,
      primary: kNavyPrimary,
      secondary: kGoldAccent,
      surface: Colors.white,
    );

    return MaterialApp(
      title: 'CV SPB',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        scaffoldBackgroundColor: kBgLight,
        appBarTheme: const AppBarTheme(
          backgroundColor: kNavyPrimary,
          foregroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 1,
          centerTitle: false,
          iconTheme: IconThemeData(color: Colors.white),
          titleTextStyle: TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: kBorderSubtle, width: 1),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF8FAFC),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: kBorderSubtle),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: kBorderSubtle),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: kNavyPrimary, width: 1.5),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: kNavyPrimary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: kNavyPrimary,
            side: const BorderSide(color: kBorderSubtle, width: 1.2),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
          ),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: Colors.white,
          selectedColor: const Color(0xFFE6ECF7),
          side: const BorderSide(color: kBorderSubtle),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kNavyPrimary),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        ),
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: Colors.white,
          selectedItemColor: kNavyPrimary,
          unselectedItemColor: Color(0xFF64748B),
          elevation: 8,
          type: BottomNavigationBarType.fixed,
          selectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          unselectedLabelStyle: TextStyle(fontSize: 10, fontWeight: FontWeight.w500),
        ),
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _checking = true;
  AuthGateState _gateState = AuthGateState.unauthenticated;
  AuthSession? _session;

  @override
  void initState() {
    super.initState();
    _initAuth();
  }

  Future<void> _initAuth() async {
    final session = await AuthService.instance.loadSession();
    final localState = AuthService.instance.evaluateLocalSession(session);
    if (!mounted) return;
    setState(() {
      _session = session;
      _gateState = localState;
      _checking = false;
    });

    // Jika sedang aktif secara lokal, verifikasi ulang diam-diam di background saat ada internet
    if (localState == AuthGateState.active) {
      final onlineRes = await AuthService.instance.verifySessionOnline();
      if (!mounted || onlineRes == null) return;
      final refreshed = onlineRes.session ?? await AuthService.instance.loadSession();
      if (!mounted) return;
      setState(() {
        _session = refreshed;
        _gateState = onlineRes.ok ? AuthGateState.active : onlineRes.state;
      });
    }
  }

  Future<void> _handleLoggedOut() async {
    final session = await AuthService.instance.loadSession();
    if (!mounted) return;
    setState(() {
      _session = session;
      _gateState = AuthGateState.unauthenticated;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(
        backgroundColor: kNavyPrimary,
        body: Center(
          child: CircularProgressIndicator(color: kGoldAccent),
        ),
      );
    }

    if (_gateState == AuthGateState.unauthenticated || _session == null) {
      return LoginScreen(onLoginSuccess: _initAuth);
    }

    if (_gateState != AuthGateState.active) {
      return LicenseLockScreen(
        state: _gateState,
        session: _session!,
        onUnlocked: _initAuth,
        onLoggedOut: _handleLoggedOut,
      );
    }

    return MainShell(
      session: _session!,
      onLoggedOut: _handleLoggedOut,
    );
  }
}

class MainShell extends StatefulWidget {
  final AuthSession session;
  final VoidCallback onLoggedOut;

  const MainShell({
    super.key,
    required this.session,
    required this.onLoggedOut,
  });

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;
  final ValueNotifier<bool> _showFormUnitNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<int> _addPiutangTrigger = ValueNotifier<int>(0);
  final ValueNotifier<int> _refreshTrigger = ValueNotifier<int>(0);

  late final List<Widget> _pages;

  final List<String> _titles = const [
    'Unit, Modal & Jual',
    'Piutang / Non-Lunas',
    'Foto Bukti',
    'Stok Barang / Part',
    'Kas & Operasional',
    'Laporan & Rekap',
  ];

  void _onDataChanged() {
    _refreshTrigger.value++;
    // Auto-backup tetap berjalan diam-diam di background untuk semua user
    GDriveSyncService.triggerAutoBackup();
  }

  @override
  void initState() {
    super.initState();
    GDriveSyncService.startHourlyAutoSync(onDone: () => _refreshTrigger.value++);
    _pages = [
      RepaintBoundary(
        child: UnitDemoScreen(
          showFormNotifier: _showFormUnitNotifier,
          onDataChanged: _onDataChanged,
        ),
      ),
      RepaintBoundary(
        child: PiutangScreen(
          refreshTrigger: _refreshTrigger,
          addTrigger: _addPiutangTrigger,
          onDataChanged: _onDataChanged,
        ),
      ),
      RepaintBoundary(child: FotoBuktiScreen(refreshTrigger: _refreshTrigger)),
      RepaintBoundary(child: StokPartScreen(refreshTrigger: _refreshTrigger, onDataChanged: _onDataChanged)),
      RepaintBoundary(child: KasOperasionalScreen(refreshTrigger: _refreshTrigger, onDataChanged: _onDataChanged)),
      RepaintBoundary(child: LaporanScreen(refreshTrigger: _refreshTrigger)),
    ];
  }

  @override
  void dispose() {
    GDriveSyncService.stopHourlyAutoSync();
    _showFormUnitNotifier.dispose();
    _addPiutangTrigger.dispose();
    _refreshTrigger.dispose();
    super.dispose();
  }

  void _openBackupSheet() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Panel Diagnostik Sync (Admin)')),
          body: SyncBackupScreen(refreshTrigger: _refreshTrigger),
        ),
      ),
    );
  }

  Future<void> _showAccountDialog() async {
    final s = widget.session;
    final sisa = s.remainingDays;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: kNavyPrimary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.verified_user_outlined, color: kNavyPrimary, size: 20),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text('Info Akun & Masa Aktif', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: kNavyPrimary)),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _infoRow('Username', s.username),
            const SizedBox(height: 6),
            _infoRow('Status', s.accountStatus.isEmpty ? 'AKTIF' : s.accountStatus),
            const SizedBox(height: 6),
            _infoRow('Batas Aktif', s.batasAktif.isEmpty ? '-' : s.batasAktif),
            const SizedBox(height: 6),
            _infoRow('Sisa Masa Aktif', '$sisa hari lagi'),
            if (s.isAdmin) ...[
              const Divider(height: 20),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _openBackupSheet();
                  },
                  icon: const Icon(Icons.cloud_done_outlined, size: 17),
                  label: const Text('Panel Sync Admin'),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () async {
              Navigator.pop(ctx);
              await AuthService.instance.logout();
              widget.onLoggedOut();
            },
            icon: const Icon(Icons.logout_rounded, size: 16),
            label: const Text('Keluar'),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String val) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600)),
        Text(val, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: kNavyPrimary)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 800;
    final bodyStack = IndexedStack(index: _selectedIndex, children: _pages);

    final appBar = AppBar(
      title: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(7),
            child: Image.asset(
              'assets/images/logo_spb.jpg',
              width: 30,
              height: 30,
              fit: BoxFit.cover,
              errorBuilder: (ctx, err, st) => const SizedBox(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(_titles[_selectedIndex], overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
      actions: [
        if (_selectedIndex == 0)
          ValueListenableBuilder<bool>(
            valueListenable: _showFormUnitNotifier,
            builder: (context, isOpen, child) => Padding(
              padding: const EdgeInsets.only(right: 4),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: kGoldAccent,
                  foregroundColor: kNavyPrimary,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                ),
                onPressed: () => _showFormUnitNotifier.value = !isOpen,
                icon: Icon(isOpen ? Icons.close : Icons.add, size: 17),
                label: Text(isOpen ? 'Tutup' : 'Unit Baru', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        if (_selectedIndex == 1)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: kGoldAccent,
                foregroundColor: kNavyPrimary,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              ),
              onPressed: () => _addPiutangTrigger.value++,
              icon: const Icon(Icons.add, size: 17),
              label: const Text('Piutang', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ),
        // Ikon Akun & Masa Aktif (menggantikan ikon awan GDrive untuk user biasa)
        IconButton(
          tooltip: 'Akun (${widget.session.username})',
          icon: const Icon(Icons.account_circle_outlined),
          onPressed: _showAccountDialog,
        ),
      ],
    );

    if (isWide) {
      return Scaffold(
        appBar: appBar,
        body: Row(
          children: [
            NavigationRail(
              backgroundColor: Colors.white,
              indicatorColor: const Color(0xFFE6ECF7),
              selectedIconTheme: const IconThemeData(color: kNavyPrimary),
              selectedLabelTextStyle: const TextStyle(color: kNavyPrimary, fontWeight: FontWeight.w700, fontSize: 12),
              unselectedIconTheme: const IconThemeData(color: Color(0xFF64748B)),
              unselectedLabelTextStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 11),
              selectedIndex: _selectedIndex,
              onDestinationSelected: (i) => setState(() => _selectedIndex = i),
              labelType: NavigationRailLabelType.all,
              destinations: const [
                NavigationRailDestination(icon: Icon(Icons.inventory_2_outlined), label: Text('Unit')),
                NavigationRailDestination(icon: Icon(Icons.credit_score_outlined), label: Text('Piutang')),
                NavigationRailDestination(icon: Icon(Icons.photo_library_outlined), label: Text('Foto')),
                NavigationRailDestination(icon: Icon(Icons.category_outlined), label: Text('Stok')),
                NavigationRailDestination(icon: Icon(Icons.account_balance_outlined), label: Text('Kas')),
                NavigationRailDestination(icon: Icon(Icons.bar_chart), label: Text('Laporan')),
              ],
            ),
            const VerticalDivider(width: 1, color: kBorderSubtle),
            Expanded(child: bodyStack),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: appBar,
      body: bodyStack,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: kBorderSubtle, width: 1)),
        ),
        child: BottomNavigationBar(
          currentIndex: _selectedIndex,
          onTap: (i) => setState(() => _selectedIndex = i),
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.inventory_2_outlined), label: 'Unit'),
            BottomNavigationBarItem(icon: Icon(Icons.credit_score_outlined), label: 'Piutang'),
            BottomNavigationBarItem(icon: Icon(Icons.photo_library_outlined), label: 'Foto'),
            BottomNavigationBarItem(icon: Icon(Icons.category_outlined), label: 'Stok'),
            BottomNavigationBarItem(icon: Icon(Icons.account_balance_outlined), label: 'Kas'),
            BottomNavigationBarItem(icon: Icon(Icons.bar_chart), label: 'Laporan'),
          ],
        ),
      ),
    );
  }
}