import 'dart:math';

import 'chunking.dart';
import 'config.dart';
import 'indexer.dart';
import 'preprocessing.dart';

/// Satu hasil pencarian: chunk beserta skor cosine-nya.
class HasilPencarian {
  const HasilPencarian({required this.chunk, required this.skor});

  final Chunk chunk;
  final double skor;
}

/// Dot product dua vektor sparse: jumlah dari a_i x b_i untuk term yang sama.
double dotProduct(Map<String, double> a, Map<String, double> b) {
  var jumlah = 0.0;
  a.forEach((term, x) {
    final y = b[term];
    if (y != null) jumlah += x * y;
  });
  return jumlah;
}

/// Cosine similarity: cos(a, b) = (a . b) / (||a|| x ||b||).
///
/// Mengembalikan 0 jika salah satu vektor nol, supaya tidak ada pembagian dengan nol.
double cosineSimilarity(Map<String, double> a, Map<String, double> b) {
  final na = normaL2(a);
  final nb = normaL2(b);
  if (na == 0 || nb == 0) return 0;
  return dotProduct(a, b) / (na * nb);
}

/// Mesin pencarian: mengubah kueri menjadi vektor, lalu mengurutkan chunk.
class MesinPencarian {
  MesinPencarian({required this.indeks, required this.preprocessor}) {
    // Kueri harus diproses dengan cara yang sama seperti dokumen saat indexing.
    if (indeks.stemming != preprocessor.gunakanStemming) {
      throw StateError(
        'pengaturan stemming indeks (${indeks.stemming}) berbeda dengan '
        'preprocessing (${preprocessor.gunakanStemming}). '
        'Jalankan ulang reindex agar sama.',
      );
    }
  }

  final Indeks indeks;
  final Preprocessor preprocessor;

  /// Vektor TF-IDF ternormalisasi untuk [kueri].
  ///
  /// Kueri diproses dengan pipeline yang sama dengan dokumen. Vocabulary dan
  /// IDF diambil dari indeks, jadi term yang tidak dikenal diabaikan.
  Map<String, double> vektorKueri(String kueri) {
    final frekuensi = hitungFrekuensi(preprocessor.proses(kueri));
    return bobotTfIdf(frekuensi, indeks.idf, indeks.skemaTf);
  }

  /// Mencari chunk yang paling mirip dengan [kueri].
  ///
  /// Langkah:
  ///   1. Hitung vektor kueri q.
  ///   2. Untuk setiap chunk d, hitung cos(q, d). Karena q dan d sudah ternormalisasi,
  ///      cukup menghitung dot product.
  ///   3. Buang chunk dengan skor <= [ambang].
  ///   4. Urutkan menurun, lalu ambil [k] teratas.
  List<HasilPencarian> cari(
    String kueri, {
    int k = topK,
    double ambang = ambangSkor,
  }) {
    final q = vektorKueri(kueri);

    final hasil = <HasilPencarian>[];
    for (final c in indeks.chunks) {
      final d = indeks.vektor[c.id];
      if (d == null) continue;
      final skor = dotProduct(q, d);
      if (skor > ambang) {
        hasil.add(HasilPencarian(chunk: c, skor: skor));
      }
    }

    hasil.sort((a, b) => b.skor.compareTo(a.skor));
    return hasil.length > k ? hasil.sublist(0, min(k, hasil.length)) : hasil;
  }
}