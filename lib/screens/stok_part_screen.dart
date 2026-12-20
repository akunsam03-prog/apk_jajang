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
    final filtered = _parts.where((p) {
      if (_filter == 'TERSEDIA') return p.statusStok == 'Tersedia';
      if (_filter == 'TERJUAL') return p.statusStok == 'Terjual';
      return true;
    }).toList();
    final double nilaiTersedia = _parts.where((p) => p.statusStok == 'Tersedia').fold(0, (a, b) => a + b.estimasiHarga);

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Stok Barang / Part Copotan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 4),
                      Text('Estimasi Stok Tersedia: ${_rp.format(nilaiTersedia)}', style: TextStyle(fontSize: 12, color: Colors.indigo.shade700, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                FilledButton.icon(onPressed: _showAddPartDialog, icon: const Icon(Icons.add, size: 16), label: const Text('Tambah')),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          children: [
            ChoiceChip(label: Text('Semua (${_parts.length})', style: const TextStyle(fontSize: 11)), selected: _filter == 'SEMUA', onSelected: (_) => setState(() => _filter = 'SEMUA')),
            ChoiceChip(label: const Text('Tersedia', style: TextStyle(fontSize: 11)), selected: _filter == 'TERSEDIA', onSelected: (_) => setState(() => _filter = 'TERSEDIA')),
            ChoiceChip(label: const Text('Terjual', style: TextStyle(fontSize: 11)), selected: _filter == 'TERJUAL', onSelected: (_) => setState(() => _filter = 'TERJUAL')),
          ],
        ),
        const SizedBox(height: 8),
        if (filtered.isEmpty)
          const Card(child: Padding(padding: EdgeInsets.all(20), child: Text('Belum ada stok part/barang lepasan.', textAlign: TextAlign.center)))
        else
          for (final p in filtered)
            Card(
              child: ListTile(
                title: Text('${p.namaPart} \u2022 ${_rp.format(p.estimasiHarga)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                subtitle: Text('${p.kondisi} \u2022 Status: ${p.statusStok}${p.catatan.isNotEmpty ? '\n${p.catatan}' : ''}', style: const TextStyle(fontSize: 12)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (p.statusStok == 'Tersedia')
                      FilledButton.tonal(
                        onPressed: () => _jualCepatDialog(p),
                        child: const Text('Jual', style: TextStyle(fontSize: 11)),
                      ),
                    IconButton(
                      icon: const Icon(Icons.delete, size: 18, color: Colors.red),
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
    );
  }
}