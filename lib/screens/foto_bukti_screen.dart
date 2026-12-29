import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../db/database_helper.dart';
import '../models/jajang_models.dart';
import '../services/photo_compressor.dart';

class FotoBuktiScreen extends StatefulWidget {
  final ValueNotifier<int> refreshTrigger;
  const FotoBuktiScreen({super.key, required this.refreshTrigger});

  @override
  State<FotoBuktiScreen> createState() => _FotoBuktiScreenState();
}

class _FotoBuktiScreenState extends State<FotoBuktiScreen> {
  List<FotoBuktiItem> _fotos = [];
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
    final fotos = await DatabaseHelper.instance.getAllFotoBukti();
    final units = await DatabaseHelper.instance.getAllUnitSummaries();
    if (!mounted) return;
    setState(() {
      _fotos = fotos;
      _units = units;
      _loading = false;
    });
  }

  Future<void> _showUploadDialog() async {
    if (_units.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Buat minimal 1 Unit/Proyek dulu di Menu 1.')),
      );
      return;
    }

    String selectedUnitId = _units.first.unit.unitId;
    String tipe = 'Pembelian / Modal';
    final refCtrl = TextEditingController();
    final catCtrl = TextEditingController();
    CompressedPhotoResult? picked;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Upload Foto Bukti (Auto-Compress)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedUnitId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Pilih Proyek / Unit', border: OutlineInputBorder(), isDense: true),
                  items: _units
                      .map((u) => DropdownMenuItem(
                            value: u.unit.unitId,
                            child: Text('[${u.unit.noUnit}] ${u.unit.namaUnit}', overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (v) => setD(() => selectedUnitId = v ?? selectedUnitId),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: tipe,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Tipe Bukti', border: OutlineInputBorder(), isDense: true),
                  items: const [
                    DropdownMenuItem(value: 'Pembelian / Modal', child: Text('Pembelian / Modal (Folder 1)')),
                    DropdownMenuItem(value: 'Penjualan / COD', child: Text('Penjualan / COD (Folder 2)')),
                  ],
                  onChanged: (v) => setD(() => tipe = v ?? tipe),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: refCtrl,
                  decoration: InputDecoration(
                    labelText: tipe.startsWith('Pembelian') ? 'Kategori Modal / Ref' : 'No Invoice / Nama Item',
                    hintText: tipe.startsWith('Pembelian') ? 'Modal Barang / Ongkir' : 'INV-20261218 / Velg',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: catCtrl,
                  decoration: const InputDecoration(labelText: 'Catatan (Opsional)', border: OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        final res = await EvidenceConfig.pickAndCompress(source: ImageSource.gallery);
                        if (res != null) setD(() => picked = res);
                      },
                      icon: const Icon(Icons.photo_library, size: 18),
                      label: const Text('Pilih Foto / File'),
                    ),
                    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
                      FilledButton.tonalIcon(
                        onPressed: () async {
                          final res = await EvidenceConfig.pickAndCompress(source: ImageSource.camera);
                          if (res != null) setD(() => picked = res);
                        },
                        icon: const Icon(Icons.camera_alt, size: 18),
                        label: const Text('Kamera'),
                      ),
                  ],
                ),
                if (picked != null) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(picked!.bytes, height: 130, width: double.infinity, fit: BoxFit.cover),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Terkompresi: ${picked!.sizeKb} KB (dari ${picked!.originalKb} KB)',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.green.shade800),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(
              onPressed: picked == null ? null : () => Navigator.pop(ctx, true),
              child: const Text('Simpan Bukti'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && picked != null) {
      final unit = _units.firstWhere((u) => u.unit.unitId == selectedUnitId).unit;
      final isBeli = tipe.startsWith('Pembelian');
      final autoName = isBeli
          ? EvidenceConfig.buildPurchaseFileName(
              noUnit: unit.noUnit,
              namaProyek: unit.namaProyek,
              kategori: refCtrl.text.trim().isEmpty ? unit.namaUnit : refCtrl.text.trim(),
            )
          : EvidenceConfig.buildSaleFileName(
              noInvoice: refCtrl.text.trim().isEmpty ? 'INV-${unit.noUnit}' : refCtrl.text.trim(),
              namaItem: unit.namaUnit,
            );

      final item = FotoBuktiItem(
        fotoId: 'FOTO-${DateTime.now().millisecondsSinceEpoch}',
        tipeBukti: tipe,
        unitId: unit.unitId,
        refId: refCtrl.text.trim(),
        namaFileOtomatis: autoName,
        tanggalUpload: DateTime.now().toIso8601String().substring(0, 19).replaceAll('T', ' '),
        ukuranKb: picked!.sizeKb,
        imageBase64: picked!.base64Data,
        gdriveFolderId: isBeli ? EvidenceConfig.folderPembelianId : EvidenceConfig.folderPenjualanId,
        catatan: catCtrl.text.trim(),
      );
      await DatabaseHelper.instance.insertFotoBukti(item);
      widget.refreshTrigger.value++;
      await _load();
    }
  }

  void _showZoomDialog(FotoBuktiItem f) {
    final bytes = base64Decode(f.imageBase64);
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBar(
              title: Text(f.namaFileOtomatis, style: const TextStyle(fontSize: 13)),
              automaticallyImplyLeading: false,
              actions: [IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx))],
            ),
            Flexible(
              child: InteractiveViewer(
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Text(
                '${f.tipeBukti} \u2022 ${f.ukuranKb} KB \u2022 ${f.tanggalUpload}',
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    const navy = Color(0xFF0F1E3A);
    const gold = Color(0xFFC9A227);
    const surface = Color(0xFFF8FAFC);
    const border = Color(0xFFE2E8F0);

    final beliCount = _fotos.where((f) => f.tipeBukti.startsWith('Pembelian')).length;
    final jualCount = _fotos.where((f) => f.tipeBukti.startsWith('Penjualan')).length;
    final filtered = _fotos.where((f) {
      if (_filter == 'BELI') return f.tipeBukti.startsWith('Pembelian');
      if (_filter == 'JUAL') return f.tipeBukti.startsWith('Penjualan');
      return true;
    }).toList();

    final int totalKb = _fotos.fold(0, (a, b) => a + b.ukuranKb);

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
                      const Icon(Icons.photo_library_outlined, color: navy, size: 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Galeri Foto Bukti (Auto-Compress)',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: navy),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: _showUploadDialog,
                        style: FilledButton.styleFrom(
                          backgroundColor: navy,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.add_a_photo, size: 16, color: gold),
                        label: const Text('Tambah', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: kpiBox('Total Foto Bukti', '${_fotos.length} Foto', '$beliCount modal  |  $jualCount jual/COD', Icons.collections_outlined, navy)),
                      const SizedBox(width: 10),
                      Expanded(child: kpiBox('Ukuran Tersimpan', '${(totalKb / 1024).toStringAsFixed(2)} MB', '$totalKb KB (terkompresi otomatis)', Icons.sd_storage_outlined, const Color(0xFF15803D))),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: border),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.verified_outlined, size: 15, color: Colors.grey.shade600),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Foto bukti dikompresi otomatis agar ringan dan tersimpan rapi.',
                            style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ('SEMUA', 'Semua (${_fotos.length})'),
                ('BELI', 'Pembelian / Modal ($beliCount)'),
                ('JUAL', 'Penjualan / COD ($jualCount)'),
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
                    Icon(Icons.photo_camera_back_outlined, size: 44, color: Colors.grey.shade400),
                    const SizedBox(height: 8),
                    Text(
                      'Belum ada foto bukti. Lampirkan saat input Modal/Penjualan atau klik tombol di bawah.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _showUploadDialog,
                      style: FilledButton.styleFrom(
                        backgroundColor: navy,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.add_a_photo, size: 16, color: gold),
                      label: const Text('Tambah Foto Bukti'),
                    ),
                  ],
                ),
              )
            else
              for (final f in filtered)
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
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _showZoomDialog(f),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.memory(
                                base64Decode(f.imageBase64),
                                width: 60,
                                height: 60,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    f.namaFileOtomatis,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: navy),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${f.tipeBukti}  |  ${f.ukuranKb} KB  |  ${f.tanggalUpload}',
                                    style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                                  ),
                                  if (f.catatan.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(f.catatan, style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700)),
                                  ],
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 20),
                              onPressed: () async {
                                await DatabaseHelper.instance.deleteFotoBukti(f.fotoId);
                                await _load();
                              },
                            ),
                          ],
                        ),
                      ),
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