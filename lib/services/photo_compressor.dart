import 'dart:convert';
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

class CompressedPhotoResult {
  final Uint8List bytes;
  final String base64Data;
  final int sizeKb;
  final int originalKb;

  CompressedPhotoResult({
    required this.bytes,
    required this.base64Data,
    required this.sizeKb,
    required this.originalKb,
  });
}

class EvidenceConfig {
  static const String folderIndukId = '1NmvONrV2AaAlVgmsTbWpSi009gUk4q6p';
  static const String folderPembelianId = '1ww3Ls5cnqZ3UWOsGVTtyw13XuM83W_zV';
  static const String folderPenjualanId = '1O8qURkIrzs0hvPX951w3DRvHxmjkKOLC';
  static const String folderNotaPdfId = '1zzbixqS2wKd6ioMnMkWwaX2hRN8N7bbU';

  static String _clean(String raw) {
    final s = raw.trim().replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_');
    return s.replaceAll(RegExp(r'^_+|_+$'), '');
  }

  static String buildPurchaseFileName({
    required String noUnit,
    required String namaProyek,
    required String kategori,
  }) {
    final tgl = DateTime.now().toIso8601String().substring(0, 10).replaceAll('-', '');
    final p1 = _clean(noUnit.isEmpty ? 'UNIT' : noUnit);
    final p2 = _clean(namaProyek.isEmpty ? 'Proyek' : namaProyek);
    final p3 = _clean(kategori.isEmpty ? 'Modal' : kategori);
    return 'BELI_${p1}_${p2}_${p3}_$tgl.jpg';
  }

  static String buildSaleFileName({
    required String noInvoice,
    required String namaItem,
  }) {
    final tgl = DateTime.now().toIso8601String().substring(0, 10).replaceAll('-', '');
    final p1 = _clean(noInvoice.isEmpty ? 'INV' : noInvoice);
    final p2 = _clean(namaItem.isEmpty ? 'Item' : namaItem);
    return 'JUAL_${p1}_${p2}_$tgl.jpg';
  }

  static Future<CompressedPhotoResult?> pickAndCompress({
    ImageSource source = ImageSource.gallery,
    int maxWidth = 1080,
    int quality = 68,
  }) async {
    final picker = ImagePicker();
    final XFile? file = await picker.pickImage(source: source);
    if (file == null) return null;

    final rawBytes = await file.readAsBytes();
    final originalKb = (rawBytes.length / 1024).ceil();

    Uint8List outBytes = rawBytes;
    try {
      final decoded = img.decodeImage(rawBytes);
      if (decoded != null) {
        final resized = decoded.width > maxWidth
            ? img.copyResize(decoded, width: maxWidth)
            : decoded;
        outBytes = Uint8List.fromList(img.encodeJpg(resized, quality: quality));
      }
    } catch (_) {
      // Jika bukan format gambar standar, simpan bytes asli
      outBytes = rawBytes;
    }

    final sizeKb = (outBytes.length / 1024).ceil();
    return CompressedPhotoResult(
      bytes: outBytes,
      base64Data: base64Encode(outBytes),
      sizeKb: sizeKb,
      originalKb: originalKb,
    );
  }
}