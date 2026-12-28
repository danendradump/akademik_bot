import 'extraction.dart';

/// Batas kata per chunk. Acuannya sekitar 100 sampai 300 kata.
/// Chunk terakhir dalam satu bagian boleh lebih pendek.
const int maksKata = 300;

/// Potongan dokumen yang akan diindeks dan ditampilkan sebagai jawaban.
class Chunk {
  const Chunk({
    required this.id,
    required this.judul,
    required this.sumber,
    required this.bagian,
    required this.berlakuSampai,
    required this.jumlahKata,
    required this.teks,
  });

  final String id;
  final String judul;
  final String sumber;
  final String bagian;
  final DateTime? berlakuSampai;
  final int jumlahKata;
  final String teks;

  /// Bentuk JSON sesuai format index.json pada tahap 4.
  Map<String, dynamic> toJson() {
    final tgl = berlakuSampai;
    return {
      'id': id,
      'judul': judul,
      'sumber': sumber,
      'bagian': bagian,
      'berlaku_sampai': tgl == null ? null : formatTanggal(tgl),
      'jumlah_kata': jumlahKata,
      'teks': teks,
    };
  }
}

/// Menghitung jumlah kata.
///
/// Rumus: jumlah token hasil pemisahan pada spasi, dengan token kosong dibuang.
int hitungKata(String teks) =>
    teks.split(RegExp(r'\s+')).where((k) => k.isNotEmpty).length;

/// Memecah teks menjadi paragraf. Paragraf dipisahkan oleh baris kosong.
List<String> pecahParagraf(String isi) => isi
    .split(RegExp(r'\n\s*\n'))
    .map((p) => p.trim())
    .where((p) => p.isNotEmpty)
    .toList();

/// Memotong teks menjadi potongan berisi [maks] kata.
///
/// Dipakai untuk paragraf yang sendirinya lebih panjang dari batas.
List<String> pecahPerKata(String teks, int maks) {
  final kata = teks.split(RegExp(r'\s+')).where((k) => k.isNotEmpty).toList();
  final hasil = <String>[];
  for (var i = 0; i < kata.length; i += maks) {
    final akhir = i + maks > kata.length ? kata.length : i + maks;
    hasil.add(kata.sublist(i, akhir).join(' '));
  }
  return hasil;
}

/// Membuat slug dari nama berkas, dipakai sebagai awalan id chunk.
///
/// Contoh: "data/raw/Pedoman Contoh.md" menjadi "pedoman-contoh".
String buatSlug(String berkas) {
  final nama = berkas.split(RegExp(r'[\\/]')).last;
  final titik = nama.lastIndexOf('.');
  final tanpaExt = titik > 0 ? nama.substring(0, titik) : nama;
  return tanpaExt
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
}

/// Memecah satu dokumen menjadi daftar chunk.
///
/// Aturan:
///   1. Chunk tidak melintasi heading. Setiap bagian dipecah sendiri.
///   2. Paragraf digabung selama total kata tidak melebihi [maks].
///   3. Paragraf yang lebih panjang dari [maks] dipotong per [maks] kata.
///
/// Id chunk: slug berkas + nomor urut, misalnya "pedoman-contoh-001".
List<Chunk> pecahDokumen(DokumenSumber dokumen, {int maks = maksKata}) {
  final slug = buatSlug(dokumen.berkas);
  final hasil = <Chunk>[];
  var nomor = 0;

  void tambah(String bagian, String teks) {
    nomor++;
    hasil.add(
      Chunk(
        id: '$slug-${nomor.toString().padLeft(3, '0')}',
        judul: dokumen.metadata.judul,
        sumber: dokumen.metadata.sumber,
        bagian: bagian,
        berlakuSampai: dokumen.metadata.berlakuSampai,
        jumlahKata: hitungKata(teks),
        teks: teks,
      ),
    );
  }

  for (final bagian in dokumen.bagian) {
    final buffer = <String>[];
    var jumlah = 0;

    void kosongkan() {
      if (buffer.isEmpty) return;
      tambah(bagian.heading, buffer.join('\n\n'));
      buffer.clear();
      jumlah = 0;
    }

    for (final paragraf in pecahParagraf(bagian.isi)) {
      final kata = hitungKata(paragraf);

      if (kata > maks) {
        kosongkan();
        for (final potongan in pecahPerKata(paragraf, maks)) {
          tambah(bagian.heading, potongan);
        }
        continue;
      }

      if (jumlah + kata > maks) kosongkan();
      buffer.add(paragraf);
      jumlah += kata;
    }
    kosongkan();
  }
  return hasil;
}