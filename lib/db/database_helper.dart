import 'piutang_helper.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import '../models/jajang_models.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  // Penyimpanan in-memory khusus preview Chrome (Web)
  bool _webSeeded = false;
  final List<UnitModel> _webUnits = [];
  final List<ModalItem> _webModals = [];
  final List<PenjualanItem> _webSales = [];
  final List<FotoBuktiItem> _webFotos = [];
  final List<StokPartItem> _webParts = [];
  final List<KasOperasionalItem> _webKas = [];

  DatabaseHelper._init();

  void _ensureWebSeeded() {
    if (_webSeeded) return;
    _webSeeded = true;
    final now = DateTime.now().toIso8601String().substring(0, 19).replaceAll('T', ' ');
    _webUnits.addAll([
      UnitModel(
        unitId: 'UNIT-1797556365980',
        noUnit: '001',
        namaUnit: 'canter',
        namaProyek: 'Mobil Bekas canter',
        tanggalMasuk: '2026-12-18',
        statusUnit: 'Aktif',
        catatan: '',
        updatedAt: '2026-12-18 09:12:45',
      ),
    ]);
    _webModals.addAll([
      ModalItem(
        modalId: 'MOD-1797556365980-0',
        unitId: 'UNIT-1797556365980',
        tanggal: '2026-12-18',
        kategoriModal: 'Modal Barang',
        deskripsi: '',
        nominal: 45000000,
        updatedAt: '2026-12-18 09:12:45',
      ),
    ]);
    _webSales.addAll([
      PenjualanItem(
        jualId: 'JUAL-1797556404847',
        unitId: 'UNIT-1797556365980',
        tanggalJual: '2026-12-18',
        jenisPenjualan: 'Jual Pisah / Eceran',
        namaItem: 'bak',
        pembeli: '81545652784',
        nominalJual: 20000000,
        metodeBayar: 'Pending / Invoice',
        statusBayar: 'BELUM BAYAR',
        noInvoice: 'INV-20261218-4847',
        updatedAt: '2026-12-18 09:13:24',
      ),
    ]);
    
    
  }

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('apk_jajang.db');
    return _database!;
  }

  Future<String> getDatabaseFilePath() async {
    if (kIsWeb) return 'Mode Preview Chrome (In-Memory Web)';
    if (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      final dir = await getApplicationSupportDirectory();
      return p.join(dir.path, 'apk_jajang.db');
    } else {
      final dbPath = await getDatabasesPath();
      return p.join(dbPath, 'apk_jajang.db');
    }
  }

  Future<Database> _initDB(String fileName) async {
    final fullPath = await getDatabaseFilePath();
    return await openDatabase(
      fullPath,
      version: 3,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 3) {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS foto_bukti (
        foto_id TEXT PRIMARY KEY,
        tipe_bukti TEXT NOT NULL,
        unit_id TEXT NOT NULL,
        ref_id TEXT DEFAULT '',
        nama_file_otomatis TEXT NOT NULL,
        tanggal_upload TEXT NOT NULL,
        ukuran_kb INTEGER NOT NULL DEFAULT 0,
        image_base64 TEXT NOT NULL,
        gdrive_folder_id TEXT NOT NULL,
        catatan TEXT DEFAULT '',
        sync_status TEXT NOT NULL DEFAULT 'PENDING'
      )
    ''');
    }
    if (oldVersion < 2) {
      try {
        await db.execute("ALTER TABLE penjualan_unit ADD COLUMN status_bayar TEXT NOT NULL DEFAULT 'LUNAS'");
      } catch (_) {}
      try {
        await db.execute("ALTER TABLE penjualan_unit ADD COLUMN no_invoice TEXT DEFAULT ''");
      } catch (_) {}
    }
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE master_unit (
        unit_id TEXT PRIMARY KEY,
        no_unit TEXT NOT NULL,
        nama_unit TEXT NOT NULL,
        nama_proyek TEXT NOT NULL,
        tanggal_masuk TEXT NOT NULL,
        status_unit TEXT NOT NULL DEFAULT 'Aktif',
        catatan TEXT DEFAULT '',
        updated_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'PENDING'
      )
    ''');
    await db.execute('''
      CREATE TABLE rincian_modal (
        modal_id TEXT PRIMARY KEY,
        unit_id TEXT NOT NULL,
        tanggal TEXT NOT NULL,
        kategori_modal TEXT NOT NULL,
        deskripsi TEXT DEFAULT '',
        nominal REAL NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (unit_id) REFERENCES master_unit (unit_id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE penjualan_unit (
        jual_id TEXT PRIMARY KEY,
        unit_id TEXT NOT NULL,
        tanggal_jual TEXT NOT NULL,
        jenis_penjualan TEXT NOT NULL,
        nama_item TEXT NOT NULL,
        pembeli TEXT DEFAULT '',
        nominal_jual REAL NOT NULL,
        metode_bayar TEXT NOT NULL DEFAULT 'Cash',
        status_bayar TEXT NOT NULL DEFAULT 'LUNAS',
        no_invoice TEXT DEFAULT '',
        catatan TEXT DEFAULT '',
        is_deleted INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (unit_id) REFERENCES master_unit (unit_id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE stok_part (
        part_id TEXT PRIMARY KEY,
        unit_id TEXT NOT NULL,
        nama_part TEXT NOT NULL,
        kondisi TEXT DEFAULT 'Bekas Bagus',
        estimasi_harga REAL DEFAULT 0,
        status_stok TEXT DEFAULT 'Tersedia',
        jual_id_ref TEXT DEFAULT '',
        catatan TEXT DEFAULT '',
        updated_at TEXT NOT NULL,
        FOREIGN KEY (unit_id) REFERENCES master_unit (unit_id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE kas_operasional (
        kas_id TEXT PRIMARY KEY,
        tanggal TEXT NOT NULL,
        tipe_kas TEXT NOT NULL,
        kategori TEXT NOT NULL,
        unit_id_ref TEXT DEFAULT '',
        deskripsi TEXT DEFAULT '',
        nominal REAL NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE kontak_relasi (
        kontak_id TEXT PRIMARY KEY,
        nama TEXT NOT NULL,
        tipe_kontak TEXT NOT NULL,
        no_hp TEXT DEFAULT '',
        alamat TEXT DEFAULT '',
        catatan TEXT DEFAULT '',
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE sync_log (
        sync_id TEXT PRIMARY KEY,
        waktu_sync TEXT NOT NULL,
        platform TEXT NOT NULL,
        device_name TEXT NOT NULL,
        total_records INTEGER NOT NULL DEFAULT 0,
        gdrive_backup_file TEXT DEFAULT '',
        status_sync TEXT NOT NULL
      )
    ''');
        await db.execute('''
      CREATE TABLE IF NOT EXISTS foto_bukti (
        foto_id TEXT PRIMARY KEY,
        tipe_bukti TEXT NOT NULL,
        unit_id TEXT NOT NULL,
        ref_id TEXT DEFAULT '',
        nama_file_otomatis TEXT NOT NULL,
        tanggal_upload TEXT NOT NULL,
        ukuran_kb INTEGER NOT NULL DEFAULT 0,
        image_base64 TEXT NOT NULL,
        gdrive_folder_id TEXT NOT NULL,
        catatan TEXT DEFAULT '',
        sync_status TEXT NOT NULL DEFAULT 'PENDING'
      )
    ''');
    await _seedDemoData(db);
  }

  Future<void> _seedDemoData(Database db) async {
    // Demo 001 & 002 dikosongkan agar mulai bersih dari 001
    return;
  }

  Future<void> insertUnitWithModals(UnitModel unit, List<ModalItem> modals) async {
    if (kIsWeb) {
      _ensureWebSeeded();
      _webUnits.insert(0, unit);
      _webModals.addAll(modals);
      return;
    }
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert('master_unit', unit.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      for (final m in modals) {
        await txn.insert('rincian_modal', m.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<List<UnitSummary>> getAllUnitSummaries() async {
    if (kIsWeb) {
      _ensureWebSeeded();
      return _webUnits.where((u) => u.statusUnit != 'Dihapus').map((u) {
        final totMod = _webModals.where((m) => m.unitId == u.unitId && m.isDeleted == 0).fold<double>(0, (a, b) => a + b.nominal);
        final activeS = _webSales.where((s) => s.unitId == u.unitId && s.isDeleted == 0);
        final totJual = activeS.fold<double>(0, (a, b) => a + b.nominalJual);
        final totLunas = activeS.where((s) => !s.isBelumBayar).fold<double>(0, (a, b) => a + b.nominalJual);
        final totBelum = activeS.where((s) => s.isBelumBayar).fold<double>(0, (a, b) => a + b.nominalJual);
        return UnitSummary(unit: u, totalModal: totMod, totalPenjualan: totJual, totalLunas: totLunas, totalBelumBayar: totBelum);
      }).toList();
    }
    final db = await database;
    final units = await db.query('master_unit', where: "status_unit != 'Dihapus'", orderBy: 'updated_at DESC');
    final List<UnitSummary> result = [];
    for (final u in units) {
      final model = UnitModel.fromMap(u);
      final modRes = await db.rawQuery(
        'SELECT COALESCE(SUM(nominal), 0) AS total FROM rincian_modal WHERE unit_id = ? AND is_deleted = 0',
        [model.unitId],
      );
      final jualRes = await db.rawQuery(
        'SELECT COALESCE(SUM(nominal_jual), 0) AS total FROM penjualan_unit WHERE unit_id = ? AND is_deleted = 0',
        [model.unitId],
      );
      final lunasRes = await db.rawQuery(
        "SELECT COALESCE(SUM(nominal_jual), 0) AS total FROM penjualan_unit WHERE unit_id = ? AND is_deleted = 0 AND status_bayar = 'LUNAS'",
        [model.unitId],
      );
      final belumRes = await db.rawQuery(
        "SELECT COALESCE(SUM(nominal_jual), 0) AS total FROM penjualan_unit WHERE unit_id = ? AND is_deleted = 0 AND status_bayar = 'BELUM BAYAR'",
        [model.unitId],
      );
      result.add(UnitSummary(
        unit: model,
        totalModal: (modRes.first['total'] as num).toDouble(),
        totalPenjualan: (jualRes.first['total'] as num).toDouble(),
        totalLunas: (lunasRes.first['total'] as num).toDouble(),
        totalBelumBayar: (belumRes.first['total'] as num).toDouble(),
      ));
    }
    return result;
  }

  Future<List<ModalItem>> getModalsByUnit(String unitId) async {
    if (kIsWeb) {
      _ensureWebSeeded();
      return _webModals.where((m) => m.unitId == unitId && m.isDeleted == 0).toList();
    }
    final db = await database;
    final rows = await db.query('rincian_modal', where: 'unit_id = ? AND is_deleted = 0', whereArgs: [unitId], orderBy: 'updated_at ASC');
    return rows.map((e) => ModalItem.fromMap(e)).toList();
  }

  Future<void> upsertModal(ModalItem item) async {
    if (kIsWeb) {
      _ensureWebSeeded();
      final idx = _webModals.indexWhere((m) => m.modalId == item.modalId);
      if (idx >= 0) {
        _webModals[idx] = item;
      } else {
        _webModals.add(item);
      }
      return;
    }
    final db = await database;
    await db.insert('rincian_modal', item.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    await db.update('master_unit', {'sync_status': 'PENDING'}, where: 'unit_id = ?', whereArgs: [item.unitId]);
  }

  Future<void> softDeleteModal(String modalId, String unitId) async {
    if (kIsWeb) {
      _webModals.removeWhere((m) => m.modalId == modalId);
      return;
    }
    final db = await database;
    final now = DateTime.now().toIso8601String().substring(0, 19).replaceAll('T', ' ');
    await db.update('rincian_modal', {'is_deleted': 1, 'updated_at': now}, where: 'modal_id = ?', whereArgs: [modalId]);
    await db.update('master_unit', {'sync_status': 'PENDING'}, where: 'unit_id = ?', whereArgs: [unitId]);
  }

  Future<List<PenjualanItem>> getPenjualanByUnit(String unitId) async {
    if (kIsWeb) {
      _ensureWebSeeded();
      return _webSales.where((s) => s.unitId == unitId && s.isDeleted == 0).toList();
    }
    final db = await database;
    final rows = await db.query('penjualan_unit', where: 'unit_id = ? AND is_deleted = 0', whereArgs: [unitId], orderBy: 'updated_at DESC');
    return rows.map((e) => PenjualanItem.fromMap(e)).toList();
  }

  Future<List<PenjualanItem>> getAllUnpaidSales() async {
    if (kIsWeb) {
      _ensureWebSeeded();
      return _webSales.where((s) => s.isDeleted == 0 && s.isBelumBayar).toList();
    }
    final db = await database;
    final rows = await db.query(
      'penjualan_unit',
      where: "is_deleted = 0 AND status_bayar = 'BELUM BAYAR'",
      orderBy: 'updated_at DESC',
    );
    return rows.map((e) => PenjualanItem.fromMap(e)).toList();
  }

  Future<void> upsertPenjualan(PenjualanItem item) async {
    if (kIsWeb) {
      _ensureWebSeeded();
      final idx = _webSales.indexWhere((s) => s.jualId == item.jualId);
      if (idx >= 0) {
        _webSales[idx] = item;
      } else {
        _webSales.insert(0, item);
      }
      return;
    }
    final db = await database;
    await db.insert('penjualan_unit', item.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    await db.update('master_unit', {'sync_status': 'PENDING'}, where: 'unit_id = ?', whereArgs: [item.unitId]);
  }

  Future<void> markPenjualanLunas(String jualId, String unitId, String metodeBaru) async {
    final now = DateTime.now().toIso8601String().substring(0, 19).replaceAll('T', ' ');
    if (kIsWeb) {
      final idx = _webSales.indexWhere((s) => s.jualId == jualId);
      if (idx >= 0) {
        final old = _webSales[idx];
        _webSales[idx] = PenjualanItem(
          jualId: old.jualId,
          unitId: old.unitId,
          tanggalJual: old.tanggalJual,
          jenisPenjualan: old.jenisPenjualan,
          namaItem: old.namaItem,
          pembeli: old.pembeli,
          nominalJual: old.nominalJual,
          metodeBayar: metodeBaru,
          statusBayar: 'LUNAS',
          noInvoice: old.noInvoice,
          catatan: old.catatan,
          updatedAt: now,
        );
      }
      return;
    }
    final db = await database;
    await db.update(
      'penjualan_unit',
      {'status_bayar': 'LUNAS', 'metode_bayar': metodeBaru, 'updated_at': now},
      where: 'jual_id = ?',
      whereArgs: [jualId],
    );
    await db.update('master_unit', {'sync_status': 'PENDING'}, where: 'unit_id = ?', whereArgs: [unitId]);
  }

  Future<void> softDeleteUnit(String unitId) async {
    final now = DateTime.now().toIso8601String().substring(0, 19).replaceAll('T', ' ');
    if (kIsWeb) {
      final uIdx = _webUnits.indexWhere((u) => u.unitId == unitId);
      if (uIdx >= 0) {
        final u = _webUnits[uIdx];
        _webUnits[uIdx] = UnitModel(
          unitId: u.unitId,
          noUnit: u.noUnit,
          namaUnit: u.namaUnit,
          namaProyek: u.namaProyek,
          tanggalMasuk: u.tanggalMasuk,
          statusUnit: 'Dihapus',
          catatan: u.catatan,
          updatedAt: now,
        );
      }
      for (int i = 0; i < _webModals.length; i++) {
        final m = _webModals[i];
        if (m.unitId == unitId) {
          _webModals[i] = ModalItem(
            modalId: m.modalId,
            unitId: m.unitId,
            tanggal: m.tanggal,
            kategoriModal: m.kategoriModal,
            deskripsi: m.deskripsi,
            nominal: m.nominal,
            isDeleted: 1,
            updatedAt: now,
          );
        }
      }
      for (int i = 0; i < _webSales.length; i++) {
        final s = _webSales[i];
        if (s.unitId == unitId) {
          _webSales[i] = PenjualanItem(
            jualId: s.jualId,
            unitId: s.unitId,
            tanggalJual: s.tanggalJual,
            jenisPenjualan: s.jenisPenjualan,
            namaItem: s.namaItem,
            pembeli: s.pembeli,
            nominalJual: s.nominalJual,
            metodeBayar: s.metodeBayar,
            statusBayar: s.statusBayar,
            noInvoice: s.noInvoice,
            catatan: s.catatan,
            isDeleted: 1,
            updatedAt: now,
          );
        }
      }
      return;
    }
    final db = await database;
    await db.update('master_unit', {'status_unit': 'Dihapus', 'updated_at': now, 'sync_status': 'PENDING'}, where: 'unit_id = ?', whereArgs: [unitId]);
    await db.update('rincian_modal', {'is_deleted': 1, 'updated_at': now}, where: 'unit_id = ?', whereArgs: [unitId]);
    await db.update('penjualan_unit', {'is_deleted': 1, 'updated_at': now}, where: 'unit_id = ?', whereArgs: [unitId]);
  }

  Future<void> softDeletePenjualan(String jualId, String unitId) async {
    final now = DateTime.now().toIso8601String().substring(0, 19).replaceAll('T', ' ');
    if (kIsWeb) {
      final idx = _webSales.indexWhere((s) => s.jualId == jualId);
      if (idx >= 0) {
        final s = _webSales[idx];
        _webSales[idx] = PenjualanItem(
          jualId: s.jualId,
          unitId: s.unitId,
          tanggalJual: s.tanggalJual,
          jenisPenjualan: s.jenisPenjualan,
          namaItem: s.namaItem,
          pembeli: s.pembeli,
          nominalJual: s.nominalJual,
          metodeBayar: s.metodeBayar,
          statusBayar: s.statusBayar,
          noInvoice: s.noInvoice,
          catatan: s.catatan,
          isDeleted: 1,
          updatedAt: now,
        );
      }
      return;
    }
    final db = await database;
    await db.update('penjualan_unit', {'is_deleted': 1, 'updated_at': now}, where: 'jual_id = ?', whereArgs: [jualId]);
    await db.update('master_unit', {'sync_status': 'PENDING'}, where: 'unit_id = ?', whereArgs: [unitId]);
  }

  Future<int> countPendingSync() async {
    if (kIsWeb) {
      _ensureWebSeeded();
      return _webUnits.where((u) => u.syncStatus == 'PENDING').length;
    }
    final db = await database;
    final res = await db.rawQuery("SELECT COUNT(*) AS cnt FROM master_unit WHERE sync_status = 'PENDING'");
    return (res.first['cnt'] as num).toInt();
  }

  Future<void> insertFotoBukti(FotoBuktiItem item) async {
    if (kIsWeb) {
      _ensureWebSeeded();
      _webFotos.insert(0, item);
      return;
    }
    final db = await database;
    await db.insert('foto_bukti', item.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<FotoBuktiItem>> getAllFotoBukti() async {
    if (kIsWeb) {
      _ensureWebSeeded();
      return List<FotoBuktiItem>.from(_webFotos);
    }
    final db = await database;
    final rows = await db.query('foto_bukti', orderBy: 'tanggal_upload DESC');
    return rows.map((e) => FotoBuktiItem.fromMap(e)).toList();
  }

  Future<void> deleteFotoBukti(String fotoId) async {
    if (kIsWeb) {
      _webFotos.removeWhere((f) => f.fotoId == fotoId);
      return;
    }
    final db = await database;
    await db.delete('foto_bukti', where: 'foto_id = ?', whereArgs: [fotoId]);
  }

  String _webLastSyncAt = '';

  Future<String> getLastSyncTime() async {
    if (kIsWeb) return _webLastSyncAt;
    final db = await database;
    final rows = await db.query(
      'sync_log',
      where: "status_sync = 'SUCCESS'",
      orderBy: 'waktu_sync DESC',
      limit: 1,
    );
    if (rows.isEmpty) return '';
    return (rows.first['waktu_sync'] ?? '') as String;
  }

  Future getSyncPayload() async {
    final lastSync = await getLastSyncTime();
    if (kIsWeb) {
      _ensureWebSeeded();
      bool isNewer(String ts) => lastSync.isEmpty || ts.compareTo(lastSync) > 0;
      return {
        'last_sync_at': lastSync,
        'units': _webUnits.where((e) => isNewer(e.updatedAt)).map((e) => e.toMap()).toList(),
        'modals': _webModals.where((e) => isNewer(e.updatedAt)).map((e) => e.toMap()).toList(),
        'sales': _webSales.where((e) => isNewer(e.updatedAt)).map((e) => e.toMap()).toList(),
        'parts': _webParts.where((e) => isNewer(e.updatedAt)).map((e) => e.toMap()).toList(),
        'kas': _webKas.where((e) => isNewer(e.updatedAt)).map((e) => e.toMap()).toList(),
        'fotos': _webFotos.where((f) => f.syncStatus == 'PENDING').map((e) => e.toMap()).toList(),
        'piutang': await PiutangHelper.instance.getUnsyncedPiutang(lastSync),
        'angsuran': await PiutangHelper.instance.getUnsyncedAngsuran(lastSync),
      };
    }

    final db = await database;
    final units = lastSync.isEmpty
        ? await db.query('master_unit')
        : await db.query('master_unit', where: 'updated_at > ?', whereArgs: [lastSync]);
    final modals = lastSync.isEmpty
        ? await db.query('rincian_modal')
        : await db.query('rincian_modal', where: 'updated_at > ?', whereArgs: [lastSync]);
    final sales = lastSync.isEmpty
        ? await db.query('penjualan_unit')
        : await db.query('penjualan_unit', where: 'updated_at > ?', whereArgs: [lastSync]);
    final parts = lastSync.isEmpty
        ? await db.query('stok_part')
        : await db.query('stok_part', where: 'updated_at > ?', whereArgs: [lastSync]);
    final kas = lastSync.isEmpty
        ? await db.query('kas_operasional')
        : await db.query('kas_operasional', where: 'updated_at > ?', whereArgs: [lastSync]);
    final fotos = await db.query('foto_bukti', where: "sync_status = 'PENDING'");

    return {
      'last_sync_at': lastSync,
      'units': units,
      'modals': modals,
      'sales': sales,
      'parts': parts,
      'kas': kas,
      'fotos': fotos,
      'piutang': await PiutangHelper.instance.getUnsyncedPiutang(lastSync),
      'angsuran': await PiutangHelper.instance.getUnsyncedAngsuran(lastSync),
    };
  }

  Future<void> markAllSynced(String syncTimestamp, int totalRecords) async {
    if (kIsWeb) {
      _webLastSyncAt = syncTimestamp;
      for (int i = 0; i < _webUnits.length; i++) {
        final u = _webUnits[i];
        _webUnits[i] = UnitModel(
          unitId: u.unitId, noUnit: u.noUnit, namaUnit: u.namaUnit, namaProyek: u.namaProyek,
          tanggalMasuk: u.tanggalMasuk, statusUnit: u.statusUnit, catatan: u.catatan,
          updatedAt: u.updatedAt, syncStatus: 'SYNCED',
        );
      }
      for (int i = 0; i < _webFotos.length; i++) {
        final f = _webFotos[i];
        _webFotos[i] = FotoBuktiItem(
          fotoId: f.fotoId, tipeBukti: f.tipeBukti, unitId: f.unitId, refId: f.refId,
          namaFileOtomatis: f.namaFileOtomatis, tanggalUpload: f.tanggalUpload,
          ukuranKb: f.ukuranKb, imageBase64: f.imageBase64, gdriveFolderId: f.gdriveFolderId,
          catatan: f.catatan, syncStatus: 'SYNCED',
        );
      }
      return;
    }
    final db = await database;
    await db.update('master_unit', {'sync_status': 'SYNCED'});
    await db.update('foto_bukti', {'sync_status': 'SYNCED'});
    await db.insert('sync_log', {
      'sync_id': 'SYNC-${DateTime.now().millisecondsSinceEpoch}',
      'waktu_sync': syncTimestamp,
      'platform': defaultTargetPlatform.name,
      'device_name': 'APK Jajang',
      'total_records': totalRecords,
      'gdrive_backup_file': 'Incremental Sync',
      'status_sync': 'SUCCESS',
    });
  }
  // --- CRUD STOK PART (MENU 2) ---
  Future<List<StokPartItem>> getAllStokPart() async {
    if (kIsWeb) {
      _ensureWebSeeded();
      return List<StokPartItem>.from(_webParts);
    }
    final db = await database;
    final rows = await db.query('stok_part', orderBy: 'updated_at DESC');
    return rows.map((e) => StokPartItem.fromMap(e)).toList();
  }

  Future<void> upsertStokPart(StokPartItem item) async {
    if (kIsWeb) {
      _ensureWebSeeded();
      final idx = _webParts.indexWhere((p) => p.partId == item.partId);
      if (idx >= 0) {
        _webParts[idx] = item;
      } else {
        _webParts.insert(0, item);
      }
      return;
    }
    final db = await database;
    await db.insert('stok_part', item.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteStokPart(String partId) async {
    if (kIsWeb) {
      _webParts.removeWhere((p) => p.partId == partId);
      return;
    }
    final db = await database;
    await db.delete('stok_part', where: 'part_id = ?', whereArgs: [partId]);
  }

  // --- CRUD KAS OPERASIONAL (MENU 3) ---
  Future<List<KasOperasionalItem>> getAllKasOperasional() async {
    if (kIsWeb) {
      _ensureWebSeeded();
      return List<KasOperasionalItem>.from(_webKas);
    }
    final db = await database;
    final rows = await db.query('kas_operasional', orderBy: 'tanggal DESC, updated_at DESC');
    return rows.map((e) => KasOperasionalItem.fromMap(e)).toList();
  }

  Future<void> insertKasOperasional(KasOperasionalItem item) async {
    if (kIsWeb) {
      _ensureWebSeeded();
      _webKas.insert(0, item);
      return;
    }
    final db = await database;
    await db.insert('kas_operasional', item.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteKasOperasional(String kasId) async {
    if (kIsWeb) {
      _webKas.removeWhere((k) => k.kasId == kasId);
      return;
    }
    final db = await database;
    await db.delete('kas_operasional', where: 'kas_id = ?', whereArgs: [kasId]);
  }
}