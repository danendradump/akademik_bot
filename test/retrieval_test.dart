import 'dart:math';

import 'package:akademik_bot/src/chunking.dart';
import 'package:akademik_bot/src/config.dart';
import 'package:akademik_bot/src/indexer.dart';
import 'package:akademik_bot/src/preprocessing.dart';
import 'package:akademik_bot/src/retrieval.dart';
import 'package:test/test.dart';

/// Chunk uji dengan metadata tetap.
Chunk chunkUji(String id, String teks) => Chunk(
      id: id,
      judul: 'Uji',
      sumber: 'uji',
      bagian: 'Uji',
      berlakuSampai: null,
      jumlahKata: teks.split(' ').length,
      teks: teks,
    );

void main() {
  group('cosineSimilarity', () {
    test('(1, 1) terhadap (1, 0) menghasilkan 1 / akar(2)', () {
      // dot = 1, ||a|| = akar(2), ||b|| = 1, jadi cos = 1 / akar(2).
      expect(
        cosineSimilarity({'x': 1.0, 'y': 1.0}, {'x': 1.0}),
        closeTo(1 / sqrt(2), 1e-9),
      );
    });

    test('arah yang sama menghasilkan 1 meskipun panjangnya berbeda', () {
      expect(cosineSimilarity({'x': 1.0}, {'x': 10.0}), closeTo(1, 1e-9));
    });

    test('tidak ada term bersama menghasilkan 0', () {
      expect(cosineSimilarity({'x': 1.0}, {'y': 1.0}), closeTo(0, 1e-9));
    });
  });

  group('MesinPencarian', () {
    // Korpus uji (tanpa stemming dan stopword), sama dengan indexer_test:
    //   A: "daftar ulang daftar"  -> skor tinggi untuk "daftar ulang"
    //   B: "cuti daftar"          -> skor sedang
    //   C: "sks ipk"             -> skor 0 (tidak ada term bersama)
    final chunks = [
      chunkUji('A', 'daftar ulang daftar'),
      chunkUji('B', 'cuti daftar'),
      chunkUji('C', 'sks ipk'),
    ];
    final token = [
      ['daftar', 'ulang', 'daftar'],
      ['cuti', 'daftar'],
      ['sks', 'ipk'],
    ];
    final indeks = bangunIndeks(
      chunks: chunks,
      token: token,
      skemaTf: SkemaTf.logNormalized,
      idfSmoothing: false,
      stemming: false,
    );
    final pp = Preprocessor(
      stopwords: <String>{},
      sinonim: <String, String>{},
      gunakanStemming: false,
    );
    final mesin = MesinPencarian(indeks: indeks, preprocessor: pp);

    test('dokumen paling mirip berada di urutan teratas', () {
      final hasil = mesin.cari('daftar ulang');

      expect(hasil.map((h) => h.chunk.id).toList(), ['A', 'B']);
    });

    test('chunk dengan skor di bawah ambang tidak ditampilkan', () {
      // Skor A sekitar 0.98 dan skor B sekitar 0.12. Dengan ambang 0.5,
      // hanya A yang lolos.
      final hasil = mesin.cari('daftar ulang', ambang: 0.5);

      expect(hasil.map((h) => h.chunk.id).toList(), ['A']);
    });

    test('k membatasi jumlah hasil', () {
      expect(mesin.cari('daftar ulang', k: 1).length, 1);
    });

    test('kueri tanpa term yang dikenal menghasilkan daftar kosong', () {
      expect(mesin.cari('kucing terbang'), isEmpty);
    });

    test('stemming yang tidak sama dengan indeks ditolak', () {
      final ppBerbeda = Preprocessor(
        stopwords: <String>{},
        sinonim: <String, String>{},
        gunakanStemming: true,
      );

      expect(
        () => MesinPencarian(indeks: indeks, preprocessor: ppBerbeda),
        throwsStateError,
      );
    });
  });
}