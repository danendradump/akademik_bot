import 'package:akademik_bot/src/stemmer.dart';
import 'package:test/test.dart';

void main() {
  const stemmer = StemmerIndonesia();

  group('stemmer: kasus yang diharapkan', () {
    // Setiap pasangan dihitung manual sesuai urutan langkah di stemmer.dart.
    final kasus = <String, String>{
      'daftar': 'daftar', // tidak ada imbuhan
      'mendaftarkan': 'daftar', // -kan, lalu men-
      'didaftarkan': 'daftar', // -kan, lalu di-
      'terdaftar': 'daftar', // ter-
      'pendaftaran': 'daftar', // -an, lalu pen-
      'melakukan': 'laku', // -kan, lalu me-
      'perkuliahan': 'kuliah', // -an, lalu per-
      'pembelajaran': 'belajar', // -an, lalu pem-
      'menggunakan': 'guna', // -kan, lalu meng-
      'gunakan': 'guna', // -kan saja
      'mahasiswanya': 'mahasiswa', // -nya
      'kuliahnya': 'kuliah', // -nya
      'registrasi': 'registras', // -i
      'herregistrasi': 'herregistras', // -i
      'cuti': 'cut', // -i, sisa 3 huruf masih diterima
    };

    kasus.forEach((kata, hasilYangDiharapkan) {
      test('$kata -> $hasilYangDiharapkan', () {
        expect(stemmer.stem(kata), hasilYangDiharapkan);
      });
    });
  });

  group('stemmer: batas panjang', () {
    test('kata 3 huruf atau kurang tidak diubah', () {
      expect(stemmer.stem('dan'), 'dan');
      expect(stemmer.stem('kan'), 'kan');
    });

    test('penghapusan dibatalkan jika sisa kata kurang dari 3 huruf', () {
      // "buku" dikurangi "ku" menjadi "bu" (2 huruf), jadi tidak diubah.
      expect(stemmer.stem('buku'), 'buku');
      // "kamu" dikurangi "mu" menjadi "ka" (2 huruf), jadi tidak diubah.
      expect(stemmer.stem('kamu'), 'kamu');
    });
  });

  group('stemmer: konsistensi antarkata satu keluarga', () {
    test('kata dengan imbuhan berbeda menghasilkan bentuk dasar yang sama', () {
      expect(stemmer.stem('menggunakan'), stemmer.stem('gunakan'));
      expect(stemmer.stem('mendaftarkan'), stemmer.stem('pendaftaran'));
    });
  });

  group('stemmer: keterbatasan (perilaku yang diketahui, bukan hasil ideal)',
      () {
    test('huruf luluh tidak dikembalikan: menulis -> ulis', () {
      // Hasil yang seharusnya: "tulis". Ini diuji agar keterbatasannya
      // terdokumentasi dan terlihat saat evaluasi.
      expect(stemmer.stem('menulis'), 'ulis');
    });

    test('awalan meny- membuang huruf s: menyimpan -> imp', () {
      // "menyimpan" -> "menyimp" (-an) -> "imp" (meny-).
      // Huruf s dari "simpan" hilang, jadi hasilnya tidak sama dengan
      // "simpan" -> "simp".
      expect(stemmer.stem('menyimpan'), 'imp');
      expect(stemmer.stem('simpan'), 'simp');
    });

    test('-nya dikira akhiran kepemilikan: bertanya -> berta', () {
      // "tanya" tetap "tanya", jadi keduanya tidak cocok.
      expect(stemmer.stem('bertanya'), 'berta');
      expect(stemmer.stem('tanya'), 'tanya');
    });
  });
}