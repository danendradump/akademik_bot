import 'dart:io';

import 'chunking.dart';
import 'config.dart';
import 'extraction.dart';
import 'indexer.dart';
import 'preprocessing.dart';

/// Ringkasan indeks yang berhasil dibangun.
class HasilReindex {
  const HasilReindex({required this.jumlahChunk, required this.jumlahTerm});

  final int jumlahChunk;
  final int jumlahTerm;
}

/// Membangun ulang indeks dari data/raw, dan dari halaman web jika daftarUrlScrape diisi.
Future<HasilReindex> jalankanReindex({
  void Function(String pesan)? catat,
}) async {
  final logBaris = <String>[];
  void tulis(String pesan) {
    logBaris.add('[${DateTime.now().toIso8601String()}] $pesan');
    catat?.call(pesan);
  }

  tulis('Mulai reindex');

  final pp = Preprocessor(
    stopwords: await muatStopwords(pathStopwords),
    sinonim: await muatSinonim(pathSinonim),
    gunakanStemming: gunakanStemmingDefault,
  );

  final dokumen = await bacaFolderRaw(folderRaw, catat: tulis);
  if (daftarUrlScrape.isNotEmpty) {
    final web = await scrapeSitus(
      daftarUrlScrape.map(Uri.parse).toList(),
      catat: tulis,
      maksKedalaman: maksKedalamanCrawl,
      maksHalaman: maksHalamanCrawl,
      jeda: jedaCrawl,
    );
    dokumen.addAll(web);
  }

  final sekarang = DateTime.now();
  final chunks = <Chunk>[];
  final token = <List<String>>[];

  for (final d in dokumen) {
    final filter = periksaFilter(d.metadata, sekarang);
    if (!filter.lolos) {
      tulis('disaring: ${d.berkas} (${filter.alasan})');
      continue;
    }

    final potongan = pecahDokumen(d);
    for (final c in potongan) {
      chunks.add(c);
      token.add(pp.proses('${c.bagian} ${c.teks}'));
    }
    tulis('diindeks: ${d.berkas} menjadi ${potongan.length} chunk');
  }

  if (chunks.isEmpty) {
    tulis('tidak ada chunk yang bisa diindeks. Indeks tidak dibuat.');
    await _simpanLog(logBaris);
    throw StateError('tidak ada chunk yang bisa diindeks');
  }

  final indeks = bangunIndeks(
    chunks: chunks,
    token: token,
    skemaTf: skemaTfDefault,
    idfSmoothing: idfSmoothingDefault,
    stemming: gunakanStemmingDefault,
  );
  await simpanIndeks(indeks, pathIndeks);
  tulis(
    'Indeks disimpan ke $pathIndeks: ${indeks.chunks.length} chunk, '
    '${indeks.idf.length} term',
  );

  await _simpanLog(logBaris);
  return HasilReindex(
    jumlahChunk: indeks.chunks.length,
    jumlahTerm: indeks.idf.length,
  );
}

Future<void> _simpanLog(List<String> baris) async {
  final file = File(pathLogReindex);
  await file.parent.create(recursive: true);
  await file.writeAsString('${baris.join('\n')}\n');
}