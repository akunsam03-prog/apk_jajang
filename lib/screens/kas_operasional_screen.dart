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

    const navy = Color(0xFF0F1E3A);
    const gold = Color(0xFFC9A227);
    const surface = Color(0xFFF8FAFC);
    const border = Color(0xFFE2E8F0);

    final double masuk = _items.where((e) => e.tipeKas == 'Masuk').fold(0, (a, b) => a + b.nominal);
    final double keluar = _items.where((e) => e.tipeKas == 'Keluar').fold(0, (a, b) => a + b.nominal);
    final int countMasuk = _items.where((e) => e.tipeKas == 'Masuk').length;
    final int countKeluar = _items.where((e) => e.tipeKas == 'Keluar').length;
    final double saldo = masuk - keluar;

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
                      const Icon(Icons.account_balance_outlined, color: navy, size: 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Kas & Operasional Umum',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: navy),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: _showAddKasDialog,
                        style: FilledButton.styleFrom(
                          backgroundColor: navy,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.add, size: 16, color: gold),
                        label: const Text('Catat', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: kpiBox('Kas Masuk', _rp.format(masuk), '$countMasuk transaksi masuk', Icons.arrow_downward_rounded, const Color(0xFF15803D))),
                      const SizedBox(width: 10),
                      Expanded(child: kpiBox('Kas Keluar', _rp.format(keluar), '$countKeluar transaksi keluar', Icons.arrow_upward_rounded, const Color(0xFFDC2626))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: navy,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'SALDO OPERASIONAL',
                          style: TextStyle(
                            color: Color(0xFFCBD5E1),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.6,
                          ),
                        ),
                        Text(
                          '${saldo >= 0 ? '+' : ''}${_rp.format(saldo)}',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: saldo >= 0 ? const Color(0xFF4ADE80) : const Color(0xFFFCA5A5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_items.isEmpty)
              Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: border),
                ),
                child: Column(
                  children: [
                    Icon(Icons.receipt_outlined, size: 44, color: Colors.grey.shade400),
                    const SizedBox(height: 8),
                    Text('Belum ada catatan kas operasional umum.', style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _showAddKasDialog,
                      style: FilledButton.styleFrom(
                        backgroundColor: navy,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.add, size: 16, color: gold),
                      label: const Text('Catat Kas Pertama'),
                    ),
                  ],
                ),
              )
            else
              for (final k in _items)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: border),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        Container(
                          width: 4,
                          decoration: BoxDecoration(
                            color: k.tipeKas == 'Masuk' ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                            borderRadius: const BorderRadius.only(topLeft: Radius.circular(12), bottomLeft: Radius.circular(12)),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(7),
                                  decoration: BoxDecoration(
                                    color: (k.tipeKas == 'Masuk' ? const Color(0xFF16A34A) : const Color(0xFFDC2626)).withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(
                                    k.tipeKas == 'Masuk' ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                                    color: k.tipeKas == 'Masuk' ? const Color(0xFF15803D) : const Color(0xFFDC2626),
                                    size: 16,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        k.kategori,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: navy),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${k.tanggal}${k.deskripsi.isNotEmpty ? '  |  ${k.deskripsi}' : ''}',
                                        style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${k.tipeKas == 'Masuk' ? '+' : '-'}${_rp.format(k.nominal)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13.5,
                                    color: k.tipeKas == 'Masuk' ? const Color(0xFF15803D) : const Color(0xFFDC2626),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, size: 19, color: Color(0xFFDC2626)),
                                  onPressed: () async {
                                    await DatabaseHelper.instance.deleteKasOperasional(k.kasId);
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
  }
}