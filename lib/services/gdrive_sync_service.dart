import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../db/database_helper.dart';

class GDriveSyncService {
  static String webAppUrl =
      'https://script.google.com/macros/s/AKfycbyVjfVWl_xqUX4W5decGmyFASrOHK0hGOBPRomF-joheDktPiqEKYT7YrNlrH9-O4nd_A/exec';
  static String lastSyncTime = '-';
  static String nextSyncInfo = 'Otomatis setiap 1 jam (Incremental)';
  static String lastSyncMessage = 'One-Way Incremental Sync aktif. Hanya mengirim data yang berubah.';
  static bool _isSyncing = false;
  static Timer? _hourlyTimer;
  static VoidCallback? onSyncCompleted;

  static void startHourlyAutoSync({VoidCallback? onDone}) {
    if (onDone != null) onSyncCompleted = onDone;
    _hourlyTimer?.cancel();

    Future.delayed(const Duration(seconds: 8), () {
      syncNow(webAppUrl);
    });

    _hourlyTimer = Timer.periodic(const Duration(hours: 1), (_) {
      syncNow(webAppUrl);
    });
  }

  static void stopHourlyAutoSync() {
    _hourlyTimer?.cancel();
    _hourlyTimer = null;
  }

  static void triggerAutoBackup() {
    if (_isSyncing || webAppUrl.isEmpty) return;
    syncNow(webAppUrl);
  }

  static Future<String> syncNow(String url) async {
    final cleanUrl = url.trim();
    if (cleanUrl.isEmpty || !cleanUrl.startsWith('https://script.google.com/')) {
      return 'URL server backup tidak valid.';
    }
    if (_isSyncing) return 'Backup sedang berjalan...';
    _isSyncing = true;
    webAppUrl = cleanUrl;

    try {
      final data = await DatabaseHelper.instance.getSyncPayload();
      final units = (data['units'] as List);
      final modals = (data['modals'] as List);
      final sales = (data['sales'] as List);
      final parts = (data['parts'] as List);
      final kas = (data['kas'] as List);
      final fotos = (data['fotos'] as List);

      final totalChanged = units.length + modals.length + sales.length + parts.length + kas.length + fotos.length;

      if (totalChanged == 0) {
        lastSyncMessage = 'Sudah sinkron (0 perubahan baru). Tidak perlu kirim ulang.';
        return 'OK: $lastSyncMessage';
      }

      final syncTs = DateTime.now().toIso8601String().substring(0, 19).replaceAll('T', ' ');
      final bodyMap = {
        'platform': kIsWeb ? 'Chrome Web' : defaultTargetPlatform.name,
        'device_name': 'APK Jajang',
        'units': units,
        'modals': modals,
        'sales': sales,
        'parts': parts,
        'kas': kas,
        'fotos': fotos,
      };

      final response = await http.post(
        Uri.parse(cleanUrl),
        headers: {'Content-Type': 'text/plain;charset=utf-8'},
        body: jsonEncode(bodyMap),
      );

      if (response.statusCode == 200 || response.statusCode == 302) {
        await DatabaseHelper.instance.markAllSynced(syncTs, totalChanged);
        final next = DateTime.now().add(const Duration(hours: 1));
        lastSyncTime = syncTs;
        nextSyncInfo = 'Jadwal berikutnya: ${next.hour.toString().padLeft(2, '0')}:${next.minute.toString().padLeft(2, '0')}';
        lastSyncMessage = 'Incremental Sync berhasil ($totalChanged baris berubah dikirim ke GDrive/Sheets).';
        onSyncCompleted?.call();
        return 'OK: $lastSyncMessage';
      } else {
        lastSyncMessage = 'Gagal backup (HTTP ${response.statusCode}). Data tetap aman di SQLite.';
        return lastSyncMessage;
      }
    } catch (_) {
      lastSyncMessage = 'Mode Offline. Data aman di SQLite & akan sync otomatis saat online.';
      return lastSyncMessage;
    } finally {
      _isSyncing = false;
    }
  }
}