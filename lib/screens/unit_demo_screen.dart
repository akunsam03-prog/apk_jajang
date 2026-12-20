import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db/database_helper.dart';
import '../models/jajang_models.dart';
import '../widgets/nota_dialog.dart';
import '../services/photo_compressor.dart';

class _DraftModal {
  String kategori;
  String deskripsi;
  double nominal;
  _DraftModal({required this.kategori, required this.deskripsi, required this.nominal});
}

class UnitDemoScreen extends StatefulWidget {
  final ValueNotifier<bool> showFormNotifier;
  final VoidCallback onDataChanged;

  const UnitDemoScreen({
    super.key,
    required this.showFormNotifier,
    required this.onDataChanged,
  });

  @override
  State<UnitDemoScreen> createState() => _UnitDemoScreenState();
}

class _UnitDemoScreenState extends State<UnitDemoScreen> {
  final _rp = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

  // Form Unit / Proyek Baru
  final _noUnitCtrl = TextEditingController();
  final _namaUnitCtrl = TextEditingController();
  final _proyekCtrl = TextEditingController(text: 'Mobil Bekas');
  final _catatanUnitCtrl = TextEditingController();

  // Form Modal Pisah Draft
  final _katModalCtrl = TextEditingController(text: 'Modal Barang / Unit');
  final _deskModalCtrl = TextEditingController();
  final _nomModalCtrl = TextEditingController();
  final List<_DraftModal> _draftModals = [];
  int? _editingDraftIndex;

  // Form Penjualan Unit / Eceran
  String _jenisJual = 'Jual Utuh / Borongan';
  final _itemJualCtrl = TextEditingController();
  final _pembeliCtrl = TextEditingController();
  final _nomJualCtrl = TextEditingController();
  String _metodeBayar = 'Cash';
  CompressedPhotoResult? _pendingSalePhoto;

  // Filter Evaluasi Pembayaran: SEMUA, BELUM, LUNAS
  String _filterBayar = 'SEMUA';

  // State SQLite
  List<UnitSummary> _allUnits = [];
  String? _selectedUnitId;
  List<ModalItem> _activeModals = [];
  List<PenjualanItem> _activeSales = [];
  bool _loading = true;

  final List<String> _presetProyek = [
    'Mobil Bekas',
    'Motor',
    'Besi Bekas / Rongsok',
    'Alat / Mesin',
    'Proyek Lainnya',
  ];

  final List<String> _presetKategoriModal = [
    'Modal Barang / Unit',
    'Modal Operasional',
    'Modal Perbaikan',
    'Ongkir / Angkut',
    'Tenaga / Potong',
    'Lainnya',
  ];

  @override
  void initState() {
    super.initState();
    widget.showFormNotifier.addListener(_onFormToggle);
    _loadData();
  }

