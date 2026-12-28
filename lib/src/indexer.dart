import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'chunking.dart';
import 'config.dart';

/// Frekuensi setiap term dalam satu daftar token.
///
/// Contoh: ["daftar", "ulang", "daftar"] menghasilkan {daftar: 2, ulang: 1}.
Map<String, int> hitungFrekuensi(List<String> token) {
  final hasil = <String, int>{};
  for (final t in token) {
    hasil[t] = (hasil[t] ?? 0) + 1;
  }
  return hasil;
}

/// Menghitung TF dari jumlah kemunculan [jumlah] (dinotasikan f).
///
/// Skema yang tersedia:
///   raw           : tf = f
///   logNormalized : tf = 1 + log(f) jika f > 0, selain itu 0.
///                   Kata yang muncul 10 kali tidak dihitung 10 kali lebih penting.
///   augmented     : tf = 0.5 + 0.5 * f / fmaks, dengan fmaks adalah frekuensi
///                   term paling sering di dokumen yang sama. Nilainya selalu
///                   di antara 0.5 dan 1 untuk term yang muncul.
double hitungTf(
  int jumlah, {
  int fmaks = 1,
  SkemaTf skema = skemaTfDefault,
}) {
  switch (skema) {
    case SkemaTf.raw:
      return jumlah.toDouble();
    case SkemaTf.logNormalized:
      return jumlah == 0 ? 0 : 1 + log(jumlah);
    case SkemaTf.augmented:
      if (jumlah == 0 || fmaks == 0) return 0;
      return 0.5 + 0.5 * jumlah / fmaks;
  }
}

/// Menghitung IDF dari jumlah dokumen [n] dan jumlah dokumen yang memuat term [df].
///
/// Rumus tanpa smoothing: idf(t) = log(N / df(t)).
/// Rumus dengan smoothing: idf(t) = log(1 + N / df(t)).
/// Term yang ada di semua dokumen mendapat IDF 0 tanpa smoothing.
double hitungIdf(int n, int df, {bool smoothing = idfSmoothingDefault}) {
  final rasio = n / df;
  return log(smoothing ? 1 + rasio : rasio);
}

/// Panjang vektor (norma L2): ||v|| = akar(jumlah v_i^2).
double normaL2(Map<String, double> v) {
  var jumlah = 0.0;
  for (final x in v.values) {
    jumlah += x * x;
  }
  return sqrt(jumlah);
}

/// Normalisasi L2: setiap bobot dibagi dengan ||v||.
///
/// Setelah normalisasi, dot product dua vektor sama dengan cosine similarity:
/// cos(q, d) = (q . d) / (||q|| x ||d||), dan dengan ||q|| = ||d|| = 1
/// nilainya sama dengan q . d.
Map<String, double> normalisasiL2(Map<String, double> v) {
  final panjang = normaL2(v);
  if (panjang == 0) return v;
  return v.map((term, x) => MapEntry(term, x / panjang));
}

/// Vektor TF-IDF ternormalisasi untuk satu dokumen atau kueri.
///
/// Rumus per term: w(t, d) = tf(t, d) x idf(t).
/// Term yang tidak ada di [idf] diabaikan. Term dengan bobot 0 tidak disimpan,
/// sehingga representasinya tetap sparse.
Map<String, double> bobotTfIdf(
  Map<String, int> frekuensi,
  Map<String, double> idf,
  SkemaTf skema,
) {
  final fmaks = frekuensi.values.isEmpty ? 0 : frekuensi.values.reduce(max);
  final bobot = <String, double>{};
  frekuensi.forEach((term, f) {
    final nilaiIdf = idf[term];
    if (nilaiIdf == null) return;
    final w = hitungTf(f, fmaks: fmaks, skema: skema) * nilaiIdf;
    if (w != 0) bobot[term] = w;
  });
  return normalisasiL2(bobot);
}

/// Indeks TF-IDF yang dibangun oleh [bangunIndeks].
class Indeks {
  const Indeks({
    required this.dibuat,
    required this.skemaTf,
    required this.idfSmoothing,
    required this.stemming,
    required this.idf,
    required this.chunks,
    required this.vektor,
  });

  final DateTime dibuat;
  final SkemaTf skemaTf;
  final bool idfSmoothing;
  final bool stemming;

  /// Peta term ke IDF. Kunci-kunci peta ini adalah vocabulary.
  final Map<String, double> idf;

  final List<Chunk> chunks;

  /// Peta id chunk ke vektor TF-IDF ternormalisasi.
  final Map<String, Map<String, double>> vektor;
}

