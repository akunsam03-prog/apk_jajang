import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db/database_helper.dart';
import '../models/jajang_models.dart';

class KasOperasionalScreen extends StatefulWidget {
  final ValueNotifier<int> refreshTrigger;
  final VoidCallback onDataChanged;
  const KasOperasionalScreen({super.key, required this.refreshTrigger, required this.onDataChanged});

  @override
  State<KasOperasionalScreen> createState() => _KasOperasionalScreenState();
}

class _KasOperasionalScreenState extends State<KasOperasionalScreen> {
  final _rp = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
  List<KasOperasionalItem> _items = [];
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
    final rows = await DatabaseHelper.instance.getAllKasOperasional();
    if (!mounted) return;
    setState(() {
      _items = rows;
      _loading = false;
    });
  }

  Future<void> _showAddKasDialog() async {
    String tipe = 'Keluar';
    final katCtrl = TextEditingController(text: 'Operasional Gudang');
    final deskCtrl = TextEditingController();
    final nomCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Catat Kas & Operasional'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: tipe,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Tipe Arus Kas', border: OutlineInputBorder(), isDense: true),
                  items: const [
                    DropdownMenuItem(value: 'Keluar', child: Text('Kas Keluar (Pengeluaran)')),
                    DropdownMenuItem(value: 'Masuk', child: Text('Kas Masuk (Pemasukan)')),
                  ],
                  onChanged: (v) => setD(() => tipe = v ?? 'Keluar'),
                ),
                const SizedBox(height: 8),
                TextField(controller: katCtrl, decoration: const InputDecoration(labelText: 'Kategori', hintText: 'Listrik / Sewa / Kuli / Bensin', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: deskCtrl, decoration: const InputDecoration(labelText: 'Keterangan', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: nomCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nominal (Rp) *', border: OutlineInputBorder(), isDense: true)),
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

    if (ok == true) {
      final nom = double.tryParse(nomCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      if (nom <= 0) return;
      final now = DateTime.now().toIso8601String();
      await DatabaseHelper.instance.insertKasOperasional(KasOperasionalItem(
        kasId: 'KAS-${DateTime.now().millisecondsSinceEpoch}',
        tanggal: now.substring(0, 10),
        tipeKas: tipe,
        kategori: katCtrl.text.trim().isEmpty ? 'Umum' : katCtrl.text.trim(),
        deskripsi: deskCtrl.text.trim(),
        nominal: nom,
        updatedAt: now.substring(0, 19).replaceAll('T', ' '),
      ));
      widget.onDataChanged();
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final double masuk = _items.where((e) => e.tipeKas == 'Masuk').fold(0, (a, b) => a + b.nominal);
    final double keluar = _items.where((e) => e.tipeKas == 'Keluar').fold(0, (a, b) => a + b.nominal);
    final double saldo = masuk - keluar;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Kas & Operasional Umum', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    FilledButton.icon(onPressed: _showAddKasDialog, icon: const Icon(Icons.add, size: 16), label: const Text('Catat')),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Kas Masuk: ${_rp.format(masuk)}', style: TextStyle(color: Colors.green.shade700, fontSize: 13)),
                Text('Kas Keluar: ${_rp.format(keluar)}', style: TextStyle(color: Colors.red.shade700, fontSize: 13)),
                const Divider(),
                Text(
                  'Saldo Operasional: ${saldo >= 0 ? '+' : ''}${_rp.format(saldo)}',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: saldo >= 0 ? Colors.green.shade800 : Colors.red.shade800),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (_items.isEmpty)
          const Card(child: Padding(padding: EdgeInsets.all(20), child: Text('Belum ada catatan kas operasional umum.', textAlign: TextAlign.center)))
        else
          for (final k in _items)
            Card(
              child: ListTile(
                dense: true,
                leading: Icon(
                  k.tipeKas == 'Masuk' ? Icons.arrow_downward : Icons.arrow_upward,
                  color: k.tipeKas == 'Masuk' ? Colors.green : Colors.red,
                ),
                title: Text('${k.kategori} \u2022 ${_rp.format(k.nominal)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                subtitle: Text('${k.tanggal}${k.deskripsi.isNotEmpty ? ' \u2022 ${k.deskripsi}' : ''}', style: const TextStyle(fontSize: 12)),
                trailing: IconButton(
                  icon: const Icon(Icons.delete, size: 18, color: Colors.red),
                  onPressed: () async {
                    await DatabaseHelper.instance.deleteKasOperasional(k.kasId);
                    await _load();
                  },
                ),
              ),
            ),
      ],
    );
  }
}