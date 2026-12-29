import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db/database_helper.dart';
import '../models/jajang_models.dart';

class StokPartScreen extends StatefulWidget {
  final ValueNotifier<int> refreshTrigger;
  final VoidCallback onDataChanged;
  const StokPartScreen({super.key, required this.refreshTrigger, required this.onDataChanged});

  @override
  State<StokPartScreen> createState() => _StokPartScreenState();
}

class _StokPartScreenState extends State<StokPartScreen> {
  final _rp = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
  List<StokPartItem> _parts = [];
  List<UnitSummary> _units = [];
  String _filter = 'SEMUA';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    widget.refreshTrigger.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.refreshTrigger.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final parts = await DatabaseHelper.instance.getAllStokPart();
    final units = await DatabaseHelper.instance.getAllUnitSummaries();
    if (!mounted) return;
    setState(() {
      _parts = parts;
      _units = units;
      _loading = false;
    });
  }

  double _parseNum(String raw) => double.tryParse(raw.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
  String _nowStr() => DateTime.now().toIso8601String().substring(0, 19).replaceAll('T', ' ');
  String _todayStr() => DateTime.now().toIso8601String().substring(0, 10);

  Future<void> _showAddPartDialog() async {
    if (_units.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Buat minimal 1 Unit/Proyek dulu di Menu 1.')));
      return;
    }
    String unitId = _units.first.unit.unitId;
    final namaCtrl = TextEditingController();
    final hargaCtrl = TextEditingController();
    final catCtrl = TextEditingController();
    String kondisi = 'Bekas Bagus';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Tambah Stok Part / Barang'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: unitId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Asal Unit / Proyek', border: OutlineInputBorder(), isDense: true),
                  items: _units
                      .map((u) => DropdownMenuItem(value: u.unit.unitId, child: Text('[${u.unit.noUnit}] ${u.unit.namaUnit}', overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (v) => setD(() => unitId = v ?? unitId),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: namaCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Part / Barang *', hintText: 'Knalpot / Velg / Besi 500kg', border: OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: kondisi,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Kondisi', border: OutlineInputBorder(), isDense: true),
                  items: const [
                    DropdownMenuItem(value: 'Bekas Bagus', child: Text('Bekas Bagus')),
                    DropdownMenuItem(value: 'Baru', child: Text('Baru')),
                    DropdownMenuItem(value: 'Perlu Servis / Bahan', child: Text('Perlu Servis / Bahan')),
                  ],
                  onChanged: (v) => setD(() => kondisi = v ?? kondisi),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: hargaCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Estimasi Harga Jual (Rp)', border: OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: catCtrl,
                  decoration: const InputDecoration(labelText: 'Catatan (Opsional)', border: OutlineInputBorder(), isDense: true),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );

    if (ok == true && namaCtrl.text.trim().isNotEmpty) {
      final item = StokPartItem(
        partId: 'PRT-${DateTime.now().millisecondsSinceEpoch}',
        unitId: unitId,
        namaPart: namaCtrl.text.trim(),
        kondisi: kondisi,
        estimasiHarga: _parseNum(hargaCtrl.text),
        statusStok: 'Tersedia',
        catatan: catCtrl.text.trim(),
        updatedAt: _nowStr(),
      );
      await DatabaseHelper.instance.upsertStokPart(item);
      widget.onDataChanged();
      await _load();
    }
  }

  Future<void> _jualCepatDialog(StokPartItem part) async {
    final nomCtrl = TextEditingController(text: part.estimasiHarga > 0 ? part.estimasiHarga.toStringAsFixed(0) : '');
    final buyerCtrl = TextEditingController();
    String metode = 'Cash';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text('Jual Cepat: ${part.namaPart}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nomCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Harga Jual Deal (Rp) *', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: buyerCtrl, decoration: const InputDecoration(labelText: 'Nama Pembeli', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: metode,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Pembayaran', border: OutlineInputBorder(), isDense: true),
                items: const [
                  DropdownMenuItem(value: 'Cash', child: Text('Cash (Lunas)')),
                  DropdownMenuItem(value: 'Transfer', child: Text('Transfer (Lunas)')),
                  DropdownMenuItem(value: 'Pending / Invoice', child: Text('Pending / Invoice')),
                ],
                onChanged: (v) => setD(() => metode = v ?? 'Cash'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Catat Terjual')),
          ],
        ),
      ),
    );

    if (ok == true) {
      final nom = _parseNum(nomCtrl.text);
      if (nom <= 0) return;
      final ts = DateTime.now().millisecondsSinceEpoch;
      final jualId = 'JUAL-$ts';
      final inv = 'INV-${_todayStr().replaceAll('-', '')}-${(ts % 10000).toString().padLeft(4, '0')}';

      await DatabaseHelper.instance.upsertPenjualan(PenjualanItem(
        jualId: jualId,
        unitId: part.unitId,
        tanggalJual: _todayStr(),
        jenisPenjualan: 'Jual Pisah / Eceran',
        namaItem: part.namaPart,
        pembeli: buyerCtrl.text.trim(),
        nominalJual: nom,
        metodeBayar: metode,
        statusBayar: metode == 'Pending / Invoice' ? 'BELUM BAYAR' : 'LUNAS',
        noInvoice: inv,
        catatan: 'Jual cepat dari Stok Part',
        updatedAt: _nowStr(),
      ));

      await DatabaseHelper.instance.upsertStokPart(StokPartItem(
        partId: part.partId,
        unitId: part.unitId,
        namaPart: part.namaPart,
        kondisi: part.kondisi,
        estimasiHarga: part.estimasiHarga,
        statusStok: 'Terjual',
        jualIdRef: jualId,
        catatan: part.catatan,
        updatedAt: _nowStr(),
      ));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${part.namaPart} terjual & otomatis mengurangi modal unit!')),
      );
      widget.onDataChanged();
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    const navy = Color(0xFF0F1E3A);
    const gold = Color(0xFFC9A227);
    const surface = Color(0xFFF8FAFC);
    const border = Color(0xFFE2E8F0);

    final tersediaCount = _parts.where((p) => p.statusStok == 'Tersedia').length;
    final terjualCount = _parts.where((p) => p.statusStok == 'Terjual').length;
    final filtered = _parts.where((p) {
      if (_filter == 'TERSEDIA') return p.statusStok == 'Tersedia';
      if (_filter == 'TERJUAL') return p.statusStok == 'Terjual';
      return true;
    }).toList();
    final double nilaiTersedia = _parts.where((p) => p.statusStok == 'Tersedia').fold(0, (a, b) => a + b.estimasiHarga);

    Widget kpiBox(String label, String value, String sub, IconData icon, Color accent) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 15, color: accent),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(label, style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700, fontWeight: FontWeight.w500)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(value, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: accent)),
            const SizedBox(height: 2),
            Text(sub, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 680;
        final kpiNilai = kpiBox('Estimasi Stok Tersedia', _rp.format(nilaiTersedia), '$tersediaCount item siap jual', Icons.inventory_2_outlined, navy);
        final kpiAktif = kpiBox('Part Tersedia', '$tersediaCount Item', 'Siap dijual cepat', Icons.check_circle_outline_rounded, const Color(0xFF15803D));
        final kpiTerjual = kpiBox('Part Terjual', '$terjualCount Item', 'Riwayat penjualan part', Icons.sell_outlined, const Color(0xFF1D4ED8));

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: border),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.025), blurRadius: 8, offset: const Offset(0, 2)),
                    ],
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.build_circle_outlined, color: navy, size: 20),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Stok Barang / Part Copotan',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: navy),
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: _showAddPartDialog,
                            style: FilledButton.styleFrom(
                              backgroundColor: navy,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.add, size: 16, color: gold),
                            label: const Text('Tambah', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (isWide)
                        Row(
                          children: [
                            Expanded(child: kpiNilai),
                            const SizedBox(width: 10),
                            Expanded(child: kpiAktif),
                            const SizedBox(width: 10),
                            Expanded(child: kpiTerjual),
                          ],
                        )
                      else ...[
                        kpiNilai,
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(child: kpiAktif),
                            const SizedBox(width: 8),
                            Expanded(child: kpiTerjual),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ('SEMUA', 'Semua (${_parts.length})'),
                    ('TERSEDIA', 'Tersedia ($tersediaCount)'),
                    ('TERJUAL', 'Terjual ($terjualCount)'),
                  ].map((pair) {
                    final active = _filter == pair.$1;
                    return ChoiceChip(
                      label: Text(
                        pair.$2,
                        style: TextStyle(fontSize: 12, fontWeight: active ? FontWeight.w600 : FontWeight.w500, color: active ? Colors.white : navy),
                      ),
                      selected: active,
                      selectedColor: navy,
                      backgroundColor: Colors.white,
                      side: BorderSide(color: active ? navy : border),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => _filter = pair.$1),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                if (filtered.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: border),
                    ),
                    child: Column(
                      children: [
                        Icon(Icons.inventory_2_outlined, size: 44, color: Colors.grey.shade400),
                        const SizedBox(height: 8),
                        Text('Belum ada stok part / barang lepasan.', style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _showAddPartDialog,
                          style: FilledButton.styleFrom(
                            backgroundColor: navy,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.add, size: 16, color: gold),
                          label: const Text('Tambah Stok Part'),
                        ),
                      ],
                    ),
                  )
                else
                  for (final p in filtered)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: border),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 6, offset: const Offset(0, 2)),
                        ],
                      ),
                      child: IntrinsicHeight(
                        child: Row(
                          children: [
                            Container(
                              width: 4,
                              decoration: BoxDecoration(
                                color: p.statusStok == 'Tersedia' ? const Color(0xFF16A34A) : Colors.grey.shade400,
                                borderRadius: const BorderRadius.only(topLeft: Radius.circular(14), bottomLeft: Radius.circular(14)),
                              ),
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  p.namaPart,
                                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: navy),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: (p.statusStok == 'Tersedia' ? const Color(0xFF16A34A) : Colors.grey.shade600).withValues(alpha: 0.12),
                                                  borderRadius: BorderRadius.circular(20),
                                                ),
                                                child: Text(
                                                  p.statusStok,
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.bold,
                                                    color: p.statusStok == 'Tersedia' ? const Color(0xFF15803D) : Colors.grey.shade700,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            _rp.format(p.estimasiHarga),
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: Color(0xFF1D4ED8)),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${p.kondisi}${p.catatan.isNotEmpty ? '  |  ${p.catatan}' : ''}',
                                            style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (p.statusStok == 'Tersedia') ...[
                                      const SizedBox(width: 8),
                                      FilledButton.icon(
                                        onPressed: () => _jualCepatDialog(p),
                                        style: FilledButton.styleFrom(
                                          backgroundColor: navy,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                        ),
                                        icon: const Icon(Icons.bolt_rounded, size: 15, color: gold),
                                        label: const Text('Jual', style: TextStyle(fontSize: 12)),
                                      ),
                                    ],
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, size: 20, color: Color(0xFFDC2626)),
                                      onPressed: () async {
                                        await DatabaseHelper.instance.deleteStokPart(p.partId);
                                        await _load();
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        );
      },
    );
  }
}