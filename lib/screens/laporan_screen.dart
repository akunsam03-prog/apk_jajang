import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db/database_helper.dart';
import '../models/jajang_models.dart';
import '../services/excel_export_service.dart';

class LaporanScreen extends StatefulWidget {
  final ValueNotifier<int> refreshTrigger;
  const LaporanScreen({super.key, required this.refreshTrigger});

  @override
  State<LaporanScreen> createState() => _LaporanScreenState();
}

class _LaporanScreenState extends State<LaporanScreen> {
  static const _navy = Color(0xFF0F1E3A);
  static const _gold = Color(0xFFC9A227);
  static const _surface = Color(0xFFF8FAFC);
  static const _border = Color(0xFFE2E8F0);

  final _rp = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
  List<UnitSummary> _units = [];
  List<PenjualanItem> _unpaid = [];
  bool _loading = true;
  bool _exporting = false;
  String _preset = 'month';
  DateTime? _startDate = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime? _endDate = DateTime.now();

  String _fmtDate(DateTime? d) => d == null ? 'Semua' : DateFormat('dd/MM/yyyy').format(d);

  Future<void> _pickDate(bool isStart) async {
    final now = DateTime.now();
    final initial = isStart ? (_startDate ?? DateTime(now.year, now.month, 1)) : (_endDate ?? now);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() {
        _preset = 'custom';
        if (isStart) {
          _startDate = picked;
        } else {
          _endDate = picked;
        }
      });
    }
  }

  Future<void> _exportExcel() async {
    setState(() => _exporting = true);
    try {
      final res = await ExcelExportService.exportAllToExcel(
        startDate: _startDate,
        endDate: _endDate,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Excel siap (${res.totalRows} baris): ${res.fileName}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal export Excel: $e')),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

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

  Widget _buildPresetChip(String key, String label, VoidCallback onTap) {
    final active = _preset == key;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: active ? FontWeight.w600 : FontWeight.w500,
          color: active ? Colors.white : _navy,
        ),
      ),
      selected: active,
      selectedColor: _navy,
      backgroundColor: _surface,
      side: BorderSide(color: active ? _navy : _border),
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      onSelected: (_) => onTap(),
    );
  }

  Widget _buildKpiTile({
    required String label,
    required String value,
    required IconData icon,
    required Color accent,
    String? sub,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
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
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: accent),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (sub != null) ...[
            const SizedBox(height: 2),
            Text(
              sub,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildExportCard(bool isWide) {
    final dateButtons = Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _pickDate(true),
            style: OutlinedButton.styleFrom(
              foregroundColor: _navy,
              side: const BorderSide(color: _border),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.calendar_today, size: 14),
            label: Text('Dari: ${_fmtDate(_startDate)}', style: const TextStyle(fontSize: 12)),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _pickDate(false),
            style: OutlinedButton.styleFrom(
              foregroundColor: _navy,
              side: const BorderSide(color: _border),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.event, size: 14),
            label: Text('Sampai: ${_fmtDate(_endDate)}', style: const TextStyle(fontSize: 12)),
          ),
        ),
      ],
    );

    final exportBtn = FilledButton.icon(
      onPressed: _exporting ? null : _exportExcel,
      style: FilledButton.styleFrom(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      icon: _exporting
          ? const SizedBox(
              width: 15,
              height: 15,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            )
          : const Icon(Icons.download_rounded, size: 18, color: _gold),
      label: Text(
        _exporting ? 'Menyusun Excel...' : 'Export Excel (.xlsx)',
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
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
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _navy.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.table_view_rounded, color: _navy, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Export Laporan, Invoice & Nota (.xlsx)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5, color: _navy),
                    ),
                    Text(
                      'Multi-sheet lengkap sesuai rentang tanggal yang dipilih',
                      style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _buildPresetChip('month', 'Bulan Ini', () {
                final now = DateTime.now();
                setState(() {
                  _preset = 'month';
                  _startDate = DateTime(now.year, now.month, 1);
                  _endDate = now;
                });
              }),
              _buildPresetChip('30d', '30 Hari', () {
                final now = DateTime.now();
                setState(() {
                  _preset = '30d';
                  _startDate = now.subtract(const Duration(days: 30));
                  _endDate = now;
                });
              }),
              _buildPresetChip('all', 'Semua Tanggal', () {
                setState(() {
                  _preset = 'all';
                  _startDate = null;
                  _endDate = null;
                });
              }),
            ],
          ),
          const SizedBox(height: 10),
          if (isWide)
            Row(
              children: [
                Expanded(flex: 3, child: dateButtons),
                const SizedBox(width: 10),
                exportBtn,
              ],
            )
          else ...[
            dateButtons,
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: exportBtn),
          ],
        ],
      ),
    );
  }

  Widget _buildSummaryCard({
    required bool isWide,
    required double totalModal,
    required double totalJual,
    required double totalLunas,
    required double totalBelum,
    required double totalSelisih,
  }) {
    final roi = totalModal > 0 ? (totalSelisih / totalModal) * 100 : 0.0;
    final isProfit = totalSelisih >= 0;

    final kpis = [
      _buildKpiTile(
        label: 'Total Modal',
        value: _rp.format(totalModal),
        icon: Icons.account_balance_wallet_outlined,
        accent: _navy,
        sub: '${_units.length} unit / proyek',
      ),
      _buildKpiTile(
        label: 'Total Penjualan',
        value: _rp.format(totalJual),
        icon: Icons.point_of_sale_rounded,
        accent: const Color(0xFF1D4ED8),
        sub: totalModal > 0 ? '${((totalJual / totalModal) * 100).clamp(0, 999).toStringAsFixed(1)}% dari modal' : 'Belum ada modal',
      ),
      _buildKpiTile(
        label: 'Masuk Kas (Lunas)',
        value: _rp.format(totalLunas),
        icon: Icons.check_circle_outline_rounded,
        accent: const Color(0xFF15803D),
        sub: 'Dana terealisasi',
      ),
      _buildKpiTile(
        label: 'Pending / Piutang',
        value: _rp.format(totalBelum),
        icon: Icons.schedule_rounded,
        accent: const Color(0xFFD97706),
        sub: '${_unpaid.length} invoice belum lunas',
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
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
              const Icon(Icons.analytics_outlined, color: _navy, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Rekap Keseluruhan Semua Proyek',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: _navy),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _navy.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${_units.length} Proyek',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: _navy),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (isWide)
            Row(
              children: [
                for (int i = 0; i < kpis.length; i++) ...[
                  Expanded(child: kpis[i]),
                  if (i < kpis.length - 1) const SizedBox(width: 10),
                ],
              ],
            )
          else
            Column(
              children: [
                Row(
                  children: [
                    Expanded(child: kpis[0]),
                    const SizedBox(width: 8),
                    Expanded(child: kpis[1]),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: kpis[2]),
                    const SizedBox(width: 8),
                    Expanded(child: kpis[3]),
                  ],
                ),
              ],
            ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: _navy,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'SELISIH / LABA KESELURUHAN',
                        style: TextStyle(
                          color: Color(0xFFCBD5E1),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${isProfit ? '+' : ''}${_rp.format(totalSelisih)}',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: isProfit ? const Color(0xFF4ADE80) : const Color(0xFFFCA5A5),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: (isProfit ? const Color(0xFF22C55E) : const Color(0xFFEF4444)).withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: (isProfit ? const Color(0xFF4ADE80) : const Color(0xFFFCA5A5)).withValues(alpha: 0.5),
                    ),
                  ),
                  child: Text(
                    'ROI ${roi >= 0 ? '+' : ''}${roi.toStringAsFixed(1)}%',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isProfit ? const Color(0xFF86EFAC) : const Color(0xFFFECACA),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnpaidCard(PenjualanItem s) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFDE68A)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Container(
              width: 4,
              decoration: const BoxDecoration(
                color: Color(0xFFD97706),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(12),
                  bottomLeft: Radius.circular(12),
                ),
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
                                  s.namaItem,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: _navy),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF3C7),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  s.noInvoice,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF92400E),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _rp.format(s.nominalJual),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: Color(0xFFD97706),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Pembeli: ${s.pembeli.isEmpty ? '-' : s.pembeli}  |  ${s.tanggalJual}',
                            style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      onPressed: () async {
                        await DatabaseHelper.instance.markPenjualanLunas(s.jualId, s.unitId, 'Transfer');
                        widget.refreshTrigger.value++;
                        await _load();
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: _navy,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.check_rounded, size: 16, color: _gold),
                      label: const Text('Lunasi', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUnitCard(UnitSummary u) {
    final ratio = u.totalModal > 0 ? (u.totalPenjualan / u.totalModal).clamp(0.0, 1.0) : 0.0;
    final pct = u.totalModal > 0 ? (u.totalPenjualan / u.totalModal) * 100 : 0.0;
    final profitColor = u.isProfit ? const Color(0xFF15803D) : const Color(0xFFDC2626);
    final barColor = pct >= 100
        ? const Color(0xFF16A34A)
        : (pct > 0 ? _gold : Colors.grey.shade300);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: _navy,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  u.unit.noUnit,
                  style: const TextStyle(
                    color: _gold,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      u.unit.namaUnit,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5, color: _navy),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      u.unit.namaProyek,
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${u.isProfit ? '+' : ''}${_rp.format(u.selisih)}',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: profitColor),
                  ),
                  const SizedBox(height: 2),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: profitColor.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${u.marginPersen >= 0 ? '+' : ''}${u.marginPersen.toStringAsFixed(1)}%',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: profitColor),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Modal', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                      Text(_rp.format(u.totalModal), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _navy)),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Terjual', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                      Text(_rp.format(u.totalPenjualan), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF1D4ED8))),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('Lunas', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                      Text(_rp.format(u.totalLunas), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF15803D))),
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
                    value: ratio,
                    minHeight: 6,
                    backgroundColor: const Color(0xFFE2E8F0),
                    valueColor: AlwaysStoppedAnimation<Color>(barColor),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                pct >= 100 ? 'Balik Modal (${pct.toStringAsFixed(0)}%)' : 'BEP ${pct.toStringAsFixed(1)}%',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: pct >= 100 ? const Color(0xFF15803D) : Colors.grey.shade700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final double totalModal = _units.fold(0, (a, b) => a + b.totalModal);
    final double totalJual = _units.fold(0, (a, b) => a + b.totalPenjualan);
    final double totalLunas = _units.fold(0, (a, b) => a + b.totalLunas);
    final double totalBelum = _units.fold(0, (a, b) => a + b.totalBelumBayar);
    final double totalSelisih = totalJual - totalModal;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 680;
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                _buildSummaryCard(
                  isWide: isWide,
                  totalModal: totalModal,
                  totalJual: totalJual,
                  totalLunas: totalLunas,
                  totalBelum: totalBelum,
                  totalSelisih: totalSelisih,
                ),
                const SizedBox(height: 12),
                _buildExportCard(isWide),
                const SizedBox(height: 16),

                if (_unpaid.isNotEmpty) ...[
                  Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded, size: 18, color: Color(0xFFD97706)),
                      const SizedBox(width: 6),
                      const Text(
                        'Evaluasi Tagihan Belum Bayar',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: _navy),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${_unpaid.length} Invoice',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF92400E)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final s in _unpaid) _buildUnpaidCard(s),
                  const SizedBox(height: 14),
                ],

                Row(
                  children: [
                    const Icon(Icons.inventory_2_outlined, size: 18, color: _navy),
                    const SizedBox(width: 6),
                    const Text(
                      'Performa Per Unit / Proyek',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: _navy),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_units.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _border),
                    ),
                    child: Center(
                      child: Text(
                        'Belum ada unit / proyek tercatat.',
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                      ),
                    ),
                  )
                else
                  for (final u in _units) _buildUnitCard(u),
                const SizedBox(height: 16),
              ],
            ),
          ),
        );
      },
    );
  }
}