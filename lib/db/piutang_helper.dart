import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import '../models/piutang_models.dart';
import 'database_helper.dart';

typedef PiutangList = List<PiutangItem>;
typedef AngsuranList = List<AngsuranItem>;
typedef JsonMap = Map<String, dynamic>;
typedef JsonList = List<JsonMap>;

class PiutangHelper {
  static final PiutangHelper instance = PiutangHelper._init();
  PiutangHelper._init();

  bool _tablesReady = false;
  final PiutangList _webPiutang = [];
  final AngsuranList _webAngsuran = [];

  String _nowStr() => DateTime.now().toIso8601String().substring(0, 19).replaceAll('T', ' ');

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

  Future<PiutangList> getAllPiutang() async {
    if (kIsWeb) {
      return _webPiutang.where((e) => e.isDeleted == 0).toList();
    }
    await _ensureTables();
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('piutang_kredit', where: 'is_deleted = 0', orderBy: 'updated_at DESC');
    return rows.map((e) => PiutangItem.fromMap(e)).toList();
  }

  Future<AngsuranList> getAngsuranByPiutang(String piutangId) async {
    if (kIsWeb) {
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
      final idx = _webPiutang.indexWhere((e) => e.piutangId == item.piutangId);
      if (idx >= 0) {
        _webPiutang[idx] = item;
      } else {
        _webPiutang.insert(0, item);
      }
      return;
    }
    await _ensureTables();
    final db = await DatabaseHelper.instance.database;
    await db.insert('piutang_kredit', item.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> softDeletePiutang(String piutangId) async {
    final now = _nowStr();
    if (kIsWeb) {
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
      return;
    }
    await _ensureTables();
    final db = await DatabaseHelper.instance.database;
    await db.update('piutang_kredit', {'is_deleted': 1, 'updated_at': now}, where: 'piutang_id = ?', whereArgs: [piutangId]);
    await db.update('riwayat_angsuran', {'is_deleted': 1, 'updated_at': now}, where: 'piutang_id = ?', whereArgs: [piutangId]);
  }

  Future<void> addAngsuran(PiutangItem parent, AngsuranItem angsuran) async {
    if (kIsWeb) {
      _webAngsuran.add(angsuran);
      await _recalcParent(parent.piutangId);
      return;
    }
    await _ensureTables();
    final db = await DatabaseHelper.instance.database;
    await db.insert('riwayat_angsuran', angsuran.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    await _recalcParent(parent.piutangId);
  }

  Future<void> softDeleteAngsuran(String angsuranId, String piutangId) async {
    final now = _nowStr();
    if (kIsWeb) {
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
      return;
    }
    await _ensureTables();
    final db = await DatabaseHelper.instance.database;
    await db.update('riwayat_angsuran', {'is_deleted': 1, 'updated_at': now}, where: 'angsuran_id = ?', whereArgs: [angsuranId]);
    await _recalcParent(piutangId);
  }

  Future<void> _recalcParent(String piutangId) async {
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

    if (kIsWeb) {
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
          angsuranKe: maxKe,
          totalAngsuran: sumAng,
          denda: sumDenda,
          catatan: p.catatan,
          isDeleted: p.isDeleted,
          updatedAt: now,
        );
      }
      return;
    }

    await _ensureTables();
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('piutang_kredit', where: 'piutang_id = ?', whereArgs: [piutangId], limit: 1);
    if (rows.isEmpty) return;
    final p = PiutangItem.fromMap(rows.first);
    final updated = PiutangItem(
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

  Future<JsonList> getUnsyncedPiutang(String lastSync) async {
    if (kIsWeb) {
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