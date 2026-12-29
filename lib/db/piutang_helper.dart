import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import '../models/piutang_models.dart';
import 'database_helper.dart';
import 'web_local_store.dart';

typedef PiutangList = List<PiutangItem>;
typedef AngsuranList = List<AngsuranItem>;
typedef JsonList = List<JsonMap>;

class PiutangHelper {
  static final PiutangHelper instance = PiutangHelper._init();
  PiutangHelper._init();

  static const String _webPiutangKey = 'spb_web_piutang_v1';

  bool _tablesReady = false;
  bool _webLoaded = false;
  final PiutangList _webPiutang = [];
  final AngsuranList _webAngsuran = [];

  String _nowStr() => DateTime.now().toIso8601String().substring(0, 19).replaceAll('T', ' ');

  Future<void> _ensureWebLoaded() async {
    if (!kIsWeb || _webLoaded) return;
    _webLoaded = true;
    final data = await WebLocalStore.loadJsonMap(_webPiutangKey);
    if (data == null) return;
    final piutang = data['piutang'];
    if (piutang is List) {
      _webPiutang
        ..clear()
        ..addAll(piutang.whereType().map((e) => PiutangItem.fromMap(Map<String, dynamic>.from(e))));
    }
    final angsuran = data['angsuran'];
    if (angsuran is List) {
      _webAngsuran
        ..clear()
        ..addAll(angsuran.whereType().map((e) => AngsuranItem.fromMap(Map<String, dynamic>.from(e))));
    }
  }

  Future<void> _persistWeb() async {
    if (!kIsWeb) return;
    await WebLocalStore.saveJsonMap(_webPiutangKey, {
      'piutang': _webPiutang.map((e) => e.toMap()).toList(),
      'angsuran': _webAngsuran.map((e) => e.toMap()).toList(),
    });
  }

