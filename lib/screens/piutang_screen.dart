import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db/database_helper.dart';
import '../db/piutang_helper.dart';
import '../models/jajang_models.dart';
import '../models/piutang_models.dart';
import '../widgets/nota_dialog.dart';

class PiutangScreen extends StatefulWidget {
  final ValueNotifier<int> refreshTrigger;
  final ValueNotifier<int>? addTrigger;
  final VoidCallback onDataChanged;

  const PiutangScreen({
    super.key,
    required this.refreshTrigger,
    this.addTrigger,
    required this.onDataChanged,
  });

  @override
  State<PiutangScreen> createState() => _PiutangScreenState();
}

class _PiutangScreenState extends State<PiutangScreen> {
  final _rp = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
  List<PiutangItem> _items = [];
  List<UnitSummary> _units = [];
  String _filter = 'Semua';
  bool _loading = true;

  void _onAddTriggered() => _showFormDialog();

  @override
  void initState() {
    super.initState();
    widget.refreshTrigger.addListener(_load);
    widget.addTrigger?.addListener(_onAddTriggered);
    _load();
  }

  @override
  void dispose() {
    widget.refreshTrigger.removeListener(_load);
    widget.addTrigger?.removeListener(_onAddTriggered);
    super.dispose();
  }

  Future<void> _load() async {
    final pList = await PiutangHelper.instance.getAllPiutang();
    final uList = await DatabaseHelper.instance.getAllUnitSummaries();
    if (!mounted) return;
    setState(() {
      _items = pList;
      _units = uList;
      _loading = false;
    });
  }

  String _nowStr() => DateTime.now().toIso8601String().substring(0, 19).replaceAll('T', ' ');
  String _todayStr() => DateTime.now().toIso8601String().substring(0, 10);

