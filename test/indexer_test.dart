import 'dart:math';

import 'package:akademik_bot/src/chunking.dart';
import 'package:akademik_bot/src/config.dart';
import 'package:akademik_bot/src/indexer.dart';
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
  group('TF', () {
    test('raw: tf sama dengan frekuensi', () {
      expect(hitungTf(3, skema: SkemaTf.raw), closeTo(3, 1e-9));
    });

    test('log-normalized: tf = 1 + log(f)', () {
      expect(hitungTf(1, skema: SkemaTf.logNormalized), closeTo(1, 1e-9));
      expect(hitungTf(2, skema: SkemaTf.logNormalized), closeTo(1 + log(2), 1e-9));
      expect(hitungTf(0, skema: SkemaTf.logNormalized), closeTo(0, 1e-9));
    });

    test('augmented: tf = 0.5 + 0.5 x f / fmaks', () {
      // f = 2 dan fmaks = 4: 0.5 + 0.5 x 2 / 4 = 0.75
      expect(
        hitungTf(2, fmaks: 4, skema: SkemaTf.augmented),
        closeTo(0.75, 1e-9),
      );
    });
  });

  group('IDF', () {
    test('tanpa smoothing: log(N / df)', () {
      // N = 3 dan df = 2: ln(3 / 2)
      expect(hitungIdf(3, 2), closeTo(log(1.5), 1e-9));
    });

    test('dengan smoothing: log(1 + N / df)', () {
      // N = 3 dan df = 1: ln(1 + 3) = ln 4
      expect(hitungIdf(3, 1, smoothing: true), closeTo(log(4), 1e-9));
    });

    test('term yang ada di semua dokumen mendapat IDF 0', () {
      expect(hitungIdf(3, 3), closeTo(0, 1e-9));
    });
  });

  group('normalisasi L2', () {
    test('vektor (3, 4) menjadi (0.6, 0.8)', () {
      final v = normalisasiL2({'a': 3.0, 'b': 4.0});

      expect(v['a'], closeTo(0.6, 1e-9));
      expect(v['b'], closeTo(0.8, 1e-9));
    });
  });

  group('bangunIndeks', () {
    // Korpus kecil yang bisa dihitung tangan (tanpa stemming dan stopword):
    //   D1: "daftar ulang daftar" -> daftar: 2, ulang: 1
    //   D2: "cuti daftar"         -> cuti: 1, daftar: 1
    //   D3: "sks ipk"            -> sks: 1, ipk: 1
    // N = 3. df: daftar = 2, ulang = 1, cuti = 1, sks = 1, ipk = 1.
    final chunks = [
      chunkUji('D1', 'daftar ulang daftar'),
      chunkUji('D2', 'cuti daftar'),
      chunkUji('D3', 'sks ipk'),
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
      dibuat: DateTime(2026, 12, 28),
    );

    test('IDF sesuai rumus log(N / df)', () {
      expect(indeks.idf['daftar'], closeTo(log(3 / 2), 1e-9));
      expect(indeks.idf['ulang'], closeTo(log(3), 1e-9));
    });

    test('sks dan ipk di D3 mendapat bobot sama', () {
      // Keduanya memiliki tf = 1 dan idf = ln 3. Setelah normalisasi
      // masing-masing bernilai 1 / akar(2).
      final v = indeks.vektor['D3']!;

      expect(v['sks'], closeTo(1 / sqrt(2), 1e-9));
      expect(v['ipk'], closeTo(1 / sqrt(2), 1e-9));
    });

    test('setiap vektor ternormalisasi memiliki panjang 1', () {
      for (final c in chunks) {
        expect(normaL2(indeks.vektor[c.id]!), closeTo(1, 1e-9));
      }
    });

    test('term yang ada di semua dokumen tidak masuk vektor', () {
      // "daftar" ada di kedua dokumen, jadi idf-nya 0 dan bobotnya tidak disimpan.
      final idx = bangunIndeks(
        chunks: [chunkUji('A', 'daftar satu'), chunkUji('B', 'daftar dua')],
        token: [
          ['daftar', 'satu'],
          ['daftar', 'dua'],
        ],
        skemaTf: SkemaTf.logNormalized,
        idfSmoothing: false,
        stemming: false,
      );

      expect(idx.vektor['A']!.containsKey('daftar'), isFalse);
      expect(idx.vektor['A']!.containsKey('satu'), isTrue);
    });

    test('jumlah chunk dan token harus sama', () {
      expect(
        () => bangunIndeks(
          chunks: [chunkUji('A', 'x')],
          token: const [],
          skemaTf: SkemaTf.logNormalized,
          idfSmoothing: false,
          stemming: false,
        ),
        throwsArgumentError,
      );
    });
  });
}