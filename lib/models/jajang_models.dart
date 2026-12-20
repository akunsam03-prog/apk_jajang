class UnitModel {
  final String unitId;
  final String noUnit;
  final String namaUnit;
  final String namaProyek;
  final String tanggalMasuk;
  final String statusUnit;
  final String catatan;
  final String updatedAt;
  final String syncStatus;

  UnitModel({
    required this.unitId,
    required this.noUnit,
    required this.namaUnit,
    required this.namaProyek,
    required this.tanggalMasuk,
    this.statusUnit = 'Aktif',
    this.catatan = '',
    required this.updatedAt,
    this.syncStatus = 'PENDING',
  });

  Map<String, dynamic> toMap() => {
        'unit_id': unitId,
        'no_unit': noUnit,
        'nama_unit': namaUnit,
        'nama_proyek': namaProyek,
        'tanggal_masuk': tanggalMasuk,
        'status_unit': statusUnit,
        'catatan': catatan,
        'updated_at': updatedAt,
        'sync_status': syncStatus,
      };

  factory UnitModel.fromMap(Map<String, dynamic> m) => UnitModel(
        unitId: m['unit_id'] as String,
        noUnit: (m['no_unit'] ?? '') as String,
        namaUnit: (m['nama_unit'] ?? '') as String,
        namaProyek: (m['nama_proyek'] ?? '') as String,
        tanggalMasuk: (m['tanggal_masuk'] ?? '') as String,
        statusUnit: (m['status_unit'] ?? 'Aktif') as String,
        catatan: (m['catatan'] ?? '') as String,
        updatedAt: (m['updated_at'] ?? '') as String,
        syncStatus: (m['sync_status'] ?? 'PENDING') as String,
      );
}

class ModalItem {
  final String modalId;
  final String unitId;
  final String tanggal;
  final String kategoriModal;
  final String deskripsi;
  final double nominal;
  final int isDeleted;
  final String updatedAt;

  ModalItem({
    required this.modalId,
    required this.unitId,
    required this.tanggal,
    required this.kategoriModal,
    required this.deskripsi,
    required this.nominal,
    this.isDeleted = 0,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
        'modal_id': modalId,
        'unit_id': unitId,
        'tanggal': tanggal,
        'kategori_modal': kategoriModal,
        'deskripsi': deskripsi,
        'nominal': nominal,
        'is_deleted': isDeleted,
        'updated_at': updatedAt,
      };

  factory ModalItem.fromMap(Map<String, dynamic> m) => ModalItem(
        modalId: m['modal_id'] as String,
        unitId: m['unit_id'] as String,
        tanggal: (m['tanggal'] ?? '') as String,
        kategoriModal: (m['kategori_modal'] ?? '') as String,
        deskripsi: (m['deskripsi'] ?? '') as String,
        nominal: (m['nominal'] as num).toDouble(),
        isDeleted: (m['is_deleted'] ?? 0) as int,
        updatedAt: (m['updated_at'] ?? '') as String,
      );
}

class PenjualanItem {
  final String jualId;
  final String unitId;
  final String tanggalJual;
  final String jenisPenjualan;
  final String namaItem;
  final String pembeli;
  final double nominalJual;
  final String metodeBayar; // Cash, Transfer, Pending / Invoice
  final String statusBayar; // LUNAS, BELUM BAYAR
  final String noInvoice;
  final String catatan;
  final int isDeleted;
  final String updatedAt;

  PenjualanItem({
    required this.jualId,
    required this.unitId,
    required this.tanggalJual,
    required this.jenisPenjualan,
    required this.namaItem,
    required this.pembeli,
    required this.nominalJual,
    this.metodeBayar = 'Cash',
    this.statusBayar = 'LUNAS',
    this.noInvoice = '',
    this.catatan = '',
    this.isDeleted = 0,
    required this.updatedAt,
  });

  bool get isBelumBayar => statusBayar == 'BELUM BAYAR';

  Map<String, dynamic> toMap() => {
        'jual_id': jualId,
        'unit_id': unitId,
        'tanggal_jual': tanggalJual,
        'jenis_penjualan': jenisPenjualan,
        'nama_item': namaItem,
        'pembeli': pembeli,
        'nominal_jual': nominalJual,
        'metode_bayar': metodeBayar,
        'status_bayar': statusBayar,
        'no_invoice': noInvoice,
        'catatan': catatan,
        'is_deleted': isDeleted,
        'updated_at': updatedAt,
      };

  factory PenjualanItem.fromMap(Map<String, dynamic> m) => PenjualanItem(
        jualId: m['jual_id'] as String,
        unitId: m['unit_id'] as String,
        tanggalJual: (m['tanggal_jual'] ?? '') as String,
        jenisPenjualan: (m['jenis_penjualan'] ?? 'Jual Utuh / Borongan') as String,
        namaItem: (m['nama_item'] ?? '') as String,
        pembeli: (m['pembeli'] ?? '') as String,
        nominalJual: (m['nominal_jual'] as num).toDouble(),
        metodeBayar: (m['metode_bayar'] ?? 'Cash') as String,
        statusBayar: (m['status_bayar'] ?? 'LUNAS') as String,
        noInvoice: (m['no_invoice'] ?? '') as String,
        catatan: (m['catatan'] ?? '') as String,
        isDeleted: (m['is_deleted'] ?? 0) as int,
        updatedAt: (m['updated_at'] ?? '') as String,
      );
}

class UnitSummary {
  final UnitModel unit;
  final double totalModal;
  final double totalPenjualan;
  final double totalLunas;
  final double totalBelumBayar;

