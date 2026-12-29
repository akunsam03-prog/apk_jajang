import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:syncfusion_flutter_xlsio/xlsio.dart' as xls;
import '../db/database_helper.dart';
import '../db/piutang_helper.dart';
import '../models/jajang_models.dart';
import '../models/piutang_models.dart';

class ExcelExportResult {
  final String fileName;
  final String savedInfo;
  final int totalRows;

  ExcelExportResult({
    required this.fileName,
    required this.savedInfo,
    required this.totalRows,
  });
}

class ExcelExportService {
  static const String _xlsxMime = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

  static bool _inRange(String dateStr, DateTime? start, DateTime? end) {
    if (start == null && end == null) return true;
    if (dateStr.trim().length < 10) return true;
    final d = DateTime.tryParse(dateStr.trim().substring(0, 10));
    if (d == null) return true;
    if (start != null && d.isBefore(DateTime(start.year, start.month, start.day))) return false;
    if (end != null && d.isAfter(DateTime(end.year, end.month, end.day, 23, 59, 59))) return false;
    return true;
  }

  static void _writeHeader(xls.Worksheet sh, List<String> headers, xls.Style hdrStyle) {
    for (int i = 0; i < headers.length; i++) {
      final cell = sh.getRangeByIndex(1, i + 1);
      cell.setText(headers[i]);
      cell.cellStyle = hdrStyle;
    }
  }

  static void _writeRow(xls.Worksheet sh, int rowIdx, List<Object?> values) {
    for (int i = 0; i < values.length; i++) {
      final cell = sh.getRangeByIndex(rowIdx, i + 1);
      final v = values[i];
      if (v is num) {
        cell.setNumber(v.toDouble());
        if (v is double) cell.numberFormat = '#,##0';
      } else {
        cell.setText((v ?? '').toString());
      }
    }
  }

