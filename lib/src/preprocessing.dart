import 'dart:convert';
import 'dart:io';

import 'stemmer.dart';

/// Membersihkan teks: huruf kecil (case folding), karakter non-alfanumerik
/// diganti spasi, lalu spasi berlebih dirapikan.
///
/// Contoh: "IPK (Indeks) -- 3,5!" menjadi "ipk indeks 3 5".
String bersihkanTeks(String teks) {
  return teks
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// Mengganti setiap varian istilah dengan bentuk bakunya.
///
/// Varian yang lebih panjang diproses lebih dulu, supaya frasa panjang seperti
/// "indeks prestasi kumulatif" tidak terpotong oleh varian yang lebih pendek.
/// Penggantian hanya terjadi pada batas kata (\b), sehingga "herreg" tidak
/// mengubah "herregistrasi".
///
/// [sinonim] berisi pasangan varian -> bentuk baku, misalnya
/// "herreg" -> "herregistrasi".
String terapkanSinonim(String teks, Map<String, String> sinonim) {
  final varianUrut = sinonim.keys.toList()
    ..sort((a, b) => b.length.compareTo(a.length));

  var hasil = teks;
  for (final varian in varianUrut) {
    final pola = RegExp(r'\b' + RegExp.escape(varian) + r'\b');
    hasil = hasil.replaceAll(pola, sinonim[varian]!);
  }
  return hasil;
}

/// Memecah teks menjadi daftar token berdasarkan spasi.
///
/// Token kosong dibuang. Contoh: "a  b " menjadi ["a", "b"].
List<String> tokenisasi(String teks) {
  return teks.split(' ').where((t) => t.isNotEmpty).toList();
}

/// Membuang token yang ada di [stopwords].
///
/// Contoh: ["yang", "mahasiswa"] dengan stopword {"yang"} menjadi ["mahasiswa"].
List<String> hapusStopword(List<String> token, Set<String> stopwords) {
  return token.where((t) => !stopwords.contains(t)).toList();
}

/// Mengubah isi `synonyms.json` menjadi peta varian -> bentuk baku.
///
/// Format masukan: {"herregistrasi": ["herreg", "daftar ulang"]}.
/// Varian dibuat huruf kecil agar cocok dengan teks yang sudah dibersihkan.
Map<String, String> bacaSinonim(Map<String, dynamic> isi) {
  final hasil = <String, String>{};
  isi.forEach((istilahBaku, daftarVarian) {
    for (final varian in (daftarVarian as List<dynamic>).cast<String>()) {
      hasil[varian.toLowerCase().trim()] = istilahBaku;
    }
  });
  return hasil;
}

/// Membaca daftar stopword dari file teks: satu kata per baris.
///
/// Baris kosong dan baris yang diawali '#' diabaikan.
Future<Set<String>> muatStopwords(String path) async {
  final baris = await File(path).readAsLines();
  return baris
      .map((b) => b.trim().toLowerCase())
      .where((b) => b.isNotEmpty && !b.startsWith('#'))
      .toSet();
}

/// Membaca kamus sinonim dari file JSON.
Future<Map<String, String>> muatSinonim(String path) async {
  final isi = await File(path).readAsString();
  return bacaSinonim(jsonDecode(isi) as Map<String, dynamic>);
}

/// Pipeline preprocessing. Dipakai sama persis untuk dokumen dan kueri.
///
/// Urutan langkah:
///   1. bersihkanTeks       : huruf kecil, buang tanda baca
///   2. terapkanSinonim     : "herreg" menjadi "herregistrasi"
///   3. tokenisasi          : pecah menjadi kata
///   4. hapusStopword       : buang kata umum
///   5. stem (opsional)     : ambil bentuk dasar
///
/// [gunakanStemming] dimatikan untuk eksperimen evaluasi (TF tanpa stemming).
class Preprocessor {
  Preprocessor({
    required this.stopwords,
    required this.sinonim,
    this.gunakanStemming = true,
    StemmerIndonesia? stemmer,
  }) : _stemmer = stemmer ?? const StemmerIndonesia();

  final Set<String> stopwords;
  final Map<String, String> sinonim;
  final bool gunakanStemming;
  final StemmerIndonesia _stemmer;

  /// Mengubah [teks] menjadi daftar token yang siap dihitung.
  List<String> proses(String teks) {
    final bersih = bersihkanTeks(teks);
    final baku = terapkanSinonim(bersih, sinonim);
    final token = hapusStopword(tokenisasi(baku), stopwords);
    if (!gunakanStemming) return token;
    return token.map(_stemmer.stem).toList();
  }
}