  Future<void> _showFormDialog({PiutangItem? existing}) async {
    final nextNo = existing?.noUrut ?? (_items.length + 1).toString().padLeft(3, '0');
    final noCtrl = TextEditingController(text: nextNo);
    final namaCtrl = TextEditingController(text: existing?.namaCustomer ?? '');
    final unitCtrl = TextEditingController(text: existing?.namaUnit ?? '');
    final modalCtrl = TextEditingController(text: existing != null ? existing.modalUnit.toStringAsFixed(0) : '');
    final jualCtrl = TextEditingController(text: existing != null ? existing.hargaJual.toStringAsFixed(0) : '');
    final dpCtrl = TextEditingController(text: existing != null ? existing.dp.toStringAsFixed(0) : '0');
    final jangkaCtrl = TextEditingController(text: existing?.jangka ?? '6 Bulan');
    final dendaCtrl = TextEditingController(text: existing != null ? existing.denda.toStringAsFixed(0) : '0');
    final catCtrl = TextEditingController(text: existing?.catatan ?? '');
    String selectedUnitId = existing?.unitId ?? '';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing == null ? 'Tambah Pembelian Non-Lunas / Hutang' : 'Edit Data Piutang'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_units.isNotEmpty) ...[
                  DropdownButtonFormField<String>(
                    value: _units.any((u) => u.unit.unitId == selectedUnitId) ? selectedUnitId : '',
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Ambil dari Unit (Otomatis isi Modal)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('-- Input Unit Manual --')),
                      ..._units.map((u) => DropdownMenuItem(
                            value: u.unit.unitId,
                            child: Text(
                              '[${u.unit.noUnit}] ${u.unit.namaUnit}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          )),
                    ],
                    onChanged: (val) {
                      setS(() {
                        selectedUnitId = val ?? '';
                        if (selectedUnitId.isNotEmpty) {
                          final match = _units.firstWhere((u) => u.unit.unitId == selectedUnitId);
                          unitCtrl.text = match.unit.namaUnit;
                          modalCtrl.text = match.totalModal.toStringAsFixed(0);
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    SizedBox(
                      width: 80,
                      child: TextField(
                        controller: noCtrl,
                        decoration: const InputDecoration(labelText: 'NO *', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: namaCtrl,
                        decoration: const InputDecoration(labelText: 'NAMA Customer *', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: unitCtrl,
                  decoration: const InputDecoration(labelText: 'NAMA UNIT *', border: OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: modalCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Modal Unit (Rp)', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: jualCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Harga Jual (Rp) *', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: dpCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'DP (Rp)', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: jangkaCtrl,
                        decoration: const InputDecoration(labelText: 'JANGKA (Tenor)', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: dendaCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'DENDA Awal (Rp, opsional)', border: OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: catCtrl,
                  decoration: const InputDecoration(labelText: 'Catatan (Opsional)', border: OutlineInputBorder(), isDense: true),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            FilledButton(
              onPressed: () async {
                final nama = namaCtrl.text.trim();
                final namaUnit = unitCtrl.text.trim();
                final jual = double.tryParse(jualCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
                if (nama.isEmpty || namaUnit.isEmpty || jual <= 0) return;

                final modal = double.tryParse(modalCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
                final dp = double.tryParse(dpCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
                final denda = double.tryParse(dendaCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

                final item = PiutangItem(
                  piutangId: existing?.piutangId ?? 'PTG-${DateTime.now().millisecondsSinceEpoch}',
                  noUrut: noCtrl.text.trim().isEmpty ? nextNo : noCtrl.text.trim(),
                  unitId: selectedUnitId,
                  namaCustomer: nama,
                  namaUnit: namaUnit,
                  modalUnit: modal,
                  hargaJual: jual,
                  dp: dp,
                  jangka: jangkaCtrl.text.trim().isEmpty ? '-' : jangkaCtrl.text.trim(),
                  angsuranKe: existing?.angsuranKe ?? 0,
                  totalAngsuran: existing?.totalAngsuran ?? 0,
                  denda: existing != null ? existing.denda : denda,
                  catatan: catCtrl.text.trim(),
                  updatedAt: _nowStr(),
                );
                await PiutangHelper.instance.upsertPiutang(item);
                if (ctx.mounted) Navigator.pop(ctx);
                widget.onDataChanged();
                await _load();
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  void _openDetail(PiutangItem item) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PiutangDetailScreen(
          piutangId: item.piutangId,
          initialItem: item,
          onDataChanged: widget.onDataChanged,
          onEditParent: (p) => _showFormDialog(existing: p),
        ),
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    const navy = Color(0xFF0F1E3A);
    const gold = Color(0xFFC9A227);
    const surface = Color(0xFFF8FAFC);
    const border = Color(0xFFE2E8F0);

    final filtered = _items.where((e) {
      if (_filter == 'Belum Lunas') return !e.isLunas;
      if (_filter == 'Lunas') return e.isLunas;
      return true;
    }).toList();

    final double totalSisa = _items.fold(0, (a, b) => a + b.selisihPembayaran);
    final double totalMasuk = _items.fold(0, (a, b) => a + b.totalDibayar);
    final double totalKredit = _items.fold(0, (a, b) => a + b.hargaJual);
    final int aktifCount = _items.where((e) => !e.isLunas).length;
    final int lunasCount = _items.length - aktifCount;
    final double pctTertagih = totalKredit > 0 ? ((totalMasuk / totalKredit) * 100).clamp(0, 100) : 0;

    Widget kpiBox({
      required String label,
      required String value,
      required String sub,
      required IconData icon,
      required Color accent,
    }) {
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
                  child: Text(
                    label,
                    style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700, fontWeight: FontWeight.w500),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: accent),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              sub,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 680;
        final kpiSisa = kpiBox(
          label: 'Sisa Piutang',
          value: _rp.format(totalSisa),
          sub: '$aktifCount customer belum lunas',
          icon: Icons.schedule_rounded,
          accent: const Color(0xFFD97706),
        );
        final kpiMasuk = kpiBox(
          label: 'Total Sudah Masuk',
          value: _rp.format(totalMasuk),
          sub: 'DP & angsuran terbayar',
          icon: Icons.check_circle_outline_rounded,
          accent: const Color(0xFF15803D),
        );
        final kpiTotal = kpiBox(
          label: 'Total Nilai Kredit',
          value: _rp.format(totalKredit),
          sub: '${pctTertagih.toStringAsFixed(1)}% sudah tertagih',
          icon: Icons.account_balance_wallet_outlined,
          accent: navy,
        );

        return RefreshIndicator(
          onRefresh: _load,
          child: Align(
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
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.credit_score_rounded, color: navy, size: 20),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Ringkasan Piutang & Angsuran',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: navy),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: navy.withValues(alpha: 0.07),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '${_items.length} Customer',
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: navy),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (isWide)
                          Row(
                            children: [
                              Expanded(child: kpiSisa),
                              const SizedBox(width: 10),
                              Expanded(child: kpiMasuk),
                              const SizedBox(width: 10),
                              Expanded(child: kpiTotal),
                            ],
                          )
                        else ...[
                          Row(
                            children: [
                              Expanded(child: kpiSisa),
                              const SizedBox(width: 8),
                              Expanded(child: kpiMasuk),
                            ],
                          ),
                          const SizedBox(height: 8),
                          kpiTotal,
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ('Semua', 'Semua (${_items.length})'),
                      ('Belum Lunas', 'Belum Lunas ($aktifCount)'),
                      ('Lunas', 'Lunas ($lunasCount)'),
                    ].map((pair) {
                      final key = pair.$1;
                      final label = pair.$2;
                      final active = _filter == key;
                      return ChoiceChip(
                        label: Text(
                          label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                            color: active ? Colors.white : navy,
                          ),
                        ),
                        selected: active,
                        selectedColor: navy,
                        backgroundColor: Colors.white,
                        side: BorderSide(color: active ? navy : border),
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _filter = key),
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
                          Icon(Icons.credit_score_outlined, size: 44, color: Colors.grey.shade400),
                          const SizedBox(height: 8),
                          Text(
                            'Belum ada data customer piutang di kategori ini.',
                            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () => _showFormDialog(),
                            style: FilledButton.styleFrom(
                              backgroundColor: navy,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.add, size: 18, color: gold),
                            label: const Text('Tambah Customer Piutang'),
                          ),
                        ],
                      ),
                    )
                  else
                    ...filtered.map((item) {
                      final double progress = item.hargaJual > 0 ? (item.pokokDibayar / item.hargaJual).clamp(0.0, 1.0) : 0.0;
                      final double pct = progress * 100;
                      final Color accent = item.isLunas ? const Color(0xFF16A34A) : const Color(0xFFD97706);

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: item.isLunas ? const Color(0xFFBBF7D0) : border),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.025),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => _openDetail(item),
                            child: IntrinsicHeight(
                              child: Row(
                                children: [
                                  Container(
                                    width: 4,
                                    decoration: BoxDecoration(
                                      color: accent,
                                      borderRadius: const BorderRadius.only(
                                        topLeft: Radius.circular(14),
                                        bottomLeft: Radius.circular(14),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: navy,
                                                  borderRadius: BorderRadius.circular(7),
                                                ),
                                                child: Text(
                                                  'NO ${item.noUrut}',
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                    color: gold,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Text(
                                                  item.namaCustomer,
                                                  style: const TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.bold,
                                                    color: navy,
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: accent.withValues(alpha: 0.12),
                                                  borderRadius: BorderRadius.circular(20),
                                                ),
                                                child: Text(
                                                  item.statusPiutang,
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.bold,
                                                    color: accent,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            '${item.namaUnit}  |  Jangka: ${item.jangka}  |  Angsuran ke-${item.angsuranKe}',
                                            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                                          ),
                                          const SizedBox(height: 10),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                            decoration: BoxDecoration(
                                              color: surface,
                                              borderRadius: BorderRadius.circular(10),
                                              border: Border.all(color: border),
                                            ),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text('Harga Jual', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                                                      Text(_rp.format(item.hargaJual), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: navy)),
                                                    ],
                                                  ),
                                                ),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text('Sudah Masuk', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                                                      Text(_rp.format(item.totalDibayar), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF15803D))),
                                                    ],
                                                  ),
                                                ),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.end,
                                                    children: [
                                                      Text('Sisa Tagihan', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                                                      Text(
                                                        _rp.format(item.selisihPembayaran),
                                                        style: TextStyle(
                                                          fontSize: 12.5,
                                                          fontWeight: FontWeight.bold,
                                                          color: item.isLunas ? const Color(0xFF15803D) : const Color(0xFFDC2626),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: ClipRRect(
                                                  borderRadius: BorderRadius.circular(6),
                                                  child: LinearProgressIndicator(
                                                    value: progress,
                                                    minHeight: 6,
                                                    backgroundColor: border,
                                                    valueColor: AlwaysStoppedAnimation<Color>(item.isLunas ? const Color(0xFF16A34A) : gold),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Text(
                                                '${pct.toStringAsFixed(0)}%',
                                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.grey.shade700),
                                              ),
                                              const SizedBox(width: 6),
                                              Icon(Icons.chevron_right_rounded, size: 18, color: Colors.grey.shade500),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class PiutangDetailScreen extends StatefulWidget {
  final String piutangId;
  final PiutangItem initialItem;
  final VoidCallback onDataChanged;
  final Future<void> Function(PiutangItem item) onEditParent;

  const PiutangDetailScreen({
    super.key,
    required this.piutangId,
    required this.initialItem,
    required this.onDataChanged,
    required this.onEditParent,
  });

  @override
  State<PiutangDetailScreen> createState() => _PiutangDetailScreenState();
}

class _PiutangDetailScreenState extends State<PiutangDetailScreen> {
  final _rp = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
  late PiutangItem _item;
  List<AngsuranItem> _angsuran = [];

  @override
  void initState() {
    super.initState();
    _item = widget.initialItem;
    _reload();
  }

  Future<void> _reload() async {
    final all = await PiutangHelper.instance.getAllPiutang();
    final found = all.where((e) => e.piutangId == widget.piutangId).toList();
    final riwayat = await PiutangHelper.instance.getAngsuranByPiutang(widget.piutangId);
    if (!mounted) return;
    if (found.isEmpty) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _item = found.first;
      _angsuran = riwayat;
    });
  }

  String _nowStr() => DateTime.now().toIso8601String().substring(0, 19).replaceAll('T', ' ');
  String _todayStr() => DateTime.now().toIso8601String().substring(0, 10);

  void _bukaNotaAngsuran(AngsuranItem a) {
    final unitForNota = UnitModel(
      unitId: _item.unitId.isEmpty ? _item.piutangId : _item.unitId,
      noUnit: _item.noUrut,
      namaUnit: _item.namaUnit,
      namaProyek: 'Angsuran ${_item.jangka}',
      tanggalMasuk: a.tanggalBayar,
      statusUnit: _item.statusPiutang,
      catatan: _item.catatan,
      updatedAt: a.updatedAt,
    );
    final dendaInfo = a.denda > 0 ? ' + Denda ${_rp.format(a.denda)}' : '';
    final saleForNota = PenjualanItem(
      jualId: a.angsuranId,
      unitId: unitForNota.unitId,
      tanggalJual: a.tanggalBayar,
      jenisPenjualan: 'Pembayaran Angsuran',
      namaItem: 'Angsuran ke-${a.angsuranKe} (${_item.jangka}) - ${_item.namaUnit}$dendaInfo',
      pembeli: _item.namaCustomer,
      nominalJual: a.totalBayar,
      metodeBayar: a.metodeBayar,
      statusBayar: 'LUNAS',
      noInvoice: 'KWT-${_item.noUrut}-KE${a.angsuranKe}',
      catatan: 'DP: ${_rp.format(_item.dp)} | Total Masuk: ${_rp.format(_item.totalDibayar)} | Sisa: ${_rp.format(_item.selisihPembayaran)}',
      updatedAt: a.updatedAt,
    );
    showNotaPenjualanDialog(context, unit: unitForNota, sale: saleForNota);
  }

  Future<void> _showAddAngsuranDialog() async {
    final keCtrl = TextEditingController(text: (_item.angsuranKe + 1).toString());
    final nomCtrl = TextEditingController();
    final dendaCtrl = TextEditingController(text: '0');
    final catCtrl = TextEditingController();
    String metode = 'Cash';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('Catat Angsuran (${_item.namaCustomer})'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: keCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Angsuran Ke-', border: OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nomCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Nominal Angsuran (Rp) *', border: OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: dendaCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Denda Keterlambatan (Rp)', border: OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: metode,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Metode Bayar', border: OutlineInputBorder(), isDense: true),
                  items: const ['Cash', 'Transfer'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                  onChanged: (v) => setS(() => metode = v ?? 'Cash'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: catCtrl,
                  decoration: const InputDecoration(labelText: 'Catatan (Opsional)', border: OutlineInputBorder(), isDense: true),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            FilledButton(
              onPressed: () async {
                final nom = double.tryParse(nomCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
                if (nom <= 0) return;
                final ke = int.tryParse(keCtrl.text.trim()) ?? (_item.angsuranKe + 1);
                final denda = double.tryParse(dendaCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

                final ang = AngsuranItem(
                  angsuranId: 'ANG-${DateTime.now().millisecondsSinceEpoch}',
                  piutangId: _item.piutangId,
                  noUrut: _item.noUrut,
                  namaCustomer: _item.namaCustomer,
                  namaUnit: _item.namaUnit,
                  dp: _item.dp,
                  angsuranKe: ke,
                  jangka: _item.jangka,
                  nominalAngsuran: nom,
                  denda: denda,
                  tanggalBayar: _todayStr(),
                  metodeBayar: metode,
                  catatan: catCtrl.text.trim(),
                  updatedAt: _nowStr(),
                );
                await PiutangHelper.instance.addAngsuran(_item, ang);
                if (ctx.mounted) Navigator.pop(ctx);
                widget.onDataChanged();
                await _reload();
                if (mounted) _bukaNotaAngsuran(ang);
              },
              child: const Text('Simpan Angsuran'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Data Piutang?'),
        content: Text('Piutang atas nama "${_item.namaCustomer}" (${_item.namaUnit}) akan dihapus & disinkronkan ke Google Sheets.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await PiutangHelper.instance.softDeletePiutang(_item.piutangId);
      widget.onDataChanged();
      if (mounted) Navigator.pop(context);
    }
  }

  Widget _infoRow(String label, String value, {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: Colors.grey.shade700, fontWeight: FontWeight.w500)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13,
                fontWeight: bold ? FontWeight.bold : FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniKpi(String title, String val, Color color) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(title, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
          const SizedBox(height: 3),
          Text(val, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color), overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxVal = [
      _item.modalUnit,
      _item.hargaJual,
      _item.selisihPembayaran,
      _item.profitEstimasi.abs(),
      1000000.0,
    ].reduce((a, b) => a > b ? a : b);

    return Scaffold(
      appBar: AppBar(
        title: Text('Detail Piutang #${_item.noUrut}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        actions: [
          IconButton(
            tooltip: 'Edit Data Piutang',
            icon: const Icon(Icons.edit),
            onPressed: () async {
              await widget.onEditParent(_item);
              await _reload();
            },
          ),
          IconButton(
            tooltip: 'Hapus Piutang',
            icon: const Icon(Icons.delete_outline, color: Colors.red),
            onPressed: _confirmDelete,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          // 1. Kartu Rincian Pembayaran Customer (NO, NAMA, NAMA UNIT, DP, ANGSURAN KE, JANGKA, DENDA, TOTAL)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Rincian Transaksi Customer', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: _item.isLunas ? Colors.green.shade100 : Colors.orange.shade100,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _item.statusPiutang,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: _item.isLunas ? Colors.green.shade900 : Colors.orange.shade900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 18),
                  _infoRow('NO', _item.noUrut, bold: true),
                  _infoRow('NAMA', _item.namaCustomer, bold: true),
                  _infoRow('NAMA UNIT', _item.namaUnit),
                  _infoRow('DP', _rp.format(_item.dp)),
                  _infoRow('ANGSURAN KE', _item.angsuranKe == 0 ? '0 (Baru DP)' : 'Ke-${_item.angsuranKe}'),
                  _infoRow('JANGKA', _item.jangka),
                  _infoRow('DENDA', _rp.format(_item.denda), color: _item.denda > 0 ? Colors.red.shade700 : null),
                  const Divider(height: 16),
                  _infoRow('TOTAL (DP + Angsuran + Denda)', _rp.format(_item.totalDibayar), bold: true, color: Colors.indigo.shade800),
                  if (_item.catatan.isNotEmpty) _infoRow('CATATAN', _item.catatan),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await widget.onEditParent(_item);
                        await _reload();
                      },
                      icon: const Icon(Icons.edit_note, size: 17),
                      label: const Text('Lengkapi / Edit DP, Jangka & Denda', style: TextStyle(fontSize: 12)),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 10),

          // 2. Grafik Gambaran: Modal, Harga Jual, Selisih Pembayaran, Profit Estimasi
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Grafik Gambaran Keuangan', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    childAspectRatio: 2.6,
                    children: [
                      _miniKpi('Modal', _rp.format(_item.modalUnit), Colors.indigo),
                      _miniKpi('Harga Jual', _rp.format(_item.hargaJual), Colors.teal),
                      _miniKpi('Selisih Pembayaran', _rp.format(_item.selisihPembayaran), Colors.orange.shade800),
                      _miniKpi(
                        'Profit Estimasi',
                        _rp.format(_item.profitEstimasi),
                        _item.profitEstimasi >= 0 ? Colors.green.shade700 : Colors.red.shade700,
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 210,
                    child: BarChart(
                      BarChartData(
                        maxY: maxVal * 1.2,
                        minY: 0,
                        gridData: const FlGridData(show: true, drawVerticalLine: false),
                        borderData: FlBorderData(show: false),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 42,
                              getTitlesWidget: (v, _) => Text(
                                '${(v / 1000000).toStringAsFixed(0)}jt',
                                style: const TextStyle(fontSize: 10),
                              ),
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 34,
                              getTitlesWidget: (v, _) {
                                const labels = ['Modal', 'Harga\nJual', 'Selisih\nBayar', 'Profit\nEstimasi'];
                                final idx = v.toInt();
                                if (idx < 0 || idx >= labels.length) return const SizedBox();
                                return Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(labels[idx], textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                                );
                              },
                            ),
                          ),
                        ),
                        barGroups: [
                          BarChartGroupData(x: 0, barRods: [BarChartRodData(toY: _item.modalUnit, color: Colors.indigo, width: 22, borderRadius: BorderRadius.circular(5))]),
                          BarChartGroupData(x: 1, barRods: [BarChartRodData(toY: _item.hargaJual, color: Colors.teal, width: 22, borderRadius: BorderRadius.circular(5))]),
                          BarChartGroupData(x: 2, barRods: [BarChartRodData(toY: _item.selisihPembayaran, color: Colors.orange, width: 22, borderRadius: BorderRadius.circular(5))]),
                          BarChartGroupData(
                            x: 3,
                            barRods: [
                              BarChartRodData(
                                toY: _item.profitEstimasi.abs(),
                                color: _item.profitEstimasi >= 0 ? Colors.green : Colors.red,
                                width: 22,
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 10),

          // 3. Riwayat Angsuran & Tombol Tambah Angsuran
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Riwayat Angsuran', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                      FilledButton.tonalIcon(
                        onPressed: _showAddAngsuranDialog,
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Bayar Angsuran', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_angsuran.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text('Belum ada angsuran masuk (baru DP).', style: TextStyle(fontSize: 12, color: Colors.grey)),
                    )
                  else
                    ..._angsuran.map((a) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            radius: 15,
                            backgroundColor: Colors.indigo.shade50,
                            child: Text('${a.angsuranKe}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.indigo.shade800)),
                          ),
                          title: Text('Angsuran ke-${a.angsuranKe} \u2022 ${_rp.format(a.nominalAngsuran)}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                          subtitle: Text(
                            '${a.tanggalBayar} (${a.metodeBayar})${a.denda > 0 ? ' \u2022 Denda: ${_rp.format(a.denda)}' : ''}${a.catatan.isNotEmpty ? ' \u2022 ${a.catatan}' : ''}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Nota Angsuran PDF',
                                icon: const Icon(Icons.receipt_long, size: 19, color: Colors.indigo),
                                onPressed: () => _bukaNotaAngsuran(a),
                              ),
                              IconButton(
                                tooltip: 'Hapus Angsuran',
                                icon: const Icon(Icons.delete, size: 18, color: Colors.red),
                                onPressed: () async {
                                  await PiutangHelper.instance.softDeleteAngsuran(a.angsuranId, _item.piutangId);
                                  widget.onDataChanged();
                                  await _reload();
                                },
                              ),
                            ],
                          ),
                        )),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}