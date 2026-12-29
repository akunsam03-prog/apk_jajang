import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:sqflite/sqflite.dart';
import '../db/database_helper.dart';
import '../db/web_local_store.dart';
import '../models/jajang_models.dart';

typedef StrokeList = List<Offset?>;
typedef CustomerStrokeMap = Map<String, StrokeList>;
typedef StringMap = Map<String, String>;

class SignatureStore {
  static String namaUsaha = 'SURYAMAN PUTRA BANTARDAWA (SPB)';
  static String taglineUsaha = 'Jual Beli Alat Berat | Mobil Bekas | Motor | Part & Proyek';
  static String alamatUsaha = '';
  static String kontakWa = '';
  static String noRekening = '';
  static String namaPenandatangan = 'Jajang (Owner)';
  static StrokeList strokes = [];
  static bool _loaded = false;

  // TTD Customer disimpan per jualId (untuk transaksi COD)
  static final CustomerStrokeMap customerStrokes = {};
  static final StringMap customerSignerNames = {};

  static const double padWidth = 280;
  static const double padHeight = 110;

  static String get kontakUsaha {
    final parts = <String>[];
    if (kontakWa.trim().isNotEmpty) parts.add('Telp/WA: ${kontakWa.trim()}');
    if (noRekening.trim().isNotEmpty) parts.add('Rek: ${noRekening.trim()}');
    return parts.join('  |  ');
  }

