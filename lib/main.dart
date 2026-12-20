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
import 'services/gdrive_sync_service.dart';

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
    return MaterialApp(
      title: 'APK Jajang',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const MainShell(),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;
  final ValueNotifier<bool> _showFormUnitNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<int> _refreshTrigger = ValueNotifier<int>(0);

  late final List<Widget> _pages;

  final List<String> _titles = const [
    'Unit, Modal & Jual',
    'Piutang / Non-Lunas',
    'Foto Bukti (Auto-Compress)',
    'Stok Barang / Part',
    'Kas & Operasional',
    'Laporan & Rekap',
  ];

  void _onDataChanged() {
    _refreshTrigger.value++;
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
    _refreshTrigger.dispose();
    super.dispose();
  }

  void _openBackupSheet() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Auto-Backup GDrive')),
          body: SyncBackupScreen(refreshTrigger: _refreshTrigger),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 800;
    final bodyStack = IndexedStack(index: _selectedIndex, children: _pages);

    final appBar = AppBar(
      title: Text(_titles[_selectedIndex], style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
      actions: [
        if (_selectedIndex == 0)
          ValueListenableBuilder<bool>(
            valueListenable: _showFormUnitNotifier,
            builder: (context, isOpen, _) => Padding(
              padding: const EdgeInsets.only(right: 6),
              child: FilledButton.icon(
                onPressed: () => _showFormUnitNotifier.value = !isOpen,
                icon: Icon(isOpen ? Icons.close : Icons.add, size: 18),
                label: Text(isOpen ? 'Tutup' : 'Unit Baru'),
              ),
            ),
          ),
        IconButton(
          tooltip: 'Auto-Backup GDrive',
          icon: const Icon(Icons.cloud_done_outlined),
          onPressed: _openBackupSheet,
        ),
      ],
    );

    if (isWide) {
      return Scaffold(
        appBar: appBar,
        body: Row(
          children: [
            NavigationRail(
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
            const VerticalDivider(width: 1),
            Expanded(child: bodyStack),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: appBar,
      body: bodyStack,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (i) => setState(() => _selectedIndex = i),
        type: BottomNavigationBarType.fixed,
        selectedFontSize: 11,
        unselectedFontSize: 10,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.inventory_2_outlined), label: 'Unit'),
          BottomNavigationBarItem(icon: Icon(Icons.credit_score_outlined), label: 'Piutang'),
          BottomNavigationBarItem(icon: Icon(Icons.photo_library_outlined), label: 'Foto'),
          BottomNavigationBarItem(icon: Icon(Icons.category_outlined), label: 'Stok'),
          BottomNavigationBarItem(icon: Icon(Icons.account_balance_outlined), label: 'Kas'),
          BottomNavigationBarItem(icon: Icon(Icons.bar_chart), label: 'Laporan'),
        ],
      ),
    );
  }
}