  UnitSummary({
    required this.unit,
    required this.totalModal,
    required this.totalPenjualan,
    this.totalLunas = 0,
    this.totalBelumBayar = 0,
  });

  double get selisih => totalPenjualan - totalModal;
  double get marginPersen => totalModal > 0 ? (selisih / totalModal) * 100 : 0;
  bool get isProfit => selisih >= 0;
}
class FotoBuktiItem {
  final String fotoId;
  final String tipeBukti; // 'Pembelian / Modal' atau 'Penjualan / COD'
  final String unitId;
  final String refId; // modal_id atau no_invoice
  final String namaFileOtomatis;
  final String tanggalUpload;
  final int ukuranKb;
  final String imageBase64;
  final String gdriveFolderId;
  final String catatan;
  final String syncStatus;

  FotoBuktiItem({
    required this.fotoId,
    required this.tipeBukti,
    required this.unitId,
    required this.refId,
    required this.namaFileOtomatis,
    required this.tanggalUpload,
    required this.ukuranKb,
    required this.imageBase64,
    required this.gdriveFolderId,
    this.catatan = '',
    this.syncStatus = 'PENDING',
  });

  Map<String, dynamic> toMap() => {
        'foto_id': fotoId,
        'tipe_bukti': tipeBukti,
        'unit_id': unitId,
        'ref_id': refId,
        'nama_file_otomatis': namaFileOtomatis,
        'tanggal_upload': tanggalUpload,
        'ukuran_kb': ukuranKb,
        'image_base64': imageBase64,
        'gdrive_folder_id': gdriveFolderId,
        'catatan': catatan,
        'sync_status': syncStatus,
      };

  factory FotoBuktiItem.fromMap(Map<String, dynamic> m) => FotoBuktiItem(
        fotoId: m['foto_id'] as String,
        tipeBukti: (m['tipe_bukti'] ?? 'Pembelian / Modal') as String,
        unitId: (m['unit_id'] ?? '') as String,
        refId: (m['ref_id'] ?? '') as String,
        namaFileOtomatis: (m['nama_file_otomatis'] ?? '') as String,
        tanggalUpload: (m['tanggal_upload'] ?? '') as String,
        ukuranKb: (m['ukuran_kb'] ?? 0) as int,
        imageBase64: (m['image_base64'] ?? '') as String,
        gdriveFolderId: (m['gdrive_folder_id'] ?? '') as String,
        catatan: (m['catatan'] ?? '') as String,
        syncStatus: (m['sync_status'] ?? 'PENDING') as String,
      );
}
class StokPartItem {
  final String partId;
  final String unitId;
  final String namaPart;
  final String kondisi;
  final double estimasiHarga;
  final String statusStok; // Tersedia, Terjual
  final String jualIdRef;
  final String catatan;
  final String updatedAt;

  StokPartItem({
    required this.partId,
    required this.unitId,
    required this.namaPart,
    this.kondisi = 'Bekas Bagus',
    this.estimasiHarga = 0,
    this.statusStok = 'Tersedia',
    this.jualIdRef = '',
    this.catatan = '',
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
        'part_id': partId,
        'unit_id': unitId,
        'nama_part': namaPart,
        'kondisi': kondisi,
        'estimasi_harga': estimasiHarga,
        'status_stok': statusStok,
        'jual_id_ref': jualIdRef,
        'catatan': catatan,
        'updated_at': updatedAt,
      };

  factory StokPartItem.fromMap(Map<String, dynamic> m) => StokPartItem(
        partId: m['part_id'] as String,
        unitId: (m['unit_id'] ?? '') as String,
        namaPart: (m['nama_part'] ?? '') as String,
        kondisi: (m['kondisi'] ?? 'Bekas Bagus') as String,
        estimasiHarga: ((m['estimasi_harga'] ?? 0) as num).toDouble(),
        statusStok: (m['status_stok'] ?? 'Tersedia') as String,
        jualIdRef: (m['jual_id_ref'] ?? '') as String,
        catatan: (m['catatan'] ?? '') as String,
        updatedAt: (m['updated_at'] ?? '') as String,
      );
}

class KasOperasionalItem {
  final String kasId;
  final String tanggal;
  final String tipeKas; // Keluar, Masuk
  final String kategori;
  final String unitIdRef;
  final String deskripsi;
  final double nominal;
  final String updatedAt;

  KasOperasionalItem({
    required this.kasId,
    required this.tanggal,
    required this.tipeKas,
    required this.kategori,
    this.unitIdRef = '',
    this.deskripsi = '',
    required this.nominal,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
        'kas_id': kasId,
        'tanggal': tanggal,
        'tipe_kas': tipeKas,
        'kategori': kategori,
        'unit_id_ref': unitIdRef,
        'deskripsi': deskripsi,
        'nominal': nominal,
        'updated_at': updatedAt,
      };

  factory KasOperasionalItem.fromMap(Map<String, dynamic> m) => KasOperasionalItem(
        kasId: m['kas_id'] as String,
        tanggal: (m['tanggal'] ?? '') as String,
        tipeKas: (m['tipe_kas'] ?? 'Keluar') as String,
        kategori: (m['kategori'] ?? '') as String,
        unitIdRef: (m['unit_id_ref'] ?? '') as String,
        deskripsi: (m['deskripsi'] ?? '') as String,
        nominal: ((m['nominal'] ?? 0) as num).toDouble(),
        updatedAt: (m['updated_at'] ?? '') as String,
      );
}