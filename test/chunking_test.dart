import 'package:akademik_bot/src/chunking.dart';
import 'package:akademik_bot/src/extraction.dart';
import 'package:test/test.dart';

/// Membuat dokumen uji dengan berkas dan metadata tetap.
DokumenSumber dokumenUji(List<Bagian> bagian) => DokumenSumber(
      berkas: 'data/raw/uji.md',
      metadata: const MetadataDokumen(
        judul: 'Uji',
        sumber: 'uji',
        berlakuSampai: null,
      ),
      bagian: bagian,
    );

void main() {
  group('pecahDokumen', () {
    test('bagian pendek menjadi satu chunk', () {
      // Hitung manual: "satu dua tiga" (3 kata) + "empat lima" (2 kata) = 5 kata.
      // Di bawah batas 300, jadi hanya satu chunk.
      final chunks = pecahDokumen(dokumenUji([
        const Bagian(heading: 'A', isi: 'satu dua tiga\n\nempat lima'),
      ]));

      expect(chunks.length, 1);
      expect(chunks.first.jumlahKata, 5);
      expect(chunks.first.id, 'uji-001');
      expect(chunks.first.bagian, 'A');
    });

    test('paragraf dipisah saat total kata melebihi batas', () {
      // Batas 4 kata: "satu dua tiga" (3) + "empat lima" (2) = 5 > 4, jadi dipisah.
      final chunks = pecahDokumen(
        dokumenUji([
          const Bagian(heading: 'A', isi: 'satu dua tiga\n\nempat lima'),
        ]),
        maks: 4,
      );

      expect(chunks.map((c) => c.teks).toList(), [
        'satu dua tiga',
        'empat lima',
      ]);
      expect(chunks.map((c) => c.id).toList(), ['uji-001', 'uji-002']);
    });

    test('paragraf yang lebih panjang dari batas dipotong per kata', () {
      // "a b c d e f g" = 7 kata, batas 3: "a b c", "d e f", "g".
      final chunks = pecahDokumen(
        dokumenUji([
          const Bagian(heading: 'A', isi: 'a b c d e f g'),
        ]),
        maks: 3,
      );

      expect(chunks.map((c) => c.teks).toList(), ['a b c', 'd e f', 'g']);
    });

    test('chunk tidak melintasi heading', () {
      final chunks = pecahDokumen(dokumenUji([
        const Bagian(heading: 'A', isi: 'satu dua'),
        const Bagian(heading: 'B', isi: 'tiga empat'),
      ]));

      expect(chunks.map((c) => c.bagian).toList(), ['A', 'B']);
    });
  });

  group('buatSlug', () {
    test('nama berkas menjadi slug huruf kecil dengan tanda hubung', () {
      expect(buatSlug('data/raw/Pedoman Contoh.md'), 'pedoman-contoh');
    });
  });
}