  void _onFormToggle() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.showFormNotifier.removeListener(_onFormToggle);
    _noUnitCtrl.dispose();
    _namaUnitCtrl.dispose();
    _proyekCtrl.dispose();
    _catatanUnitCtrl.dispose();
    _katModalCtrl.dispose();
    _deskModalCtrl.dispose();
    _nomModalCtrl.dispose();
    _itemJualCtrl.dispose();
    _pembeliCtrl.dispose();
    _nomJualCtrl.dispose();
    super.dispose();
  }

  String _nowStr() => DateTime.now().toIso8601String().substring(0, 19).replaceAll('T', ' ');
  String _todayStr() => DateTime.now().toIso8601String().substring(0, 10);

  double _parseNominal(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleaned.isEmpty) return 0;
    return double.tryParse(cleaned) ?? 0;
  }

  Future<void> _loadData({String? selectUnitId}) async {
    final units = await DatabaseHelper.instance.getAllUnitSummaries();
    String? targetId = selectUnitId ?? _selectedUnitId;
    if (targetId == null || !units.any((u) => u.unit.unitId == targetId)) {
      targetId = units.isNotEmpty ? units.first.unit.unitId : null;
    }

    List<ModalItem> modals = [];
    List<PenjualanItem> sales = [];
    if (targetId != null) {
      modals = await DatabaseHelper.instance.getModalsByUnit(targetId);
      sales = await DatabaseHelper.instance.getPenjualanByUnit(targetId);
    }

    if (!mounted) return;
    setState(() {
      _allUnits = units;
      _selectedUnitId = targetId;
      _activeModals = modals;
      _activeSales = sales;
      _loading = false;
      if (units.isEmpty) widget.showFormNotifier.value = true;
    });
  }

  void _addOrUpdateDraftModal() {
    final kat = _katModalCtrl.text.trim();
    final nom = _parseNominal(_nomModalCtrl.text);
    if (kat.isEmpty || nom <= 0) {
      _snack('Isi kategori modal dan nominal lebih dari 0.');
      return;
    }
    setState(() {
      final item = _DraftModal(
        kategori: kat,
        deskripsi: _deskModalCtrl.text.trim(),
        nominal: nom,
      );
      if (_editingDraftIndex != null) {
        _draftModals[_editingDraftIndex!] = item;
        _editingDraftIndex = null;
      } else {
        _draftModals.add(item);
      }
      _deskModalCtrl.clear();
      _nomModalCtrl.clear();
    });
  }

  Future<void> _submitUnitBaru() async {
    final no = _noUnitCtrl.text.trim();
    final nama = _namaUnitCtrl.text.trim();
    final proyek = _proyekCtrl.text.trim();
    if (no.isEmpty || nama.isEmpty) {
      _snack('No Unit dan Nama Unit/Barang wajib diisi.');
      return;
    }
    if (_draftModals.isEmpty) {
      _snack('Tambahkan minimal 1 rincian modal terlebih dahulu.');
      return;
    }

    final ts = DateTime.now().millisecondsSinceEpoch;
    final unitId = 'UNIT-$ts';
    final now = _nowStr();
    final today = _todayStr();

    final unit = UnitModel(
      unitId: unitId,
      noUnit: no,
      namaUnit: nama,
      namaProyek: proyek.isEmpty ? 'Proyek Umum' : proyek,
      tanggalMasuk: today,
      catatan: _catatanUnitCtrl.text.trim(),
      updatedAt: now,
      syncStatus: 'PENDING',
    );

    final modals = <ModalItem>[];
    for (int i = 0; i < _draftModals.length; i++) {
      final d = _draftModals[i];
      modals.add(ModalItem(
        modalId: 'MOD-$ts-$i',
        unitId: unitId,
        tanggal: today,
        kategoriModal: d.kategori,
        deskripsi: d.deskripsi,
        nominal: d.nominal,
        updatedAt: now,
      ));
    }

    await DatabaseHelper.instance.insertUnitWithModals(unit, modals);

    _noUnitCtrl.clear();
    _namaUnitCtrl.clear();
    _catatanUnitCtrl.clear();
    _draftModals.clear();
    _editingDraftIndex = null;
    widget.showFormNotifier.value = false;

    _snack('Unit/Proyek $nama tersimpan di SQLite!');
    widget.onDataChanged();
    await _loadData(selectUnitId: unitId);
  }

  Future<void> _submitPenjualan() async {
    final summary = _activeSummary;
    if (_selectedUnitId == null || summary == null) return;
    final item = _itemJualCtrl.text.trim();
    final nom = _parseNominal(_nomJualCtrl.text);
    if (item.isEmpty || nom <= 0) {
      _snack('Isi nama item penjualan dan nominal jual.');
      return;
    }

    final ts = DateTime.now().millisecondsSinceEpoch;
    final todayCompact = _todayStr().replaceAll('-', '');
    final shortCode = (ts % 10000).toString().padLeft(4, '0');
    final isPending = _metodeBayar == 'Pending / Invoice';

    final penjualan = PenjualanItem(
      jualId: 'JUAL-$ts',
      unitId: _selectedUnitId!,
      tanggalJual: _todayStr(),
      jenisPenjualan: _jenisJual,
      namaItem: item,
      pembeli: _pembeliCtrl.text.trim(),
      nominalJual: nom,
      metodeBayar: _metodeBayar,
      statusBayar: isPending ? 'BELUM BAYAR' : 'LUNAS',
      noInvoice: 'INV-$todayCompact-$shortCode',
      updatedAt: _nowStr(),
    );

    await DatabaseHelper.instance.upsertPenjualan(penjualan);
    if (_pendingSalePhoto != null) {
      final autoName = EvidenceConfig.buildSaleFileName(
        noInvoice: penjualan.noInvoice,
        namaItem: penjualan.namaItem,
      );
      await DatabaseHelper.instance.insertFotoBukti(FotoBuktiItem(
        fotoId: 'FOTO-20261218_084800',
        tipeBukti: 'Penjualan / COD',
        unitId: _selectedUnitId!,
        refId: penjualan.noInvoice,
        namaFileOtomatis: autoName,
        tanggalUpload: _nowStr(),
        ukuranKb: _pendingSalePhoto!.sizeKb,
        imageBase64: _pendingSalePhoto!.base64Data,
        gdriveFolderId: EvidenceConfig.folderPenjualanId,
        catatan: 'Bukti penjualan  ()',
      ));
      _pendingSalePhoto = null;
    }
    _itemJualCtrl.clear();
    _pembeliCtrl.clear();
    _nomJualCtrl.clear();

    widget.onDataChanged();
    await _loadData(selectUnitId: _selectedUnitId);

    if (!mounted) return;
    // Otomatis tampilkan Nota Penjualan lengkap dengan TTD Digital
    await showNotaPenjualanDialog(context, unit: summary.unit, sale: penjualan);
  }

  Future<void> _tandaiLunasDialog(PenjualanItem sale) async {
    String metodePelunasan = 'Transfer';
    CompressedPhotoResult? pickedModalPhoto;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Konfirmasi Pelunasan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${sale.namaItem} \u2022 ${_rp.format(sale.nominalJual)}', style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: metodePelunasan,
                decoration: const InputDecoration(labelText: 'Dibayar via', border: OutlineInputBorder(), isDense: true),
                items: const [
                  DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                  DropdownMenuItem(value: 'Transfer', child: Text('Transfer')),
                ],
                onChanged: (v) => setD(() => metodePelunasan = v ?? 'Transfer'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Tandai Lunas')),
          ],
        ),
      ),
    );
    if (ok == true) {
      await DatabaseHelper.instance.markPenjualanLunas(sale.jualId, sale.unitId, metodePelunasan);
      _snack('Pembayaran ${sale.namaItem} ditandai LUNAS ($metodePelunasan).');
      widget.onDataChanged();
      await _loadData(selectUnitId: _selectedUnitId);
    }
  }

  Future<void> _showModalEditDialog({ModalItem? existing}) async {
    if (_selectedUnitId == null) return;
    final katCtrl = TextEditingController(text: existing?.kategoriModal ?? 'Modal Operasional');
    final deskCtrl = TextEditingController(text: existing?.deskripsi ?? '');
    final nomCtrl = TextEditingController(
      text: existing != null ? existing.nominal.toStringAsFixed(0) : '',
    );

    CompressedPhotoResult? pickedModalPhoto;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setMD) => AlertDialog(
        title: Text(existing == null ? 'Tambah Modal Pisah' : 'Edit Rincian Modal'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: _presetKategoriModal
                    .map((k) => ActionChip(
                          label: Text(k, style: const TextStyle(fontSize: 11)),
                          onPressed: () => katCtrl.text = k,
                        ))
                    .toList(),
              ),
              const SizedBox(height: 8),
              TextField(controller: katCtrl, decoration: const InputDecoration(labelText: 'Kategori Modal')),
              TextField(controller: deskCtrl, decoration: const InputDecoration(labelText: 'Keterangan')),
              TextField(
                controller: nomCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Nominal (Rp)'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final res = await EvidenceConfig.pickAndCompress();
                  if (res != null) setMD(() => pickedModalPhoto = res);
                },
                icon: const Icon(Icons.add_a_photo, size: 16),
                label: Text(pickedModalPhoto == null ? 'Foto Bukti Beli (Compress)' : 'Foto Siap ( KB)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      )),
    );

    if (ok == true) {
      final nom = _parseNominal(nomCtrl.text);
      if (katCtrl.text.trim().isNotEmpty && nom > 0) {
        final item = ModalItem(
          modalId: existing?.modalId ?? 'MOD-${DateTime.now().millisecondsSinceEpoch}',
          unitId: _selectedUnitId!,
          tanggal: existing?.tanggal ?? _todayStr(),
          kategoriModal: katCtrl.text.trim(),
          deskripsi: deskCtrl.text.trim(),
          nominal: nom,
          updatedAt: _nowStr(),
        );
        await DatabaseHelper.instance.upsertModal(item);
        if (pickedModalPhoto != null && _activeSummary != null) {
          final u = _activeSummary!.unit;
          final autoName = EvidenceConfig.buildPurchaseFileName(
            noUnit: u.noUnit,
            namaProyek: u.namaProyek,
            kategori: item.kategoriModal,
          );
          await DatabaseHelper.instance.insertFotoBukti(FotoBuktiItem(
            fotoId: 'FOTO-',
            tipeBukti: 'Pembelian / Modal',
            unitId: u.unitId,
            refId: item.modalId,
            namaFileOtomatis: autoName,
            tanggalUpload: _nowStr(),
            ukuranKb: pickedModalPhoto!.sizeKb,
            imageBase64: pickedModalPhoto!.base64Data,
            gdriveFolderId: EvidenceConfig.folderPembelianId,
            catatan: 'Bukti modal : ',
          ));
        }
        widget.onDataChanged();
        await _loadData(selectUnitId: _selectedUnitId);
      }
    }
  }

  Future<void> _showSaleEditDialog(PenjualanItem sale) async {
    final itemCtrl = TextEditingController(text: sale.namaItem);
    final pembeliCtrl = TextEditingController(text: sale.pembeli);
    final nomCtrl = TextEditingController(text: sale.nominalJual.toStringAsFixed(0));
    final catCtrl = TextEditingController(text: sale.catatan);
    String metode = sale.metodeBayar;
    if (!['Cash', 'Transfer', 'Pending / Invoice'].contains(metode)) {
      metode = 'Cash';
    }
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Edit Transaksi Penjualan'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: itemCtrl, decoration: const InputDecoration(labelText: 'Nama Item / Barang')),
                const SizedBox(height: 8),
                TextField(controller: pembeliCtrl, decoration: const InputDecoration(labelText: 'Nama Pembeli')),
                const SizedBox(height: 8),
                TextField(controller: nomCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nominal Jual (Rp)')),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: metode,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Metode Bayar'),
                  items: const ['Cash', 'Transfer', 'Pending / Invoice']
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (v) => setS(() => metode = v ?? 'Cash'),
                ),
                const SizedBox(height: 8),
                TextField(controller: catCtrl, decoration: const InputDecoration(labelText: 'Catatan (Opsional)')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            FilledButton(
              onPressed: () async {
                final nom = double.tryParse(nomCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
                if (itemCtrl.text.trim().isEmpty || nom <= 0) return;
                final now = DateTime.now().toIso8601String().substring(0, 19).replaceAll('T', ' ');
                final statusBaru = metode == 'Pending / Invoice' ? 'BELUM BAYAR' : 'LUNAS';
                await DatabaseHelper.instance.upsertPenjualan(
                  PenjualanItem(
                    jualId: sale.jualId,
                    unitId: sale.unitId,
                    tanggalJual: sale.tanggalJual,
                    jenisPenjualan: sale.jenisPenjualan,
                    namaItem: itemCtrl.text.trim(),
                    pembeli: pembeliCtrl.text.trim(),
                    nominalJual: nom,
                    metodeBayar: metode,
                    statusBayar: statusBaru,
                    noInvoice: sale.noInvoice,
                    catatan: catCtrl.text.trim(),
                    updatedAt: now,
                  ),
                );
                if (ctx.mounted) Navigator.pop(ctx);
                widget.onDataChanged();
                await _loadData(selectUnitId: _selectedUnitId);
                _snack('Transaksi diperbarui & disinkronkan.');
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteUnit(UnitModel unit) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Unit / Proyek?'),
        content: Text('Unit "[${unit.noUnit}] ${unit.namaUnit}" beserta modal dan penjualannya akan dihapus dari aplikasi & Google Sheets.'),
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
      await DatabaseHelper.instance.softDeleteUnit(unit.unitId);
      widget.onDataChanged();
      await _loadData();
      _snack('Unit dihapus & disinkronkan ke Google Sheets.');
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  UnitSummary? get _activeSummary {
    if (_selectedUnitId == null) return null;
    try {
      return _allUnits.firstWhere((e) => e.unit.unitId == _selectedUnitId);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final summary = _activeSummary;
    final double draftTotal = _draftModals.fold(0, (sum, e) => sum + e.nominal);
    final bool isMobile = MediaQuery.of(context).size.width < 650;
    final bool showForm = widget.showFormNotifier.value;

    final int countBelum = _activeSales.where((s) => s.isBelumBayar).length;
    final int countLunas = _activeSales.where((s) => !s.isBelumBayar).length;
    final filteredSales = _activeSales.where((s) {
      if (_filterBayar == 'BELUM') return s.isBelumBayar;
      if (_filterBayar == 'LUNAS') return !s.isBelumBayar;
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        // FORM UNIT BARU
        if (showForm)
          Card(
            elevation: 2,
            margin: const EdgeInsets.only(bottom: 14),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Form Unit / Proyek Baru', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: _presetProyek
                        .map((p) => ChoiceChip(
                              label: Text(p, style: const TextStyle(fontSize: 11)),
                              selected: _proyekCtrl.text == p,
                              onSelected: (_) => setState(() => _proyekCtrl.text = p),
                            ))
                        .toList(),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      SizedBox(
                        width: 96,
                        child: TextField(
                          controller: _noUnitCtrl,
                          decoration: const InputDecoration(labelText: 'No *', hintText: '003', border: OutlineInputBorder(), isDense: true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _namaUnitCtrl,
                          decoration: const InputDecoration(labelText: 'Nama Unit / Barang *', hintText: 'Avanza / CRF / Besi 2 Ton', border: OutlineInputBorder(), isDense: true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _proyekCtrl,
                    decoration: const InputDecoration(labelText: 'Kategori / Nama Proyek', border: OutlineInputBorder(), isDense: true),
                  ),
                  const SizedBox(height: 14),
                  const Text('Rincian Modal Pisah (Bisa Tambah, Edit, Hapus)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: _presetKategoriModal
                        .map((k) => ActionChip(
                              label: Text(k, style: const TextStyle(fontSize: 11)),
                              onPressed: () => setState(() => _katModalCtrl.text = k),
                            ))
                        .toList(),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _katModalCtrl,
                    decoration: const InputDecoration(labelText: 'Kategori Modal', border: OutlineInputBorder(), isDense: true),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _deskModalCtrl,
                    decoration: const InputDecoration(labelText: 'Keterangan (Opsional)', border: OutlineInputBorder(), isDense: true),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _nomModalCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Nominal (Rp)', border: OutlineInputBorder(), isDense: true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonalIcon(
                        onPressed: _addOrUpdateDraftModal,
                        icon: Icon(_editingDraftIndex == null ? Icons.add : Icons.check, size: 18),
                        label: Text(_editingDraftIndex == null ? 'Tambah' : 'Update'),
                      ),
                    ],
                  ),
                  if (_draftModals.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(8)),
                      child: Column(
                        children: [
                          for (int i = 0; i < _draftModals.length; i++)
                            ListTile(
                              dense: true,
                              title: Text('${_draftModals[i].kategori} \u2022 ${_rp.format(_draftModals[i].nominal)}'),
                              subtitle: _draftModals[i].deskripsi.isEmpty ? null : Text(_draftModals[i].deskripsi),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit, size: 18),
                                    onPressed: () {
                                      setState(() {
                                        _editingDraftIndex = i;
                                        _katModalCtrl.text = _draftModals[i].kategori;
                                        _deskModalCtrl.text = _draftModals[i].deskripsi;
                                        _nomModalCtrl.text = _draftModals[i].nominal.toStringAsFixed(0);
                                      });
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete, size: 18, color: Colors.red),
                                    onPressed: () => setState(() => _draftModals.removeAt(i)),
                                  ),
                                ],
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Total Modal:', style: TextStyle(fontWeight: FontWeight.bold)),
                                Text(_rp.format(draftTotal), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _submitUnitBaru,
                      icon: const Icon(Icons.save),
                      label: const Text('SUBMIT UNIT & SIMPAN MODAL'),
                    ),
                  ),
                ],
              ),
            ),
          ),

        // PEMILIH UNIT AKTIF
        if (_allUnits.isNotEmpty) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Unit / Proyek Aktif', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              if (summary != null)
                TextButton.icon(
                  onPressed: () => _confirmDeleteUnit(summary.unit),
                  icon: const Icon(Icons.delete_outline, size: 16, color: Colors.red),
                  label: const Text('Hapus Unit', style: TextStyle(fontSize: 12, color: Colors.red)),
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                ),
            ],
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            value: _selectedUnitId,
            isExpanded: true,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              isDense: true,
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            items: _allUnits
                .map((s) => DropdownMenuItem(
                      value: s.unit.unitId,
                      child: Text(
                        '[${s.unit.noUnit}] ${s.unit.namaUnit} \u2022 ${s.unit.namaProyek}',
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ))
                .toList(),
            onChanged: (val) {
              if (val != null) _loadData(selectUnitId: val);
            },
          ),
        ],

        const SizedBox(height: 12),

        if (summary != null) ...[
          // 1. KPI Grid 2x2
          GridView.count(
            crossAxisCount: isMobile ? 2 : 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: isMobile ? 2.05 : 2.3,
            children: [
              _kpiCard('Total Modal', _rp.format(summary.totalModal), Colors.indigo),
              _kpiCard('Total Penjualan', _rp.format(summary.totalPenjualan), Colors.teal),
              _kpiCard(
                summary.isProfit ? 'Laba Bersih' : 'Sisa Modal',
                '${summary.isProfit ? '+' : ''}${_rp.format(summary.selisih)}',
                summary.isProfit ? Colors.green.shade700 : Colors.red.shade700,
              ),
              _kpiCard(
                'Margin Profit',
                '${summary.marginPersen.toStringAsFixed(1)}%',
                summary.isProfit ? Colors.green.shade800 : Colors.orange.shade800,
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Banner Evaluasi Pembayaran (Lunas vs Belum Bayar)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: summary.totalBelumBayar > 0 ? Colors.orange.shade50 : Colors.green.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: summary.totalBelumBayar > 0 ? Colors.orange.shade300 : Colors.green.shade300,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  summary.totalBelumBayar > 0 ? Icons.warning_amber_rounded : Icons.check_circle_outline,
                  color: summary.totalBelumBayar > 0 ? Colors.orange.shade800 : Colors.green.shade700,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sudah Lunas: ${_rp.format(summary.totalLunas)} ($countLunas transaksi)',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.green.shade900),
                      ),
                      Text(
                        'Belum Bayar (Invoice): ${_rp.format(summary.totalBelumBayar)} ($countBelum transaksi)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: summary.totalBelumBayar > 0 ? Colors.orange.shade900 : Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 2. Grafik Modal vs Penjualan
          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Grafik Modal vs Penjualan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  Text(
                    '${summary.unit.namaUnit} (${summary.unit.namaProyek})',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 195,
                    child: BarChart(
                      BarChartData(
                        alignment: BarChartAlignment.spaceAround,
                        maxY: ((summary.totalModal > summary.totalPenjualan
                                    ? summary.totalModal
                                    : summary.totalPenjualan) *
                                1.25)
                            .clamp(1000000, double.infinity),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 44,
                              getTitlesWidget: (val, meta) => Text(
                                '${(val / 1000000).toStringAsFixed(0)}jt',
                                style: const TextStyle(fontSize: 10),
                              ),
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 38,
                              getTitlesWidget: (val, meta) {
                                const labels = ['Modal', 'Penjualan', 'Selisih'];
                                final idx = val.toInt();
                                return Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(
                                    idx >= 0 && idx < labels.length ? labels[idx] : '',
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        barGroups: [
                          BarChartGroupData(x: 0, barRods: [BarChartRodData(toY: summary.totalModal, color: Colors.indigo, width: 30, borderRadius: BorderRadius.circular(6))]),
                          BarChartGroupData(x: 1, barRods: [BarChartRodData(toY: summary.totalPenjualan, color: Colors.teal, width: 30, borderRadius: BorderRadius.circular(6))]),
                          BarChartGroupData(x: 2, barRods: [BarChartRodData(toY: summary.selisih.abs(), color: summary.isProfit ? Colors.green : Colors.redAccent, width: 30, borderRadius: BorderRadius.circular(6))]),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 3. Rincian Modal Tersimpan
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
                      const Text('Rincian Modal', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      FilledButton.tonalIcon(
                        onPressed: () => _showModalEditDialog(),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Tambah'),
                      ),
                    ],
                  ),
                  const Divider(),
                  for (final m in _activeModals)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.account_balance_wallet_outlined, color: Colors.indigo, size: 20),
                      title: Text('${m.kategoriModal} \u2022 ${_rp.format(m.nominal)}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      subtitle: Text('${m.tanggal}${m.deskripsi.isNotEmpty ? ' \u2022 ${m.deskripsi}' : ''}', style: const TextStyle(fontSize: 12)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.edit, size: 18), onPressed: () => _showModalEditDialog(existing: m)),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.delete, size: 18, color: Colors.red),
                            onPressed: () async {
                              await DatabaseHelper.instance.softDeleteModal(m.modalId, m.unitId);
                              widget.onDataChanged();
                              await _loadData(selectUnitId: _selectedUnitId);
                            },
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 4. Form Penjualan + TTD Digital + Evaluasi List Penjualan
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
                      const Expanded(
                        child: Text('Tambah Penjualan & Nota', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          final ok = await showSignaturePadDialog(context);
                          if (ok) _snack('TTD Digital tersimpan dan siap muncul di Nota!');
                        },
                        icon: const Icon(Icons.draw, size: 16),
                        label: const Text('TTD Digital'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _jenisJual,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Jenis Penjualan', border: OutlineInputBorder(), isDense: true),
                    items: const [
                      DropdownMenuItem(value: 'Jual Utuh / Borongan', child: Text('Jual Utuh / Borongan')),
                      DropdownMenuItem(value: 'Jual Pisah / Eceran', child: Text('Jual Pisah / Eceran (Part/Kg/Item)')),
                    ],
                    onChanged: (v) => setState(() => _jenisJual = v ?? 'Jual Utuh / Borongan'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _itemJualCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama Item Terjual *',
                      hintText: 'Unit Mobil / Knalpot / Velg / Besi 200kg',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _nomJualCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Nominal Jual (Rp) *',
                      hintText: '1500000',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: DropdownButtonFormField<String>(
                          value: _metodeBayar,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Pembayaran', border: OutlineInputBorder(), isDense: true),
                          items: const [
                            DropdownMenuItem(value: 'Cash', child: Text('Cash (Lunas)')),
                            DropdownMenuItem(value: 'Transfer', child: Text('Transfer (Lunas)')),
                            DropdownMenuItem(value: 'Pending / Invoice', child: Text('Pending / Invoice (Belum Bayar)')),
                          ],
                          onChanged: (v) => setState(() => _metodeBayar = v ?? 'Cash'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _pembeliCtrl,
                          decoration: const InputDecoration(labelText: 'Pembeli', border: OutlineInputBorder(), isDense: true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          final res = await EvidenceConfig.pickAndCompress();
                          if (res != null) setState(() => _pendingSalePhoto = res);
                        },
                        icon: const Icon(Icons.add_a_photo, size: 16),
                        label: Text(_pendingSalePhoto == null ? 'Foto Bukti Jual / COD' : 'Ganti Foto ( KB)'),
                      ),
                      if (_pendingSalePhoto != null) ...[
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.close, size: 18, color: Colors.red),
                          onPressed: () => setState(() => _pendingSalePhoto = null),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _submitPenjualan,
                      icon: const Icon(Icons.receipt_long),
                      label: Text(_pendingSalePhoto == null ? 'SUBMIT & BUKA NOTA OTOMATIS' : 'SUBMIT + SIMPAN FOTO (\ KB)'),
                    ),
                  ),
                  const Divider(height: 22),

                  // Filter Evaluasi Lunas vs Belum Bayar
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      ChoiceChip(
                        label: Text('Semua (${_activeSales.length})', style: const TextStyle(fontSize: 11)),
                        selected: _filterBayar == 'SEMUA',
                        onSelected: (_) => setState(() => _filterBayar = 'SEMUA'),
                      ),
                      ChoiceChip(
                        label: Text('Belum Bayar ($countBelum)', style: const TextStyle(fontSize: 11)),
                        selected: _filterBayar == 'BELUM',
                        selectedColor: Colors.orange.shade200,
                        onSelected: (_) => setState(() => _filterBayar = 'BELUM'),
                      ),
                      ChoiceChip(
                        label: Text('Lunas ($countLunas)', style: const TextStyle(fontSize: 11)),
                        selected: _filterBayar == 'LUNAS',
                        selectedColor: Colors.green.shade200,
                        onSelected: (_) => setState(() => _filterBayar = 'LUNAS'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (filteredSales.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Text('Tidak ada data penjualan pada filter ini.', style: TextStyle(fontSize: 13)),
                    )
                  else
                    for (final s in filteredSales)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: s.isBelumBayar ? Colors.orange.shade50 : Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: s.isBelumBayar ? Colors.orange.shade300 : Colors.grey.shade300,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${s.namaItem} \u2022 ${_rp.format(s.nominalJual)}',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: s.isBelumBayar ? Colors.orange.shade700 : Colors.green.shade700,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    s.statusBayar,
                                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${s.noInvoice.isEmpty ? s.jualId : s.noInvoice} \u2022 ${s.tanggalJual} \u2022 ${s.pembeli.isEmpty ? '-' : s.pembeli} (${s.metodeBayar})',
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (s.isBelumBayar)
                                  FilledButton.tonalIcon(
                                    onPressed: () => _tandaiLunasDialog(s),
                                    icon: const Icon(Icons.check_circle, size: 15),
                                    label: const Text('Lunasi', style: TextStyle(fontSize: 11)),
                                  ),
                                const SizedBox(width: 6),
                                OutlinedButton.icon(
                                  onPressed: () => showNotaPenjualanDialog(context, unit: summary.unit, sale: s),
                                  icon: const Icon(Icons.receipt_long, size: 15),
                                  label: const Text('Nota', style: TextStyle(fontSize: 11)),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Edit Penjualan',
                                  icon: const Icon(Icons.edit, size: 18),
                                  onPressed: () => _showSaleEditDialog(s),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Hapus Penjualan',
                                  icon: const Icon(Icons.delete, size: 18, color: Colors.red),
                                  onPressed: () async {
                                    final ok = await showDialog<bool>(
                                      context: context,
                                      builder: (ctx) => AlertDialog(
                                        title: const Text('Hapus Penjualan?'),
                                        content: Text('Transaksi "${s.namaItem}" akan dihapus dan disinkronkan ke Google Sheets.'),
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
                                      await DatabaseHelper.instance.softDeletePenjualan(s.jualId, s.unitId);
                                      widget.onDataChanged();
                                      await _loadData(selectUnitId: _selectedUnitId);
                                      _snack('Transaksi dihapus & disinkronkan.');
                                    }
                                  },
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
        ],
      ],
    );
  }

  Widget _kpiCard(String title, String value, Color color) {
    return Card(
      elevation: 1.5,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(title, style: TextStyle(fontSize: 11, color: Colors.grey.shade700), maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color)),
            ),
          ],
        ),
      ),
    );
  }
}