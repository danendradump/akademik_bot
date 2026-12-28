import 'package:akademik_bot/src/bot.dart';
import 'package:akademik_bot/src/chunking.dart';
import 'package:akademik_bot/src/config.dart';
import 'package:akademik_bot/src/indexer.dart';
import 'package:akademik_bot/src/retrieval.dart';
import 'package:test/test.dart';

/// Chunk uji dengan metadata tetap.
Chunk chunkUji({
  String id = 'uji-001',
  String judul = 'Contoh Pedoman',
  String sumber = 'data/raw/contoh.md',
  String bagian = 'Registrasi',
  String teks = 'teks uji',
}) =>
    Chunk(
      id: id,
      judul: judul,
      sumber: sumber,
      bagian: bagian,
      berlakuSampai: DateTime(2028, 12, 31),
      jumlahKata: teks.split(' ').length,
      teks: teks,
    );

void main() {
  group('perintahDari', () {
    test('perintah sederhana dikenali', () {
      expect(perintahDari('/start'), '/start');
    });

    test('akhiran nama bot dan huruf besar diabaikan', () {
      expect(perintahDari('/Help@akademik_bot'), '/help');
    });

    test('argumen setelah perintah diabaikan', () {
      expect(perintahDari('/reindex ulang'), '/reindex');
    });

    test('teks biasa bukan perintah', () {
      expect(perintahDari('cara daftar ulang'), isNull);
    });
  });

  group('potongPesan', () {
    test('teks pendek tidak diubah', () {
      expect(potongPesan('halo dunia'), 'halo dunia');
    });

    test('teks panjang dipotong dan tidak melebihi batas Telegram', () {
      final panjang = 'kata ' * 2000; // 10.000 karakter
      final hasil = potongPesan(panjang);

      expect(hasil.length, lessThanOrEqualTo(maksPanjangPesan));
      expect(hasil, endsWith('(... pesan dipotong)'));
    });
  });

  group('pratinjauTeks', () {
    test('teks panjang dipotong di batas kata dan diberi tanda elipsis', () {
      final panjang = 'kata ' * 300; // 1.500 karakter
      final hasil = pratinjauTeks(panjang);

      expect(hasil.length, lessThanOrEqualTo(panjangPratinjau + 3));
      expect(hasil, endsWith('...'));
    });
  });

  group('formatHasil', () {
    test('setiap hasil memuat bagian, skor, dan sumber, dan tetap muat dalam batas', () {
      final hasil = [
        HasilPencarian(
          chunk: chunkUji(teks: 'isi ' * 2000),
          skor: 0.9123,
        ),
        HasilPencarian(
          chunk: chunkUji(id: 'uji-002', bagian: 'Cuti', teks: 'isi ' * 2000),
          skor: 0.5,
        ),
      ];
      final balasan = formatHasil(hasil);

      expect(balasan, contains('1. Registrasi (skor 0.912)'));
      expect(balasan, contains('Sumber: Contoh Pedoman'));
      expect(potongPesan(balasan).length, lessThanOrEqualTo(maksPanjangPesan));
    });
  });

  group('teksSumber', () {
    test('dua chunk dari sumber yang sama hanya ditampilkan sekali', () {
      final indeks = bangunIndeks(
        chunks: [
          chunkUji(id: 'uji-001', bagian: 'A'),
          chunkUji(id: 'uji-002', bagian: 'B'),
        ],
        token: [
          ['satu'],
          ['dua'],
        ],
        skemaTf: SkemaTf.logNormalized,
        idfSmoothing: false,
        stemming: false,
        dibuat: DateTime(2026, 12, 28),
      );

      final teks = teksSumber(indeks);

      expect(teks.split('Contoh Pedoman').length - 1, 1);
      expect(teks, contains('Indeks terakhir dibuat: 2026-12-28'));
    });
  });
}