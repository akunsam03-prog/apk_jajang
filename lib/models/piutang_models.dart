class PiutangItem {
  final String piutangId;
  final String noUrut;
  final String unitId;
  final String namaCustomer;
  final String namaUnit;
  final double modalUnit;
  final double hargaJual;
  final double dp;
  final String jangka;
  final int angsuranKe;
  final double totalAngsuran;
  final double denda;
  final String catatan;
  final int isDeleted;
  final String updatedAt;

  PiutangItem({
    required this.piutangId,
    required this.noUrut,
    this.unitId = '',
    required this.namaCustomer,
    required this.namaUnit,
    required this.modalUnit,
    required this.hargaJual,
    required this.dp,
    required this.jangka,
    this.angsuranKe = 0,
    this.totalAngsuran = 0,
    this.denda = 0,
    this.catatan = '',
    this.isDeleted = 0,
    required this.updatedAt,
  });

  double get pokokDibayar => dp + totalAngsuran;
  double get totalDibayar => dp + totalAngsuran + denda;
  double get selisihPembayaran {
    final sisa = hargaJual - pokokDibayar;
    return sisa > 0 ? sisa : 0;
  }

  double get profitEstimasi => (hargaJual + denda) - modalUnit;
  String get statusPiutang => selisihPembayaran <= 0 ? 'LUNAS' : 'BELUM LUNAS';
  bool get isLunas => selisihPembayaran <= 0;

  Map<String, dynamic> toMap() => {
        'piutang_id': piutangId,
        'no_urut': noUrut,
        'unit_id': unitId,
        'nama_customer': namaCustomer,
        'nama_unit': namaUnit,
        'modal_unit': modalUnit,
        'harga_jual': hargaJual,
        'dp': dp,
        'jangka': jangka,
        'angsuran_ke': angsuranKe,
        'total_angsuran': totalAngsuran,
        'denda': denda,
        'total_dibayar': totalDibayar,
        'selisih_pembayaran': selisihPembayaran,
        'profit_estimasi': profitEstimasi,
        'status_piutang': statusPiutang,
        'catatan': catatan,
        'is_deleted': isDeleted,
        'updated_at': updatedAt,
      };

  factory PiutangItem.fromMap(Map<String, dynamic> m) => PiutangItem(
        piutangId: (m['piutang_id'] ?? '').toString(),
        noUrut: (m['no_urut'] ?? '').toString(),
        unitId: (m['unit_id'] ?? '').toString(),
        namaCustomer: (m['nama_customer'] ?? '').toString(),
        namaUnit: (m['nama_unit'] ?? '').toString(),
        modalUnit: ((m['modal_unit'] ?? 0) as num).toDouble(),
        hargaJual: ((m['harga_jual'] ?? 0) as num).toDouble(),
        dp: ((m['dp'] ?? 0) as num).toDouble(),
        jangka: (m['jangka'] ?? '').toString(),
        angsuranKe: ((m['angsuran_ke'] ?? 0) as num).toInt(),
        totalAngsuran: ((m['total_angsuran'] ?? 0) as num).toDouble(),
        denda: ((m['denda'] ?? 0) as num).toDouble(),
        catatan: (m['catatan'] ?? '').toString(),
        isDeleted: ((m['is_deleted'] ?? 0) as num).toInt(),
        updatedAt: (m['updated_at'] ?? '').toString(),
      );
}

class AngsuranItem {
  final String angsuranId;
  final String piutangId;
  final String noUrut;
  final String namaCustomer;
  final String namaUnit;
  final double dp;
  final int angsuranKe;
  final String jangka;
  final double nominalAngsuran;
  final double denda;
  final String tanggalBayar;
  final String metodeBayar;
  final String catatan;
  final int isDeleted;
  final String updatedAt;

  AngsuranItem({
    required this.angsuranId,
    required this.piutangId,
    required this.noUrut,
    required this.namaCustomer,
    required this.namaUnit,
    required this.dp,
    required this.angsuranKe,
    required this.jangka,
    required this.nominalAngsuran,
    this.denda = 0,
    required this.tanggalBayar,
    this.metodeBayar = 'Cash',
    this.catatan = '',
    this.isDeleted = 0,
    required this.updatedAt,
  });

  double get totalBayar => nominalAngsuran + denda;

  Map<String, dynamic> toMap() => {
        'angsuran_id': angsuranId,
        'piutang_id': piutangId,
        'no_urut': noUrut,
        'nama_customer': namaCustomer,
        'nama_unit': namaUnit,
        'dp': dp,
        'angsuran_ke': angsuranKe,
        'jangka': jangka,
        'nominal_angsuran': nominalAngsuran,
        'denda': denda,
        'total_bayar': totalBayar,
        'tanggal_bayar': tanggalBayar,
        'metode_bayar': metodeBayar,
        'catatan': catatan,
        'is_deleted': isDeleted,
        'updated_at': updatedAt,
      };

  factory AngsuranItem.fromMap(Map<String, dynamic> m) => AngsuranItem(
        angsuranId: (m['angsuran_id'] ?? '').toString(),
        piutangId: (m['piutang_id'] ?? '').toString(),
        noUrut: (m['no_urut'] ?? '').toString(),
        namaCustomer: (m['nama_customer'] ?? '').toString(),
        namaUnit: (m['nama_unit'] ?? '').toString(),
        dp: ((m['dp'] ?? 0) as num).toDouble(),
        angsuranKe: ((m['angsuran_ke'] ?? 0) as num).toInt(),
        jangka: (m['jangka'] ?? '').toString(),
        nominalAngsuran: ((m['nominal_angsuran'] ?? 0) as num).toDouble(),
        denda: ((m['denda'] ?? 0) as num).toDouble(),
        tanggalBayar: (m['tanggal_bayar'] ?? '').toString(),
        metodeBayar: (m['metode_bayar'] ?? 'Cash').toString(),
        catatan: (m['catatan'] ?? '').toString(),
        isDeleted: ((m['is_deleted'] ?? 0) as num).toInt(),
        updatedAt: (m['updated_at'] ?? '').toString(),
      );
}