  static Future<ExcelExportResult> exportAllToExcel({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final df = DateFormat('yyyy-MM-dd');
    final periodeLabel = (startDate == null && endDate == null)
        ? 'Semua Tanggal'
        : '${startDate != null ? df.format(startDate) : 'Awal'} s/d ${endDate != null ? df.format(endDate) : 'Sekarang'}';

    final allUnits = await DatabaseHelper.instance.getAllUnitSummaries();
    final List<ModalItem> allModals = [];
    final List<PenjualanItem> allSales = [];
    for (final u in allUnits) {
      allModals.addAll(await DatabaseHelper.instance.getModalsByUnit(u.unit.unitId));
      allSales.addAll(await DatabaseHelper.instance.getPenjualanByUnit(u.unit.unitId));
    }
    final allStok = await DatabaseHelper.instance.getAllStokPart();
    final allKas = await DatabaseHelper.instance.getAllKasOperasional();
    final allPiutang = await PiutangHelper.instance.getAllPiutang();
    final List<AngsuranItem> allAngsuran = [];
    for (final p in allPiutang) {
      allAngsuran.addAll(await PiutangHelper.instance.getAngsuranByPiutang(p.piutangId));
    }

    final units = allUnits.where((u) => _inRange(u.unit.tanggalMasuk, startDate, endDate)).toList();
    final modals = allModals.where((m) => m.isDeleted == 0 && _inRange(m.tanggal, startDate, endDate)).toList();
    final sales = allSales.where((s) => s.isDeleted == 0 && _inRange(s.tanggalJual, startDate, endDate)).toList();
    final kas = allKas.where((k) => _inRange(k.tanggal, startDate, endDate)).toList();
    final piutang = allPiutang.where((p) => p.isDeleted == 0 && _inRange(p.updatedAt, startDate, endDate)).toList();
    final angsuran = allAngsuran.where((a) => a.isDeleted == 0 && _inRange(a.tanggalBayar, startDate, endDate)).toList();

    final wb = xls.Workbook();
    final hdrStyle = wb.styles.add('hdrStyle');
    hdrStyle.backColor = '#0F1E3A';
    hdrStyle.fontColor = '#FFFFFF';
    hdrStyle.bold = true;
    hdrStyle.hAlign = xls.HAlignType.center;

    // 1. Ringkasan_Laporan
    final shRing = wb.worksheets[0];
    shRing.name = 'Ringkasan_Laporan';
    _writeHeader(shRing, ['Komponen Laporan', 'Nilai / Keterangan'], hdrStyle);

    final double totModal = modals.fold(0, (a, b) => a + b.nominal);
    final double totJual = sales.fold(0, (a, b) => a + b.nominalJual);
    final double totLunas = sales.where((s) => !s.isBelumBayar).fold(0, (a, b) => a + b.nominalJual);
    final double totBelum = sales.where((s) => s.isBelumBayar).fold(0, (a, b) => a + b.nominalJual);
    final double totPiutangSisa = piutang.fold(0, (a, b) => a + b.selisihPembayaran);
    final double totAngMasuk = angsuran.fold(0, (a, b) => a + b.totalBayar);
    final double totKasMasuk = kas.where((k) => k.tipeKas.toLowerCase().contains('masuk')).fold(0, (a, b) => a + b.nominal);
    final double totKasKeluar = kas.where((k) => !k.tipeKas.toLowerCase().contains('masuk')).fold(0, (a, b) => a + b.nominal);

    final ringRows = [
      ['Periode Laporan', periodeLabel],
      ['Tanggal Export', DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now())],
      ['Jumlah Unit / Proyek', units.length],
      ['Total Modal (Periode)', totModal],
      ['Total Penjualan (Periode)', totJual],
      ['Penjualan Sudah Lunas', totLunas],
      ['Penjualan Belum Bayar / Invoice', totBelum],
      ['Selisih Penjualan - Modal', totJual - totModal],
      ['Sisa Piutang / Non-Lunas', totPiutangSisa],
      ['Total Angsuran Masuk (Periode)', totAngMasuk],
      ['Kas Operasional Masuk', totKasMasuk],
      ['Kas Operasional Keluar', totKasKeluar],
    ];
    for (int i = 0; i < ringRows.length; i++) {
      _writeRow(shRing, i + 2, ringRows[i]);
    }

    // 2. Master_Unit
    final shUnit = wb.worksheets.addWithName('Master_Unit');
    _writeHeader(shUnit, ['NO', 'Nama Unit', 'Kategori / Proyek', 'Tanggal Masuk', 'Status', 'Total Modal', 'Total Penjualan', 'Selisih / Laba', 'Catatan'], hdrStyle);
    for (int i = 0; i < units.length; i++) {
      final u = units[i];
      _writeRow(shUnit, i + 2, [u.unit.noUnit, u.unit.namaUnit, u.unit.namaProyek, u.unit.tanggalMasuk, u.unit.statusUnit, u.totalModal, u.totalPenjualan, u.totalPenjualan - u.totalModal, u.unit.catatan]);
    }

    // 3. Rincian_Modal
    final shMod = wb.worksheets.addWithName('Rincian_Modal');
    _writeHeader(shMod, ['Tanggal', 'Unit ID', 'Kategori Modal', 'Deskripsi', 'Nominal'], hdrStyle);
    for (int i = 0; i < modals.length; i++) {
      final m = modals[i];
      _writeRow(shMod, i + 2, [m.tanggal, m.unitId, m.kategoriModal, m.deskripsi, m.nominal]);
    }

    // 4. Penjualan_Invoice_Nota
    final shSale = wb.worksheets.addWithName('Penjualan_Invoice_Nota');
    _writeHeader(shSale, ['No Invoice / Nota', 'Tanggal Jual', 'Unit ID', 'Jenis Penjualan', 'Nama Item', 'Pembeli', 'Nominal Jual', 'Metode Bayar', 'Status Bayar', 'Catatan'], hdrStyle);
    for (int i = 0; i < sales.length; i++) {
      final s = sales[i];
      _writeRow(shSale, i + 2, [s.noInvoice.isEmpty ? s.jualId : s.noInvoice, s.tanggalJual, s.unitId, s.jenisPenjualan, s.namaItem, s.pembeli, s.nominalJual, s.metodeBayar, s.statusBayar, s.catatan]);
    }

    // 5. Piutang_Non_Lunas
    final shPtg = wb.worksheets.addWithName('Piutang_Non_Lunas');
    _writeHeader(shPtg, ['NO', 'NAMA', 'NAMA UNIT', 'MODAL', 'HARGA JUAL', 'DP', 'ANGSURAN KE', 'JANGKA', 'DENDA', 'TOTAL MASUK', 'SELISIH PEMBAYARAN', 'PROFIT ESTIMASI', 'STATUS'], hdrStyle);
    for (int i = 0; i < piutang.length; i++) {
      final p = piutang[i];
      _writeRow(shPtg, i + 2, [p.noUrut, p.namaCustomer, p.namaUnit, p.modalUnit, p.hargaJual, p.dp, p.angsuranKe, p.jangka, p.denda, p.totalDibayar, p.selisihPembayaran, p.profitEstimasi, p.statusPiutang]);
    }

    // 6. Riwayat_Angsuran_Nota
    final shAng = wb.worksheets.addWithName('Riwayat_Angsuran_Nota');
    _writeHeader(shAng, ['No Kwitansi / Nota', 'Tanggal Bayar', 'NO', 'NAMA', 'NAMA UNIT', 'DP', 'ANGSURAN KE', 'JANGKA', 'Nominal Angsuran', 'DENDA', 'TOTAL BAYAR', 'Metode', 'Catatan'], hdrStyle);
    for (int i = 0; i < angsuran.length; i++) {
      final a = angsuran[i];
      _writeRow(shAng, i + 2, ['KWT-${a.noUrut}-KE${a.angsuranKe}', a.tanggalBayar, a.noUrut, a.namaCustomer, a.namaUnit, a.dp, a.angsuranKe, a.jangka, a.nominalAngsuran, a.denda, a.totalBayar, a.metodeBayar, a.catatan]);
    }

    // 7. Kas_Operasional
    final shKas = wb.worksheets.addWithName('Kas_Operasional');
    _writeHeader(shKas, ['Tanggal', 'Tipe Kas', 'Kategori', 'Deskripsi', 'Nominal'], hdrStyle);
    for (int i = 0; i < kas.length; i++) {
      final k = kas[i];
      _writeRow(shKas, i + 2, [k.tanggal, k.tipeKas, k.kategori, k.deskripsi, k.nominal]);
    }

    // 8. Stok_Part
    final shStok = wb.worksheets.addWithName('Stok_Part');
    _writeHeader(shStok, ['Unit ID', 'Nama Part', 'Kondisi', 'Estimasi Harga', 'Status Stok', 'Catatan'], hdrStyle);
    for (int i = 0; i < allStok.length; i++) {
      final st = allStok[i];
      _writeRow(shStok, i + 2, [st.unitId, st.namaPart, st.kondisi, st.estimasiHarga, st.statusStok, st.catatan]);
    }

    final rawBytes = wb.saveAsStream();
    wb.dispose();

    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final fileName = 'Laporan_Jajang_$stamp.xlsx';
    final xfile = XFile.fromData(
      Uint8List.fromList(rawBytes),
      name: fileName,
      mimeType: _xlsxMime,
    );

    String savedInfo = fileName;
    if (kIsWeb) {
      await xfile.saveTo(fileName);
      savedInfo = 'Diunduh ke folder Downloads browser ($fileName)';
    } else {
      final dir = await getDownloadsDirectory() ?? await getApplicationDocumentsDirectory();
      final fullPath = '${dir.path}/$fileName';
      await xfile.saveTo(fullPath);
      savedInfo = fullPath;
      await Share.shareXFiles(
        [XFile(fullPath, mimeType: _xlsxMime)],
        text: 'Laporan Excel APK Jajang ($periodeLabel)',
      );
    }

    final totalRows = units.length + modals.length + sales.length + piutang.length + angsuran.length + kas.length + allStok.length;
    return ExcelExportResult(fileName: fileName, savedInfo: savedInfo, totalRows: totalRows);
  }
}