/// Membangun indeks dari daftar chunk dan token masing-masing.
///
/// [token] harus sejajar dengan [chunks]: token[i] adalah hasil preprocessing
/// chunks[i]. Pembangunan dilakukan dalam tiga langkah:
///   1. Hitung df(t): jumlah chunk yang memuat term t.
///   2. Hitung idf(t) dengan rumus yang dipilih.
///   3. Hitung vektor setiap chunk dan normalisasi L2.
Indeks bangunIndeks({
  required List<Chunk> chunks,
  required List<List<String>> token,
  required SkemaTf skemaTf,
  required bool idfSmoothing,
  required bool stemming,
  DateTime? dibuat,
}) {
  if (chunks.length != token.length) {
    throw ArgumentError(
      'jumlah chunk (${chunks.length}) dan token (${token.length}) harus sama',
    );
  }

  final n = chunks.length;
  final frekuensiPerChunk = token.map(hitungFrekuensi).toList();

  final df = <String, int>{};
  for (final f in frekuensiPerChunk) {
    for (final term in f.keys) {
      df[term] = (df[term] ?? 0) + 1;
    }
  }

  final idf = <String, double>{
    for (final e in df.entries)
      e.key: hitungIdf(n, e.value, smoothing: idfSmoothing),
  };

  final vektor = <String, Map<String, double>>{};
  for (var i = 0; i < n; i++) {
    vektor[chunks[i].id] = bobotTfIdf(frekuensiPerChunk[i], idf, skemaTf);
  }

  return Indeks(
    dibuat: dibuat ?? DateTime.now(),
    skemaTf: skemaTf,
    idfSmoothing: idfSmoothing,
    stemming: stemming,
    idf: idf,
    chunks: chunks,
    vektor: vektor,
  );
}

/// Mengubah indeks menjadi peta JSON sesuai format yang sudah dirancang di tahap 1.
Map<String, dynamic> indeksKeJson(Indeks indeks) {
  final vocabulary = indeks.idf.keys.toList()..sort();
  return {
    'dibuat': indeks.dibuat.toIso8601String(),
    'skema_tf': indeks.skemaTf.name,
    'idf_smoothing': indeks.idfSmoothing,
    'stemming': indeks.stemming,
    'n_chunk': indeks.chunks.length,
    'vocabulary': vocabulary,
    'idf': indeks.idf,
    'chunks': indeks.chunks.map((c) => c.toJson()).toList(),
    'vektor': indeks.vektor,
  };
}

/// Menyimpan indeks ke file JSON. Folder tujuan dibuat jika belum ada.
Future<void> simpanIndeks(Indeks indeks, String path) async {
  final file = File(path);
  await file.parent.create(recursive: true);
  final encoder = JsonEncoder.withIndent('  ');
  await file.writeAsString(encoder.convert(indeksKeJson(indeks)));
}

/// Membaca chunk dari peta JSON hasil [Chunk.toJson].
Chunk chunkDariJson(Map<String, dynamic> j) {
  final tgl = j['berlaku_sampai'] as String?;
  return Chunk(
    id: j['id'] as String,
    judul: j['judul'] as String,
    sumber: j['sumber'] as String,
    bagian: j['bagian'] as String,
    berlakuSampai: tgl == null ? null : DateTime.parse(tgl),
    jumlahKata: j['jumlah_kata'] as int,
    teks: j['teks'] as String,
  );
}

/// Membaca indeks dari file JSON.
///
/// Melempar [StateError] jika file belum ada, dengan pesan yang menjelaskan
/// langkah berikutnya.
Future<Indeks> muatIndeks(String path) async {
  final file = File(path);
  if (!await file.exists()) {
    throw StateError(
      'file indeks tidak ditemukan: $path. '
      'Jalankan "dart run bin/reindex.dart" terlebih dahulu.',
    );
  }

  final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;

  final chunks = (json['chunks'] as List<dynamic>)
      .map((c) => chunkDariJson(c as Map<String, dynamic>))
      .toList();

  final idf = (json['idf'] as Map<String, dynamic>)
      .map((term, nilai) => MapEntry(term, (nilai as num).toDouble()));

  final vektor = (json['vektor'] as Map<String, dynamic>).map(
    (id, bobot) => MapEntry(
      id,
      (bobot as Map<String, dynamic>)
          .map((term, w) => MapEntry(term, (w as num).toDouble())),
    ),
  );

  return Indeks(
    dibuat: DateTime.parse(json['dibuat'] as String),
    skemaTf: SkemaTf.values.byName(json['skema_tf'] as String),
    idfSmoothing: json['idf_smoothing'] as bool,
    stemming: json['stemming'] as bool,
    idf: idf,
    chunks: chunks,
    vektor: vektor,
  );
}