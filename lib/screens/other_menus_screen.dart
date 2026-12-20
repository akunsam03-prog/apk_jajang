import 'package:flutter/material.dart';
import '../db/database_helper.dart';
import '../services/gdrive_sync_service.dart';

class PlaceholderMenuScreen extends StatelessWidget {
  final String title;
  final String tableName;
  final String description;

  const PlaceholderMenuScreen({
    super.key,
    required this.title,
    required this.tableName,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Card(
        margin: const EdgeInsets.all(20),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.schema_outlined, size: 44, color: Colors.indigo),
              const SizedBox(height: 10),
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(description, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 10),
              Chip(label: Text('Tabel SQLite & Sheet siap: $tableName', style: const TextStyle(fontSize: 12))),
            ],
          ),
        ),
      ),
    );
  }
}

class SyncBackupScreen extends StatefulWidget {
  final ValueNotifier<int> refreshTrigger;
  const SyncBackupScreen({super.key, required this.refreshTrigger});

  @override
  State<SyncBackupScreen> createState() => _SyncBackupScreenState();
}

class _SyncBackupScreenState extends State<SyncBackupScreen> {
  final _urlCtrl = TextEditingController(text: GDriveSyncService.webAppUrl);
  int _pending = 0;
  bool _syncing = false;
  String _statusMsg = GDriveSyncService.lastSyncMessage;

  @override
  void initState() {
    super.initState();
    widget.refreshTrigger.addListener(_loadStatus);
    _loadStatus();
  }

  @override
  void dispose() {
    widget.refreshTrigger.removeListener(_loadStatus);
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    final pend = await DatabaseHelper.instance.countPendingSync();
    if (!mounted) return;
    setState(() {
      _pending = pend;
      _statusMsg = GDriveSyncService.lastSyncMessage;
    });
  }

  Future<void> _doSync() async {
    setState(() {
      _syncing = true;
      _statusMsg = 'Sedang mencadangkan data & foto bukti ke Google Drive...';
    });
    final res = await GDriveSyncService.syncNow(_urlCtrl.text);
    widget.refreshTrigger.value++;
    await _loadStatus();
    if (!mounted) return;
    setState(() {
      _syncing = false;
      _statusMsg = res;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.cloud_done_rounded, size: 32, color: Colors.green.shade700),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Auto-Backup Aktif', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          Text('Otomatis mencadangkan data & foto setiap 1 jam', style: TextStyle(fontSize: 12, color: Colors.grey)),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(height: 22),
                Text('Terakhir Backup: ${GDriveSyncService.lastSyncTime}', style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 4),
                Text(GDriveSyncService.nextSyncInfo, style: TextStyle(fontSize: 12, color: Colors.indigo.shade700, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text(
                  _pending == 0 ? 'Semua data sudah tersimpan di Google Drive' : '$_pending data menunggu jadwal backup',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: _pending == 0 ? Colors.green.shade700 : Colors.orange.shade800,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _syncing ? null : _doSync,
                    icon: _syncing
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.sync),
                    label: Text(_syncing ? 'MEMPROSES BACKUP...' : 'BACKUP SEKARANG'),
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _statusMsg.startsWith('OK:') ? Colors.green.shade50 : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(_statusMsg, style: const TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        // Menu terlipat khusus developer agar tidak membingungkan user
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.settings_outlined, size: 20),
            title: const Text('Pengaturan Server (Khusus Admin)', style: TextStyle(fontSize: 13)),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: TextField(
                  controller: _urlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'URL Web App Google Apps Script',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}