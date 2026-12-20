import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db/database_helper.dart';
import '../models/jajang_models.dart';

class LaporanScreen extends StatefulWidget {
  final ValueNotifier<int> refreshTrigger;
  const LaporanScreen({super.key, required this.refreshTrigger});

  @override
  State<LaporanScreen> createState() => _LaporanScreenState();
}

class _LaporanScreenState extends State<LaporanScreen> {
  final _rp = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
  List<UnitSummary> _units = [];
  List<PenjualanItem> _unpaid = [];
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
    final data = await DatabaseHelper.instance.getAllUnitSummaries();
    final unpaid = await DatabaseHelper.instance.getAllUnpaidSales();
    if (!mounted) return;
    setState(() {
      _units = data;
      _unpaid = unpaid;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final double totalModal = _units.fold(0, (a, b) => a + b.totalModal);
    final double totalJual = _units.fold(0, (a, b) => a + b.totalPenjualan);
    final double totalLunas = _units.fold(0, (a, b) => a + b.totalLunas);
    final double totalBelum = _units.fold(0, (a, b) => a + b.totalBelumBayar);
    final double totalSelisih = totalJual - totalModal;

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
                const Text('Rekap Keseluruhan Semua Proyek', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 8),
                Text('Total Modal: ${_rp.format(totalModal)}'),
                Text('Total Penjualan: ${_rp.format(totalJual)}'),
                Text('  - Sudah Lunas (Masuk Kas): ${_rp.format(totalLunas)}', style: TextStyle(color: Colors.green.shade800)),
                Text('  - Pending / Belum Bayar: ${_rp.format(totalBelum)}', style: TextStyle(color: Colors.orange.shade900, fontWeight: FontWeight.w600)),
                const Divider(),
                Text(
                  'Selisih / Laba: ${totalSelisih >= 0 ? '+' : ''}${_rp.format(totalSelisih)}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: totalSelisih >= 0 ? Colors.green.shade700 : Colors.red.shade700,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Daftar Evaluasi Tagihan Belum Bayar Lintas Semua Unit
        if (_unpaid.isNotEmpty) ...[
          Text(
            'Evaluasi Tagihan Belum Bayar (${_unpaid.length} Invoice)',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.orange.shade900),
          ),
          const SizedBox(height: 6),
          for (final s in _unpaid)
            Card(
              color: Colors.orange.shade50,
              child: ListTile(
                dense: true,
                title: Text('${s.namaItem} \u2022 ${_rp.format(s.nominalJual)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('Pembeli: ${s.pembeli.isEmpty ? '-' : s.pembeli} \u2022 ${s.tanggalJual}\n${s.noInvoice}'),
                isThreeLine: true,
                trailing: FilledButton.tonal(
                  onPressed: () async {
                    await DatabaseHelper.instance.markPenjualanLunas(s.jualId, s.unitId, 'Transfer');
                    widget.refreshTrigger.value++;
                    await _load();
                  },
                  child: const Text('Lunasi', style: TextStyle(fontSize: 12)),
                ),
              ),
            ),
          const SizedBox(height: 10),
        ],

        const Text('Performa Per Unit / Proyek', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        const SizedBox(height: 6),
        for (final u in _units)
          Card(
            child: ListTile(
              title: Text('[${u.unit.noUnit}] ${u.unit.namaUnit}', style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                '${u.unit.namaProyek}\nModal: ${_rp.format(u.totalModal)} \u2022 Jual: ${_rp.format(u.totalPenjualan)}',
              ),
              isThreeLine: true,
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${u.isProfit ? '+' : ''}${_rp.format(u.selisih)}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: u.isProfit ? Colors.green.shade700 : Colors.red.shade700,
                    ),
                  ),
                  Text('${u.marginPersen.toStringAsFixed(1)}%', style: const TextStyle(fontSize: 11)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}