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

    final filtered = _fotos.where((f) {
      if (_filter == 'BELI') return f.tipeBukti.startsWith('Pembelian');
      if (_filter == 'JUAL') return f.tipeBukti.startsWith('Penjualan');
      return true;
    }).toList();

    final int totalKb = _fotos.fold(0, (a, b) => a + b.ukuranKb);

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
                    const Expanded(
                      child: Text('Galeri Foto Bukti (Auto-Compress)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    ),
                    FilledButton.icon(
                      onPressed: _showUploadDialog,
                      icon: const Icon(Icons.add_a_photo, size: 16),
                      label: const Text('Tambah'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Total: ${_fotos.length} foto \u2022 Hemat penyimpanan: $totalKb KB (${(totalKb / 1024).toStringAsFixed(2)} MB)',
                  style: TextStyle(fontSize: 12, color: Colors.green.shade800, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  'Target GDrive: Folder FOTO BUKTI (1_Bukti_Pembelian_Modal & 2_Bukti_Penjualan_COD)',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          children: [
            ChoiceChip(label: Text('Semua (${_fotos.length})', style: const TextStyle(fontSize: 11)), selected: _filter == 'SEMUA', onSelected: (_) => setState(() => _filter = 'SEMUA')),
            ChoiceChip(label: const Text('Pembelian / Modal', style: TextStyle(fontSize: 11)), selected: _filter == 'BELI', onSelected: (_) => setState(() => _filter = 'BELI')),
            ChoiceChip(label: const Text('Penjualan / COD', style: TextStyle(fontSize: 11)), selected: _filter == 'JUAL', onSelected: (_) => setState(() => _filter = 'JUAL')),
          ],
        ),
        const SizedBox(height: 10),
        if (filtered.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'Belum ada foto bukti. Lampirkan foto saat input Modal/Penjualan di Menu 1, atau klik tombol "Tambah" di atas.',
                textAlign: TextAlign.center,
              ),
            ),
          )
        else
          for (final f in filtered)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                onTap: () => _showZoomDialog(f),
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.memory(
                    base64Decode(f.imageBase64),
                    width: 56,
                    height: 56,
                    fit: BoxFit.cover,
                  ),
                ),
                title: Text(
                  f.namaFileOtomatis,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${f.tipeBukti} \u2022 ${f.ukuranKb} KB \u2022 ${f.tanggalUpload}${f.catatan.isNotEmpty ? '\n${f.catatan}' : ''}',
                  style: const TextStyle(fontSize: 11),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                  onPressed: () async {
                    await DatabaseHelper.instance.deleteFotoBukti(f.fotoId);
                    await _load();
                  },
                ),
              ),
            ),
      ],
    );
  }
}