  Future<void> _ensureTables() async {
    if (kIsWeb || _tablesReady) return;
    final db = await DatabaseHelper.instance.database;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS piutang_kredit (
        piutang_id TEXT PRIMARY KEY,
        no_urut TEXT NOT NULL,
        unit_id TEXT DEFAULT '',
        nama_customer TEXT NOT NULL,
        nama_unit TEXT NOT NULL,
        modal_unit REAL DEFAULT 0,
        harga_jual REAL DEFAULT 0,
        dp REAL DEFAULT 0,
        jangka TEXT DEFAULT '',
        angsuran_ke INTEGER DEFAULT 0,
        total_angsuran REAL DEFAULT 0,
        denda REAL DEFAULT 0,
        total_dibayar REAL DEFAULT 0,
        selisih_pembayaran REAL DEFAULT 0,
        profit_estimasi REAL DEFAULT 0,
        status_piutang TEXT DEFAULT 'BELUM LUNAS',
        catatan TEXT DEFAULT '',
        is_deleted INTEGER DEFAULT 0,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS riwayat_angsuran (
        angsuran_id TEXT PRIMARY KEY,
        piutang_id TEXT NOT NULL,
        no_urut TEXT NOT NULL,
        nama_customer TEXT NOT NULL,
        nama_unit TEXT NOT NULL,
        dp REAL DEFAULT 0,
        angsuran_ke INTEGER DEFAULT 1,
        jangka TEXT DEFAULT '',
        nominal_angsuran REAL DEFAULT 0,
        denda REAL DEFAULT 0,
        total_bayar REAL DEFAULT 0,
        tanggal_bayar TEXT NOT NULL,
        metode_bayar TEXT DEFAULT 'Cash',
        catatan TEXT DEFAULT '',
        is_deleted INTEGER DEFAULT 0,
        updated_at TEXT NOT NULL
      )
    ''');
    _tablesReady = true;
  }

  /// Otomatis menarik transaksi Pending / Invoice dari Menu Utama ke Tab Piutang (anti-duplikat)
  Future<void> syncFromUnpaidSales() async {
    if (kIsWeb) await _ensureWebLoaded();
    final unpaidSales = await DatabaseHelper.instance.getAllUnpaidSales();
    if (unpaidSales.isEmpty) return;

    final units = await DatabaseHelper.instance.getAllUnitSummaries();
    final Set<String> existingIds = {};
    int activeCount = 0;

    if (kIsWeb) {
      for (final p in _webPiutang) {
        existingIds.add(p.piutangId);
        if (p.isDeleted == 0) activeCount++;
      }
    } else {
      await _ensureTables();
      final db = await DatabaseHelper.instance.database;
      final rows = await db.query('piutang_kredit', columns: ['piutang_id', 'is_deleted']);
      for (final r in rows) {
        existingIds.add((r['piutang_id'] ?? '').toString());
        if (((r['is_deleted'] ?? 0) as num).toInt() == 0) activeCount++;
      }
    }

    for (final s in unpaidSales) {
      if (s.isDeleted != 0) continue;
      final autoId = 'PTG-${s.jualId}';
      if (existingIds.contains(autoId)) continue;

      double modal = 0;
      String unitName = s.namaItem;
      for (final u in units) {
        if (u.unit.unitId == s.unitId) {
          modal = u.totalModal;
          if (unitName.trim().isEmpty) unitName = u.unit.namaUnit;
          break;
        }
      }

      activeCount++;
      final item = PiutangItem(
        piutangId: autoId,
        noUrut: activeCount.toString().padLeft(3, '0'),
        unitId: s.unitId,
        namaCustomer: s.pembeli.trim().isEmpty ? 'Customer' : s.pembeli.trim(),
        namaUnit: unitName.trim().isEmpty ? 'Unit' : unitName.trim(),
        modalUnit: modal,
        hargaJual: s.nominalJual,
        dp: 0,
        jangka: 'Belum Diatur',
        angsuranKe: 0,
        totalAngsuran: 0,
        denda: 0,
        catatan: s.noInvoice.isNotEmpty ? 'Ref: ${s.noInvoice}' : s.catatan,
        updatedAt: _nowStr(),
      );
      await upsertPiutang(item);
      existingIds.add(autoId);
    }
  }

  Future<PiutangList> getAllPiutang() async {
    await syncFromUnpaidSales();
    if (kIsWeb) {
      await _ensureWebLoaded();
      return _webPiutang.where((e) => e.isDeleted == 0).toList();
    }
    await _ensureTables();
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('piutang_kredit', where: 'is_deleted = 0', orderBy: 'updated_at DESC');
    return rows.map((e) => PiutangItem.fromMap(e)).toList();
  }

  Future<AngsuranList> getAngsuranByPiutang(String piutangId) async {
    if (kIsWeb) {
      await _ensureWebLoaded();
      return _webAngsuran.where((e) => e.piutangId == piutangId && e.isDeleted == 0).toList();
    }
    await _ensureTables();
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query(
      'riwayat_angsuran',
      where: 'piutang_id = ? AND is_deleted = 0',
      whereArgs: [piutangId],
      orderBy: 'angsuran_ke ASC',
    );
    return rows.map((e) => AngsuranItem.fromMap(e)).toList();
  }

  Future<void> upsertPiutang(PiutangItem item) async {
    if (kIsWeb) {
      await _ensureWebLoaded();
      final idx = _webPiutang.indexWhere((e) => e.piutangId == item.piutangId);
      if (idx >= 0) {
        _webPiutang[idx] = item;
      } else {
        _webPiutang.insert(0, item);
      }
      await _persistWeb();
      return;
    }
    await _ensureTables();
    final db = await DatabaseHelper.instance.database;
    await db.insert('piutang_kredit', item.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> softDeletePiutang(String piutangId) async {
    final now = _nowStr();
    if (kIsWeb) {
      await _ensureWebLoaded();
      final idx = _webPiutang.indexWhere((e) => e.piutangId == piutangId);
      if (idx >= 0) {
        final p = _webPiutang[idx];
        _webPiutang[idx] = PiutangItem(
          piutangId: p.piutangId,
          noUrut: p.noUrut,
          unitId: p.unitId,
          namaCustomer: p.namaCustomer,
          namaUnit: p.namaUnit,
          modalUnit: p.modalUnit,
          hargaJual: p.hargaJual,
          dp: p.dp,
          jangka: p.jangka,
          angsuranKe: p.angsuranKe,
          totalAngsuran: p.totalAngsuran,
          denda: p.denda,
          catatan: p.catatan,
          isDeleted: 1,
          updatedAt: now,
        );
      }
      for (int i = 0; i < _webAngsuran.length; i++) {
        final a = _webAngsuran[i];
        if (a.piutangId == piutangId) {
          _webAngsuran[i] = AngsuranItem(
            angsuranId: a.angsuranId,
            piutangId: a.piutangId,
            noUrut: a.noUrut,
            namaCustomer: a.namaCustomer,
            namaUnit: a.namaUnit,
            dp: a.dp,
            angsuranKe: a.angsuranKe,
            jangka: a.jangka,
            nominalAngsuran: a.nominalAngsuran,
            denda: a.denda,
            tanggalBayar: a.tanggalBayar,
            metodeBayar: a.metodeBayar,
            catatan: a.catatan,
            isDeleted: 1,
            updatedAt: now,
          );
        }
      }
      await _persistWeb();
      return;
    }
    await _ensureTables();
    final db = await DatabaseHelper.instance.database;
    await db.update('piutang_kredit', {'is_deleted': 1, 'updated_at': now}, where: 'piutang_id = ?', whereArgs: [piutangId]);
    await db.update('riwayat_angsuran', {'is_deleted': 1, 'updated_at': now}, where: 'piutang_id = ?', whereArgs: [piutangId]);
  }

  Future<void> addAngsuran(PiutangItem parent, AngsuranItem angsuran) async {
    if (kIsWeb) {
      await _ensureWebLoaded();
      _webAngsuran.add(angsuran);
      await _recalcParent(parent.piutangId, lastMetode: angsuran.metodeBayar);
      await _persistWeb();
      return;
    }
    await _ensureTables();
    final db = await DatabaseHelper.instance.database;
    await db.insert('riwayat_angsuran', angsuran.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    await _recalcParent(parent.piutangId, lastMetode: angsuran.metodeBayar);
  }

  Future<void> softDeleteAngsuran(String angsuranId, String piutangId) async {
    final now = _nowStr();
    if (kIsWeb) {
      await _ensureWebLoaded();
      final idx = _webAngsuran.indexWhere((e) => e.angsuranId == angsuranId);
      if (idx >= 0) {
        final a = _webAngsuran[idx];
        _webAngsuran[idx] = AngsuranItem(
          angsuranId: a.angsuranId,
          piutangId: a.piutangId,
          noUrut: a.noUrut,
          namaCustomer: a.namaCustomer,
          namaUnit: a.namaUnit,
          dp: a.dp,
          angsuranKe: a.angsuranKe,
          jangka: a.jangka,
          nominalAngsuran: a.nominalAngsuran,
          denda: a.denda,
          tanggalBayar: a.tanggalBayar,
          metodeBayar: a.metodeBayar,
          catatan: a.catatan,
          isDeleted: 1,
          updatedAt: now,
        );
      }
      await _recalcParent(piutangId);
      await _persistWeb();
      return;
    }
    await _ensureTables();
    final db = await DatabaseHelper.instance.database;
    await db.update('riwayat_angsuran', {'is_deleted': 1, 'updated_at': now}, where: 'angsuran_id = ?', whereArgs: [angsuranId]);
    await _recalcParent(piutangId);
  }

  Future<void> _recalcParent(String piutangId, {String lastMetode = 'Cash'}) async {
    final now = _nowStr();
    final list = await getAngsuranByPiutang(piutangId);
    double sumAng = 0;
    double sumDenda = 0;
    int maxKe = 0;
    for (final a in list) {
      sumAng += a.nominalAngsuran;
      sumDenda += a.denda;
      if (a.angsuranKe > maxKe) maxKe = a.angsuranKe;
    }

    PiutangItem? updated;

    if (kIsWeb) {
      await _ensureWebLoaded();
      final idx = _webPiutang.indexWhere((e) => e.piutangId == piutangId);
      if (idx >= 0) {
        final p = _webPiutang[idx];
        updated = PiutangItem(
          piutangId: p.piutangId,
          noUrut: p.noUrut,
          unitId: p.unitId,
          namaCustomer: p.namaCustomer,
          namaUnit: p.namaUnit,
          modalUnit: p.modalUnit,
          hargaJual: p.hargaJual,
          dp: p.dp,
          jangka: p.jangka,
          angsuranKe: maxKe,
          totalAngsuran: sumAng,
          denda: sumDenda,
          catatan: p.catatan,
          isDeleted: p.isDeleted,
          updatedAt: now,
        );
        _webPiutang[idx] = updated;
        await _persistWeb();
      }
    } else {
      await _ensureTables();
      final db = await DatabaseHelper.instance.database;
      final rows = await db.query('piutang_kredit', where: 'piutang_id = ?', whereArgs: [piutangId], limit: 1);
      if (rows.isNotEmpty) {
        final p = PiutangItem.fromMap(rows.first);
        updated = PiutangItem(
          piutangId: p.piutangId,
          noUrut: p.noUrut,
          unitId: p.unitId,
          namaCustomer: p.namaCustomer,
          namaUnit: p.namaUnit,
          modalUnit: p.modalUnit,
          hargaJual: p.hargaJual,
          dp: p.dp,
          jangka: p.jangka,
          angsuranKe: maxKe,
          totalAngsuran: sumAng,
          denda: sumDenda,
          catatan: p.catatan,
          isDeleted: p.isDeleted,
          updatedAt: now,
        );
        await db.insert('piutang_kredit', updated.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      }
    }

    if (updated != null && updated.isLunas && updated.piutangId.startsWith('PTG-') && updated.unitId.isNotEmpty) {
      final jualId = updated.piutangId.substring(4);
      await DatabaseHelper.instance.markPenjualanLunas(jualId, updated.unitId, lastMetode);
    }
  }

  Future<JsonList> getUnsyncedPiutang(String lastSync) async {
    if (kIsWeb) {
      await _ensureWebLoaded();
      return _webPiutang
          .where((e) => lastSync.isEmpty || e.updatedAt.compareTo(lastSync) > 0)
          .map((e) => e.toMap())
          .toList();
    }
    await _ensureTables();
    final db = await DatabaseHelper.instance.database;
    final rows = lastSync.isEmpty
        ? await db.query('piutang_kredit')
        : await db.query('piutang_kredit', where: 'updated_at > ?', whereArgs: [lastSync]);
    return rows.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<JsonList> getUnsyncedAngsuran(String lastSync) async {
    if (kIsWeb) {
      await _ensureWebLoaded();
      return _webAngsuran
          .where((e) => lastSync.isEmpty || e.updatedAt.compareTo(lastSync) > 0)
          .map((e) => e.toMap())
          .toList();
    }
    await _ensureTables();
    final db = await DatabaseHelper.instance.database;
    final rows = lastSync.isEmpty
        ? await db.query('riwayat_angsuran')
        : await db.query('riwayat_angsuran', where: 'updated_at > ?', whereArgs: [lastSync]);
    return rows.map((e) => Map<String, dynamic>.from(e)).toList();
  }
}