  static Future<void> _ensureTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS nota_profile (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        nama_usaha TEXT NOT NULL,
        alamat_usaha TEXT NOT NULL DEFAULT '',
        kontak_wa TEXT NOT NULL DEFAULT '',
        no_rekening TEXT NOT NULL DEFAULT '',
        nama_penandatangan TEXT NOT NULL,
        strokes_json TEXT NOT NULL DEFAULT '[]',
        updated_at TEXT NOT NULL
      )
    ''');
  }

  static String _encodeStrokes(StrokeList list) {
    final raw = <dynamic>[];
    for (final p in list) {
      if (p == null) {
        raw.add(null);
      } else {
        raw.add([double.parse(p.dx.toStringAsFixed(1)), double.parse(p.dy.toStringAsFixed(1))]);
      }
    }
    return jsonEncode(raw);
  }

  static StrokeList _decodeStrokes(String jsonStr) {
    final result = <Offset?>[];
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is List) {
        for (final item in decoded) {
          if (item == null) {
            result.add(null);
          } else if (item is List && item.length >= 2) {
            final dx = (item[0] as num).toDouble();
            final dy = (item[1] as num).toDouble();
            result.add(Offset(dx, dy));
          }
        }
      }
    } catch (_) {}
    return result;
  }

  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    if (kIsWeb) {
      final r = await WebLocalStore.loadJsonMap('spb_web_nota_profile_v1');
      if (r != null) {
        final nu = (r['nama_usaha'] ?? '').toString().trim();
        if (nu.isNotEmpty) namaUsaha = nu;
        alamatUsaha = (r['alamat_usaha'] ?? '').toString();
        kontakWa = (r['kontak_wa'] ?? '').toString();
        noRekening = (r['no_rekening'] ?? '').toString();
        final np = (r['nama_penandatangan'] ?? '').toString().trim();
        if (np.isNotEmpty) namaPenandatangan = np;
        final sj = (r['strokes_json'] ?? '[]').toString();
        strokes = _decodeStrokes(sj);
      }
      return;
    }
    try {
      final db = await DatabaseHelper.instance.database;
      await _ensureTable(db);
      final rows = await db.query('nota_profile', where: 'id = 1', limit: 1);
      if (rows.isNotEmpty) {
        final r = rows.first;
        final nu = (r['nama_usaha'] ?? '').toString().trim();
        if (nu.isNotEmpty) namaUsaha = nu;
        alamatUsaha = (r['alamat_usaha'] ?? '').toString();
        kontakWa = (r['kontak_wa'] ?? '').toString();
        noRekening = (r['no_rekening'] ?? '').toString();
        final np = (r['nama_penandatangan'] ?? '').toString().trim();
        if (np.isNotEmpty) namaPenandatangan = np;
        final sj = (r['strokes_json'] ?? '[]').toString();
        strokes = _decodeStrokes(sj);
      }
    } catch (_) {}
  }

  static Future<void> saveToLocal() async {
    _loaded = true;
    if (kIsWeb) {
      await WebLocalStore.saveJsonMap('spb_web_nota_profile_v1', {
        'id': 1,
        'nama_usaha': namaUsaha,
        'alamat_usaha': alamatUsaha,
        'kontak_wa': kontakWa,
        'no_rekening': noRekening,
        'nama_penandatangan': namaPenandatangan,
        'strokes_json': _encodeStrokes(strokes),
        'updated_at': DateTime.now().toIso8601String(),
      });
      return;
    }
    try {
      final db = await DatabaseHelper.instance.database;
      await _ensureTable(db);
      await db.insert(
        'nota_profile',
        {
          'id': 1,
          'nama_usaha': namaUsaha,
          'alamat_usaha': alamatUsaha,
          'kontak_wa': kontakWa,
          'no_rekening': noRekening,
          'nama_penandatangan': namaPenandatangan,
          'strokes_json': _encodeStrokes(strokes),
          'updated_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {}
  }
}

String _terbilangInt(int n) {
  const satuan = [
    '',
    'Satu',
    'Dua',
    'Tiga',
    'Empat',
    'Lima',
    'Enam',
    'Tujuh',
    'Delapan',
    'Sembilan',
    'Sepuluh',
    'Sebelas',
  ];
  if (n < 12) return satuan[n];
  if (n < 20) return '${_terbilangInt(n - 10)} Belas';
  if (n < 100) return '${_terbilangInt(n ~/ 10)} Puluh ${_terbilangInt(n % 10)}';
  if (n < 200) return 'Seratus ${_terbilangInt(n - 100)}';
  if (n < 1000) return '${_terbilangInt(n ~/ 100)} Ratus ${_terbilangInt(n % 100)}';
  if (n < 2000) return 'Seribu ${_terbilangInt(n - 1000)}';
  if (n < 1000000) return '${_terbilangInt(n ~/ 1000)} Ribu ${_terbilangInt(n % 1000)}';
  if (n < 1000000000) return '${_terbilangInt(n ~/ 1000000)} Juta ${_terbilangInt(n % 1000000)}';
  return '${_terbilangInt(n ~/ 1000000000)} Miliar ${_terbilangInt(n % 1000000000)}';
}

String formatTerbilang(double nominal) {
  final int n = nominal.round().abs();
  if (n == 0) return 'Nol Rupiah';
  final text = _terbilangInt(n).replaceAll(RegExp(r'\s+'), ' ').trim();
  return '$text Rupiah';
}

class _SignaturePainter extends CustomPainter {
  final StrokeList points;
  final Color inkColor;
  _SignaturePainter(this.points, {this.inkColor = const Color(0xFF0F1E3A)});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = inkColor
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6;
    for (int i = 0; i < points.length - 1; i++) {
      final p1 = points[i];
      final p2 = points[i + 1];
      if (p1 != null && p2 != null) {
        canvas.drawLine(p1, p2, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) => true;
}

// ==========================================================
// DIALOG TTD OWNER & TEMPLATE PROFIL NOTA
// ==========================================================
Future<bool> showSignaturePadDialog(BuildContext context) async {
  await SignatureStore.ensureLoaded();
  if (!context.mounted) return false;

  final StrokeList tempPoints = List<Offset?>.from(SignatureStore.strokes);
  final usahaCtrl = TextEditingController(text: SignatureStore.namaUsaha);
  final alamatCtrl = TextEditingController(text: SignatureStore.alamatUsaha);
  final kontakCtrl = TextEditingController(text: SignatureStore.kontakWa);
  final rekCtrl = TextEditingController(text: SignatureStore.noRekening);
  final nameCtrl = TextEditingController(text: SignatureStore.namaPenandatangan);

  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: const Text('Template Profil Nota & TTD Owner'),
        content: SingleChildScrollView(
          child: SizedBox(
            width: 340,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: usahaCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama Usaha (Kop Nota)',
                    hintText: 'Contoh: SURYAMAN PUTRA BANTARDAWA (SPB)',
                    prefixIcon: Icon(Icons.business, size: 18),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: alamatCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Alamat Usaha',
                    hintText: 'Contoh: Jl. Ahmad Yani Km. 5, Banjarmasin',
                    prefixIcon: Icon(Icons.location_on_outlined, size: 18),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: kontakCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Kontak (Telp / WA)',
                    hintText: 'Contoh: 0812-3456-7890',
                    prefixIcon: Icon(Icons.phone_outlined, size: 18),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: rekCtrl,
                  decoration: const InputDecoration(
                    labelText: 'No. Rekening',
                    hintText: 'Contoh: BCA 1234567890 a.n. Jajang',
                    prefixIcon: Icon(Icons.account_balance_outlined, size: 18),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama Penandatangan (Owner)',
                    hintText: 'Contoh: Jajang (Owner)',
                    prefixIcon: Icon(Icons.person_outline, size: 18),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                const Text('Goreskan TTD Owner di kotak bawah:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Container(
                  width: SignatureStore.padWidth,
                  height: SignatureStore.padHeight,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    border: Border.all(color: const Color(0xFFC9A227), width: 1.5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: GestureDetector(
                      onPanUpdate: (details) {
                        final pos = details.localPosition;
                        if (pos.dx >= 0 &&
                            pos.dx <= SignatureStore.padWidth &&
                            pos.dy >= 0 &&
                            pos.dy <= SignatureStore.padHeight) {
                          setDialogState(() => tempPoints.add(pos));
                        }
                      },
                      onPanEnd: (_) => setDialogState(() => tempPoints.add(null)),
                      child: CustomPaint(
                        painter: _SignaturePainter(tempPoints),
                        size: const Size(SignatureStore.padWidth, SignatureStore.padHeight),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => setDialogState(() => tempPoints.clear()), child: const Text('Hapus TTD')),
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(
            onPressed: () async {
              SignatureStore.strokes = List<Offset?>.from(tempPoints);
              SignatureStore.namaUsaha = usahaCtrl.text.trim().isEmpty
                  ? 'SURYAMAN PUTRA BANTARDAWA (SPB)'
                  : usahaCtrl.text.trim();
              SignatureStore.alamatUsaha = alamatCtrl.text.trim();
              SignatureStore.kontakWa = kontakCtrl.text.trim();
              SignatureStore.noRekening = rekCtrl.text.trim();
              SignatureStore.namaPenandatangan = nameCtrl.text.trim().isEmpty
                  ? 'Jajang (Owner)'
                  : nameCtrl.text.trim();
              await SignatureStore.saveToLocal();
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    ),
  );
  return saved == true;
}

// ==========================================================
// DIALOG TTD CUSTOMER (UNTUK TRANSAKSI COD)
// ==========================================================
Future<bool> showCustomerSignatureDialog(
  BuildContext context, {
  required String jualId,
  required String defaultBuyerName,
}) async {
  final existing = SignatureStore.customerStrokes[jualId] ?? [];
  final StrokeList tempPoints = List<Offset?>.from(existing);
  final buyerCtrl = TextEditingController(
    text: SignatureStore.customerSignerNames[jualId] ?? (defaultBuyerName.isEmpty ? 'Pembeli / Penerima' : defaultBuyerName),
  );

  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: const Text('TTD Customer (Transaksi COD)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: buyerCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nama Penerima / Pembeli',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              const Text('Minta customer tanda tangan di kotak bawah:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Container(
                width: SignatureStore.padWidth,
                height: SignatureStore.padHeight,
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  border: Border.all(color: Colors.teal.shade600, width: 1.5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: GestureDetector(
                    onPanUpdate: (details) {
                      final pos = details.localPosition;
                      if (pos.dx >= 0 &&
                          pos.dx <= SignatureStore.padWidth &&
                          pos.dy >= 0 &&
                          pos.dy <= SignatureStore.padHeight) {
                        setDialogState(() => tempPoints.add(pos));
                      }
                    },
                    onPanEnd: (_) => setDialogState(() => tempPoints.add(null)),
                    child: CustomPaint(
                      painter: _SignaturePainter(tempPoints, inkColor: Colors.teal.shade900),
                      size: const Size(SignatureStore.padWidth, SignatureStore.padHeight),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => setDialogState(() => tempPoints.clear()), child: const Text('Ulangi')),
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(
            onPressed: () {
              SignatureStore.customerStrokes[jualId] = List<Offset?>.from(tempPoints);
              SignatureStore.customerSignerNames[jualId] =
                  buyerCtrl.text.trim().isEmpty ? 'Pembeli / Penerima' : buyerCtrl.text.trim();
              Navigator.pop(ctx, true);
            },
            child: const Text('Simpan TTD Customer'),
          ),
        ],
      ),
    ),
  );
  return saved == true;
}

// ==========================================================
// DIALOG PREVIEW NOTA + TTD OWNER & CUSTOMER + SIMPAN / CETAK
// ==========================================================
Future<void> showNotaPenjualanDialog(
  BuildContext context, {
  required UnitModel unit,
  required PenjualanItem sale,
}) async {
  await SignatureStore.ensureLoaded();
  if (!context.mounted) return;

  final rp = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
  const navy = Color(0xFF0F1E3A);
  const gold = Color(0xFFC9A227);
  bool includeCustomerSign = (SignatureStore.customerStrokes[sale.jualId] ?? []).isNotEmpty;

  await showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final bool isBelum = sale.isBelumBayar;
        final String nomor = sale.noInvoice.isEmpty ? sale.jualId : sale.noInvoice;
        final custStrokes = SignatureStore.customerStrokes[sale.jualId] ?? [];
        final custName = SignatureStore.customerSignerNames[sale.jualId] ??
            (sale.pembeli.isEmpty ? 'Pembeli / Penerima' : sale.pembeli);

        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header Mewah Dark Navy + Gold
                  Container(
                    width: double.infinity,
                    color: navy,
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                border: Border.all(color: gold, width: 1.5),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: Image.asset(
                                  'assets/images/logo_spb.jpg',
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => const Center(
                                    child: Text('SPB', style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 13)),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    SignatureStore.namaUsaha,
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15, letterSpacing: 0.4),
                                  ),
                                  const Text(
                                    'INVOICE / NOTA PENJUALAN',
                                    style: TextStyle(color: gold, fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 1.0),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: isBelum ? Colors.amber.shade700 : Colors.green.shade600,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                isBelum ? 'BELUM BAYAR' : 'LUNAS',
                                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        if (SignatureStore.alamatUsaha.isNotEmpty || SignatureStore.kontakUsaha.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          if (SignatureStore.alamatUsaha.isNotEmpty)
                            Text(
                              SignatureStore.alamatUsaha,
                              style: const TextStyle(color: Colors.white70, fontSize: 10.5),
                            ),
                          if (SignatureStore.kontakUsaha.isNotEmpty)
                            Text(
                              SignatureStore.kontakUsaha,
                              style: const TextStyle(color: gold, fontSize: 10.5, fontWeight: FontWeight.w500),
                            ),
                        ],
                      ],
                    ),
                  ),
                  Container(height: 3, color: gold),

                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Info Card
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            children: [
                              _rowNota('No Invoice', nomor),
                              _rowNota('Tanggal', sale.tanggalJual),
                              _rowNota('Pembeli', sale.pembeli.isEmpty ? '-' : sale.pembeli),
                              _rowNota('Unit / Proyek', '[${unit.noUnit}] ${unit.namaUnit} (${unit.namaProyek})'),
                              _rowNota('Item Terjual', '${sale.namaItem} (${sale.jenisPenjualan})'),
                              _rowNota('Pembayaran', sale.metodeBayar),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Total Box Navy + Gold
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: navy,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('TOTAL NOMINAL', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
                                  Text(
                                    rp.format(sale.nominalJual),
                                    style: const TextStyle(color: gold, fontSize: 18, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Terbilang: ${formatTerbilang(sale.nominalJual)}',
                                style: const TextStyle(color: Colors.white70, fontSize: 11, fontStyle: FontStyle.italic),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Opsi TTD Customer (COD)
                        SwitchListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Sertakan TTD Customer (COD)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          subtitle: const Text('Tampilkan kolom tanda tangan pembeli di nota', style: TextStyle(fontSize: 11)),
                          value: includeCustomerSign,
                          onChanged: (v) => setDialogState(() => includeCustomerSign = v),
                        ),

                        // Area Preview 1 atau 2 Tanda Tangan
                        Row(
                          children: [
                            if (includeCustomerSign) ...[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        const Text('TTD Customer', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                                        InkWell(
                                          onTap: () async {
                                            final ok = await showCustomerSignatureDialog(
                                              context,
                                              jualId: sale.jualId,
                                              defaultBuyerName: sale.pembeli,
                                            );
                                            if (ok) setDialogState(() => includeCustomerSign = true);
                                          },
                                          child: Text(
                                            custStrokes.isEmpty ? 'Tanda Tangan' : 'Ubah',
                                            style: TextStyle(fontSize: 11, color: Colors.teal.shade700, fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    InkWell(
                                      onTap: () async {
                                        final ok = await showCustomerSignatureDialog(
                                          context,
                                          jualId: sale.jualId,
                                          defaultBuyerName: sale.pembeli,
                                        );
                                        if (ok) setDialogState(() => includeCustomerSign = true);
                                      },
                                      child: Container(
                                        height: 76,
                                        width: double.infinity,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF8FAFC),
                                          border: Border.all(color: Colors.teal.shade300),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: custStrokes.isEmpty
                                            ? const Center(child: Text('Tap untuk TTD COD', style: TextStyle(fontSize: 10, color: Colors.grey)))
                                            : Center(
                                                child: FittedBox(
                                                  fit: BoxFit.contain,
                                                  child: CustomPaint(
                                                    painter: _SignaturePainter(custStrokes, inkColor: Colors.teal.shade900),
                                                    size: const Size(SignatureStore.padWidth, SignatureStore.padHeight),
                                                  ),
                                                ),
                                              ),
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(custName, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                            ],
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text('TTD Owner', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                                      InkWell(
                                        onTap: () async {
                                          final ok = await showSignaturePadDialog(context);
                                          if (ok) setDialogState(() {});
                                        },
                                        child: const Text(
                                          'Ubah / Profil',
                                          style: TextStyle(fontSize: 11, color: Colors.indigo, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  InkWell(
                                    onTap: () async {
                                      final ok = await showSignaturePadDialog(context);
                                      if (ok) setDialogState(() {});
                                    },
                                    child: Container(
                                      height: 76,
                                      width: double.infinity,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF8FAFC),
                                        border: Border.all(color: const Color(0xFFE2E8F0)),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: SignatureStore.strokes.isEmpty
                                          ? const Center(child: Text('Tap untuk TTD Owner', style: TextStyle(fontSize: 10, color: Colors.grey)))
                                          : Center(
                                              child: FittedBox(
                                                fit: BoxFit.contain,
                                                child: CustomPaint(
                                                  painter: _SignaturePainter(SignatureStore.strokes),
                                                  size: const Size(SignatureStore.padWidth, SignatureStore.padHeight),
                                                ),
                                              ),
                                            ),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(SignatureStore.namaPenandatangan, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                                ],
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),
                        Wrap(
                          alignment: WrapAlignment.end,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup')),
                            OutlinedButton.icon(
                              onPressed: () async {
                                final bytes = await _buildNotaPdfBytes(
                                  unit: unit,
                                  sale: sale,
                                  nomor: nomor,
                                  rp: rp,
                                  includeCustomerSign: includeCustomerSign,
                                );
                                await Printing.sharePdf(bytes: bytes, filename: 'Invoice_$nomor.pdf');
                              },
                              icon: const Icon(Icons.download_rounded, size: 17),
                              label: const Text('Simpan / Share PDF'),
                            ),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(backgroundColor: navy),
                              onPressed: () async {
                                final bytes = await _buildNotaPdfBytes(
                                  unit: unit,
                                  sale: sale,
                                  nomor: nomor,
                                  rp: rp,
                                  includeCustomerSign: includeCustomerSign,
                                );
                                await Printing.layoutPdf(
                                  name: 'Invoice_$nomor.pdf',
                                  onLayout: (PdfPageFormat format) async => bytes,
                                );
                              },
                              icon: const Icon(Icons.print, size: 17, color: gold),
                              label: const Text('Cetak'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

Widget _rowNota(String label, String value) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 2.5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 92, child: Text(label, style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700))),
        const Text(': ', style: TextStyle(fontSize: 11.5)),
        Expanded(child: Text(value, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600))),
      ],
    ),
  );
}

Future<Uint8List> _buildNotaPdfBytes({
  required UnitModel unit,
  required PenjualanItem sale,
  required String nomor,
  required NumberFormat rp,
  required bool includeCustomerSign,
}) async {
  final doc = pw.Document();
  pw.MemoryImage? pdfLogo;
  try {
    final logoData = await rootBundle.load('assets/images/logo_spb.jpg');
    pdfLogo = pw.MemoryImage(logoData.buffer.asUint8List());
  } catch (_) {}
  final bool isBelum = sale.isBelumBayar;
  final ownerStrokes = List<Offset?>.from(SignatureStore.strokes);
  final custStrokes = List<Offset?>.from(SignatureStore.customerStrokes[sale.jualId] ?? []);
  final custName = SignatureStore.customerSignerNames[sale.jualId] ??
      (sale.pembeli.isEmpty ? 'Pembeli / Penerima' : sale.pembeli);

  final navy = PdfColor.fromHex('#0F1E3A');
  final gold = PdfColor.fromHex('#C9A227');
  final slateBg = PdfColor.fromHex('#F8FAFC');
  final borderCol = PdfColor.fromHex('#CBD5E1');
  final emerald = PdfColor.fromHex('#15803D');
  final amber = PdfColor.fromHex('#B45309');
  final tealInk = PdfColor.fromHex('#0F766E');

  final statusColor = isBelum ? amber : emerald;
  final statusText = isBelum ? 'BELUM BAYAR' : 'LUNAS';
  final inisial = SignatureStore.namaUsaha
      .split(' ')
      .where((w) => w.isNotEmpty)
      .take(2)
      .map((w) => w[0].toUpperCase())
      .join();

  pw.Widget buildVectorSign(StrokeList strokes, PdfColor color) {
    if (strokes.isEmpty) return pw.SizedBox(height: 44);
    return pw.CustomPaint(
      size: const PdfPoint(120, 46),
      painter: (canvas, size) {
        canvas
          ..setStrokeColor(color)
          ..setLineWidth(1.5);
        for (int i = 0; i < strokes.length - 1; i++) {
          final p1 = strokes[i];
          final p2 = strokes[i + 1];
          if (p1 != null && p2 != null) {
            final x1 = (p1.dx / SignatureStore.padWidth) * size.x;
            final y1 = size.y - ((p1.dy / SignatureStore.padHeight) * size.y);
            final x2 = (p2.dx / SignatureStore.padWidth) * size.x;
            final y2 = size.y - ((p2.dy / SignatureStore.padHeight) * size.y);
            canvas.drawLine(x1, y1, x2, y2);
            canvas.strokePath();
          }
        }
      },
    );
  }

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a5,
      margin: pw.EdgeInsets.zero,
      build: (pw.Context ctx) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            // 1. TOP EXECUTIVE HEADER BANNER
            pw.Container(
              color: navy,
              padding: const pw.EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Expanded(
                    child: pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        pw.Container(
                          width: 42,
                          height: 42,
                          alignment: pw.Alignment.center,
                          decoration: pw.BoxDecoration(
                            border: pw.Border.all(color: gold, width: 1.6),
                            borderRadius: pw.BorderRadius.circular(6),
                          ),
                          child: pdfLogo != null
                              ? pw.ClipRRect(
                                  horizontalRadius: 5,
                                  verticalRadius: 5,
                                  child: pw.Image(pdfLogo, width: 40, height: 40, fit: pw.BoxFit.cover),
                                )
                              : pw.Text(
                                  inisial.isEmpty ? 'SPB' : inisial,
                                  style: pw.TextStyle(color: gold, fontSize: 13, fontWeight: pw.FontWeight.bold),
                                ),
                        ),
                        pw.SizedBox(width: 10),
                        pw.Expanded(
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(
                                SignatureStore.namaUsaha.toUpperCase(),
                                style: pw.TextStyle(color: PdfColors.white, fontSize: 10.5, fontWeight: pw.FontWeight.bold, letterSpacing: 0.2),
                              ),
                              pw.SizedBox(height: 2),
                              pw.Text(
                                SignatureStore.taglineUsaha,
                                style: pw.TextStyle(color: PdfColor.fromHex('#CBD5E1'), fontSize: 7),
                              ),
                              if (SignatureStore.alamatUsaha.isNotEmpty) ...[
                                pw.SizedBox(height: 2),
                                pw.Text(
                                  SignatureStore.alamatUsaha,
                                  style: pw.TextStyle(color: PdfColor.fromHex('#E2E8F0'), fontSize: 7),
                                ),
                              ],
                              if (SignatureStore.kontakUsaha.isNotEmpty) ...[
                                pw.SizedBox(height: 1.5),
                                pw.Text(
                                  SignatureStore.kontakUsaha,
                                  style: pw.TextStyle(color: gold, fontSize: 7.2, fontWeight: pw.FontWeight.bold),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 10),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'INVOICE',
                        style: pw.TextStyle(color: gold, fontSize: 14, fontWeight: pw.FontWeight.bold, letterSpacing: 1.5),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: pw.BoxDecoration(
                          color: statusColor,
                          borderRadius: pw.BorderRadius.circular(10),
                        ),
                        child: pw.Text(
                          statusText,
                          style: pw.TextStyle(color: PdfColors.white, fontSize: 8, fontWeight: pw.FontWeight.bold, letterSpacing: 0.6),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            pw.Container(height: 3.5, color: gold),

            // 2. BODY CONTENT
            pw.Expanded(
              child: pw.Padding(
                padding: const pw.EdgeInsets.fromLTRB(24, 16, 24, 12),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    // Metadata Card
                    pw.Container(
                      padding: const pw.EdgeInsets.all(11),
                      decoration: pw.BoxDecoration(
                        color: slateBg,
                        border: pw.Border.all(color: borderCol, width: 0.7),
                        borderRadius: pw.BorderRadius.circular(6),
                      ),
                      child: pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Expanded(
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text('KEPADA YTH.', style: pw.TextStyle(fontSize: 7.5, color: gold, fontWeight: pw.FontWeight.bold, letterSpacing: 0.8)),
                                pw.SizedBox(height: 3),
                                pw.Text(
                                  sale.pembeli.isEmpty ? 'Pelanggan Umum' : sale.pembeli,
                                  style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: navy),
                                ),
                                pw.SizedBox(height: 4),
                                pw.Text('Unit/Proyek: [${unit.noUnit}] ${unit.namaUnit}', style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey800)),
                                pw.Text('Kategori: ${unit.namaProyek}', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                              ],
                            ),
                          ),
                          pw.SizedBox(width: 14),
                          pw.Expanded(
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text('DETAIL DOKUMEN', style: pw.TextStyle(fontSize: 7.5, color: gold, fontWeight: pw.FontWeight.bold, letterSpacing: 0.8)),
                                pw.SizedBox(height: 3),
                                _pdfMetaRow('No. Nota', nomor),
                                _pdfMetaRow('Tanggal', sale.tanggalJual),
                                _pdfMetaRow('Pembayaran', sale.metodeBayar),
                                _pdfMetaRow('Status', statusText, valueColor: statusColor),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    pw.SizedBox(height: 14),

                    // Itemized Table
                    pw.Table(
                      border: pw.TableBorder.all(color: borderCol, width: 0.6),
                      columnWidths: {
                        0: const pw.FixedColumnWidth(34),
                        1: const pw.FlexColumnWidth(3),
                        2: const pw.FlexColumnWidth(1.8),
                        3: const pw.FlexColumnWidth(1.8),
                      },
                      children: [
                        pw.TableRow(
                          decoration: pw.BoxDecoration(color: navy),
                          children: [
                            _th('NO', align: pw.TextAlign.center),
                            _th('DESKRIPSI ITEM'),
                            _th('JENIS'),
                            _th('NOMINAL', align: pw.TextAlign.right),
                          ],
                        ),
                        pw.TableRow(
                          decoration: const pw.BoxDecoration(color: PdfColors.white),
                          children: [
                            _td('1', align: pw.TextAlign.center),
                            _td('${sale.namaItem}\n([${unit.noUnit}] ${unit.namaUnit})', bold: true),
                            _td(sale.jenisPenjualan),
                            _td(rp.format(sale.nominalJual), align: pw.TextAlign.right, bold: true),
                          ],
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 12),

                    // Terbilang + Total Summary
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Expanded(
                          flex: 5,
                          child: pw.Container(
                            padding: const pw.EdgeInsets.all(9),
                            decoration: pw.BoxDecoration(
                              color: slateBg,
                              border: pw.Border(left: pw.BorderSide(color: gold, width: 3)),
                            ),
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text('TERBILANG:', style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: navy)),
                                pw.SizedBox(height: 3),
                                pw.Text(
                                  formatTerbilang(sale.nominalJual),
                                  style: pw.TextStyle(fontSize: 8.5, fontStyle: pw.FontStyle.italic, color: PdfColors.grey800),
                                ),
                              ],
                            ),
                          ),
                        ),
                        pw.SizedBox(width: 12),
                        pw.Expanded(
                          flex: 4,
                          child: pw.Container(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                            decoration: pw.BoxDecoration(
                              color: navy,
                              borderRadius: pw.BorderRadius.circular(6),
                            ),
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.end,
                              children: [
                                pw.Text(
                                  isBelum ? 'TOTAL TAGIHAN' : 'TOTAL DIBAYAR',
                                  style: pw.TextStyle(color: PdfColor.fromHex('#CBD5E1'), fontSize: 7.5, fontWeight: pw.FontWeight.bold),
                                ),
                                pw.SizedBox(height: 3),
                                pw.Text(
                                  rp.format(sale.nominalJual),
                                  style: pw.TextStyle(color: gold, fontSize: 13.5, fontWeight: pw.FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),

                    pw.SizedBox(height: 12),

                    // Catatan & Stempel
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        pw.Expanded(
                          child: pw.Text(
                            isBelum
                                ? 'Catatan: Mohon pelunasan sesuai kesepakatan. Simpan invoice ini sebagai bukti transaksi.'
                                : 'Catatan: Barang telah diterima dengan baik dan pembayaran telah lunas. Terima kasih.',
                            style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
                          ),
                        ),
                        pw.SizedBox(width: 10),
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: pw.BoxDecoration(
                            border: pw.Border.all(color: statusColor, width: 1.4),
                            borderRadius: pw.BorderRadius.circular(4),
                          ),
                          child: pw.Text(
                            isBelum ? 'TAGIHAN AKTIF - INVOICE' : 'TERVERIFIKASI - LUNAS',
                            style: pw.TextStyle(color: statusColor, fontSize: 7.5, fontWeight: pw.FontWeight.bold, letterSpacing: 0.6),
                          ),
                        ),
                      ],
                    ),

                    pw.Spacer(),

                    // Area Tanda Tangan (1 Kolom Owner atau 2 Kolom COD Customer + Owner)
                    pw.Row(
                      mainAxisAlignment: includeCustomerSign ? pw.MainAxisAlignment.spaceBetween : pw.MainAxisAlignment.end,
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        if (includeCustomerSign)
                          pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.center,
                            children: [
                              pw.Text('Penerima / Pembeli (COD),', style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey800)),
                              pw.SizedBox(height: 4),
                              buildVectorSign(custStrokes, tealInk),
                              pw.Container(width: 125, height: 0.8, color: navy),
                              pw.SizedBox(height: 3),
                              pw.Text(custName, style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: navy)),
                              pw.Text('Customer', style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600)),
                            ],
                          ),
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.center,
                          children: [
                            pw.Text('Hormat Kami,', style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey800)),
                            pw.SizedBox(height: 4),
                            buildVectorSign(ownerStrokes, navy),
                            pw.Container(width: 125, height: 0.8, color: navy),
                            pw.SizedBox(height: 3),
                            pw.Text(SignatureStore.namaPenandatangan, style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: navy)),
                            pw.Text(SignatureStore.namaUsaha, style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600)),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // 3. BOTTOM EXECUTIVE FOOTER BAR
            pw.Container(height: 2, color: gold),
            pw.Container(
              color: navy,
              padding: const pw.EdgeInsets.symmetric(horizontal: 24, vertical: 7),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'Dokumen sah diterbitkan secara digital oleh ${SignatureStore.namaUsaha}',
                    style: pw.TextStyle(color: PdfColor.fromHex('#CBD5E1'), fontSize: 7),
                  ),
                  pw.Text(
                    nomor,
                    style: pw.TextStyle(color: gold, fontSize: 7, fontWeight: pw.FontWeight.bold),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );

  return doc.save();
}

pw.Widget _pdfMetaRow(String k, String v, {PdfColor? valueColor}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
    child: pw.Row(
      children: [
        pw.SizedBox(width: 58, child: pw.Text(k, style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700))),
        pw.Text(': ', style: const pw.TextStyle(fontSize: 8)),
        pw.Expanded(
          child: pw.Text(
            v,
            style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: valueColor ?? PdfColors.black),
          ),
        ),
      ],
    ),
  );
}

pw.Widget _th(String text, {pw.TextAlign align = pw.TextAlign.left}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
    child: pw.Text(
      text,
      textAlign: align,
      style: pw.TextStyle(color: PdfColors.white, fontSize: 8, fontWeight: pw.FontWeight.bold, letterSpacing: 0.5),
    ),
  );
}

pw.Widget _td(String text, {pw.TextAlign align = pw.TextAlign.left, bool bold = false}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 9),
    child: pw.Text(
      text,
      textAlign: align,
      style: pw.TextStyle(
        fontSize: 8.5,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        color: PdfColors.grey900,
      ),
    ),
  );
}