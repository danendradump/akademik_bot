/// Stemmer bahasa Indonesia berbasis aturan (rule-based).
///
/// Dibuat sendiri tanpa library, supaya setiap langkahnya bisa dibaca,
/// diuji, dan dijelaskan saat presentasi.
///
/// Urutan langkah untuk satu kata:
///   1. Hapus partikel        : -lah, -kah, -tah, -pun
///   2. Hapus kepemilikan     : -nya, -ku, -mu
///   3. Hapus akhiran turunan : -kan, -an, -i
///   4. Hapus awalan          : meng-, meny-, men-, mem-, me-, peng-, peny-,
///                              pen-, pem-, per-, pe-, ber-, ter-, di-
///
/// Aturan umum:
///   - Kata 3 huruf atau kurang tidak diubah.
///   - Tiap kelompok imbuhan hanya menghapus satu imbuhan, yaitu yang pertama
///     cocok dalam daftar.
///   - Penghapusan dibatalkan jika sisa kata kurang dari 3 huruf.
///
/// Keterbatasan:
///   - Tidak memakai kamus, sehingga bisa salah potong.
///   - Huruf luluh tidak dikembalikan: "menulis" menjadi "ulis", bukan "tulis".
///   - Hanya satu awalan yang dihapus per kata.
///   - Akhiran -nya kadang terdeteksi keliru: "bertanya" menjadi "berta".
///   - Konsistensi lebih penting daripada kebenaran akar kata. Kata dari
///     keluarga yang sama harus menghasilkan bentuk yang sama di dokumen
///     maupun di kueri.
class StemmerIndonesia {
  /// Panjang minimal kata agar di-stem. Kata yang lebih pendek tidak diubah.
  static const int panjangMinKata = 4;

  /// Panjang minimal sisa kata setelah imbuhan dihapus.
  static const int panjangMinStem = 3;

  /// Partikel yang dihapus lebih dulu (contoh: "mahasiswa" + "lah").
  static const List<String> partikel = ['lah', 'kah', 'tah', 'pun'];

  /// Akhiran kepemilikan (contoh: "kuliahnya" menjadi "kuliah").
  static const List<String> kepemilikan = ['nya', 'ku', 'mu'];

  /// Akhiran turunan. "kan" harus dicek sebelum "an" dan "i".
  static const List<String> akhiranTurunan = ['kan', 'an', 'i'];

  /// Awalan. Urutannya penting: awalan yang lebih panjang dicek lebih dulu.
  static const List<String> awalan = [
    'meng', 'meny', 'men', 'mem', 'me',
    'peng', 'peny', 'pen', 'pem', 'per', 'pe',
    'ber', 'ter', 'di',
  ];

  const StemmerIndonesia();

  /// Mengembalikan bentuk dasar [kata].
  ///
  /// [kata] harus sudah huruf kecil dan bersih dari tanda baca.
  String stem(String kata) {
    if (kata.length < panjangMinKata) return kata;

    var hasil = _hapusAkhiran(kata, partikel);
    hasil = _hapusAkhiran(hasil, kepemilikan);
    hasil = _hapusAkhiran(hasil, akhiranTurunan);
    hasil = _hapusAwalan(hasil, awalan);
    return hasil;
  }

  /// Menghapus satu akhiran dari [daftar].
  ///
  /// Hanya akhiran pertama yang cocok yang diproses. Jika sisanya kurang dari
  /// [panjangMinStem], kata dibiarkan utuh.
  String _hapusAkhiran(String kata, List<String> daftar) {
    for (final akhiran in daftar) {
      if (kata.endsWith(akhiran)) {
        final sisa = kata.substring(0, kata.length - akhiran.length);
        return sisa.length >= panjangMinStem ? sisa : kata;
      }
    }
    return kata;
  }

  /// Menghapus satu awalan dari [daftar], dengan aturan yang sama seperti
  /// [_hapusAkhiran].
  String _hapusAwalan(String kata, List<String> daftar) {
    for (final awal in daftar) {
      if (kata.startsWith(awal)) {
        final sisa = kata.substring(awal.length);
        return sisa.length >= panjangMinStem ? sisa : kata;
      }
    }
    return kata;
  }
}