import 'package:akademik_bot/src/preprocessing.dart';
import 'package:test/test.dart';

/// Stopword kecil khusus untuk contoh uji. Tidak memakai file data/.
final stopwordsContoh = <String>{'yang', 'dan', 'di', 'setiap', 'ke'};

/// Sinonim kecil khusus untuk contoh uji.
final sinonimContoh = bacaSinonim({
  'herregistrasi': ['herreg', 'daftar ulang'],
  'ipk': ['indeks prestasi kumulatif'],
});

void main() {
  group('bersihkanTeks', () {
    test('huruf kecil, tanda baca jadi spasi, spasi dirapikan', () {
      // Hitung manual:
      // "IPK (Indeks Prestasi Kumulatif) -- 3,5!"
      // -> "ipk (indeks prestasi kumulatif) -- 3,5!"
      // -> "ipk  indeks prestasi kumulatif     3 5 "
      // -> "ipk indeks prestasi kumulatif 3 5"
      expect(
        bersihkanTeks('IPK (Indeks Prestasi Kumulatif) -- 3,5!'),
        'ipk indeks prestasi kumulatif 3 5',
      );
    });
  });

  group('terapkanSinonim', () {
    test('varian diganti bentuk baku', () {
      expect(
        terapkanSinonim('herreg dan daftar ulang', sinonimContoh),
        'herregistrasi dan herregistrasi',
      );
    });

    test('bentuk baku tidak berubah, karena batas kata dijaga', () {
      // "herreg" ada di dalam "herregistrasi", tetapi tidak di batas kata.
      expect(
        terapkanSinonim('herregistrasi', sinonimContoh),
        'herregistrasi',
      );
    });
  });

  group('tokenisasi dan hapusStopword', () {
    test('spasi berlebih tidak menghasilkan token kosong', () {
      expect(tokenisasi('  a   b '), ['a', 'b']);
    });

    test('stopword dibuang dari daftar token', () {
      expect(
        hapusStopword(['yang', 'mahasiswa', 'dan'], {'yang', 'dan'}),
        ['mahasiswa'],
      );
    });
  });

  group('bacaSinonim', () {
    test('varian dibuat huruf kecil dan dipetakan ke bentuk baku', () {
      expect(
        bacaSinonim({
          'herregistrasi': ['Herreg', 'Daftar Ulang'],
        }),
        {'herreg': 'herregistrasi', 'daftar ulang': 'herregistrasi'},
      );
    });
  });

  group('Preprocessor (pipeline lengkap)', () {
    final pp = Preprocessor(
      stopwords: stopwordsContoh,
      sinonim: sinonimContoh,
    );
    final ppTanpaStemming = Preprocessor(
      stopwords: stopwordsContoh,
      sinonim: sinonimContoh,
      gunakanStemming: false,
    );

    const dokumen = 'Mahasiswa wajib melakukan herregistrasi setiap semester.';

    test('dokumen contoh dengan stemming', () {
      // Hitung manual:
      // 1. bersih    : "mahasiswa wajib melakukan herregistrasi setiap semester"
      // 2. sinonim   : tidak ada yang berubah
      // 3. stopword  : buang "setiap" -> mahasiswa wajib melakukan herregistrasi semester
      // 4. stemming  : melakukan -> laku, herregistrasi -> herregistras
      expect(
        pp.proses(dokumen),
        ['mahasiswa', 'wajib', 'laku', 'herregistras', 'semester'],
      );
    });

    test('dokumen contoh tanpa stemming', () {
      expect(
        ppTanpaStemming.proses(dokumen),
        ['mahasiswa', 'wajib', 'melakukan', 'herregistrasi', 'semester'],
      );
    });

    test('varian dan bentuk baku menghasilkan token yang sama', () {
      // Ini alasan utama pipeline dipakai untuk dokumen dan kueri:
      // kueri "herreg" harus cocok dengan dokumen "herregistrasi".
      expect(pp.proses('herreg'), ['herregistras']);
      expect(pp.proses('daftar ulang'), pp.proses('herreg'));
      expect(pp.proses('herregistrasi'), pp.proses('herreg'));
    });

    test('singkatan dan kepanjangannya menghasilkan token yang sama', () {
      expect(pp.proses('IPK'), ['ipk']);
      expect(pp.proses('Indeks Prestasi Kumulatif'), ['ipk']);
    });
  });

  group('data/ (file yang bisa diedit)', () {
    test('stopwords.txt dimuat tanpa baris komentar', () async {
      final sw = await muatStopwords('data/stopwords.txt');
      expect(sw, contains('yang'));
      expect(sw, contains('dan'));
      // Kata tanya dan negasi sengaja tidak masuk stopword.
      expect(sw, isNot(contains('bagaimana')));
      expect(sw, isNot(contains('tidak')));
      expect(sw.any((k) => k.startsWith('#')), isFalse);
    });

    test('synonyms.json dimuat dengan benar', () async {
      final sin = await muatSinonim('data/synonyms.json');
      expect(sin, containsPair('herreg', 'herregistrasi'));
      expect(sin, containsPair('indeks prestasi kumulatif', 'ipk'));
    });
  });
}