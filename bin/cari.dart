import 'dart:io';

import 'package:akademik_bot/src/config.dart';
import 'package:akademik_bot/src/indexer.dart';
import 'package:akademik_bot/src/preprocessing.dart';
import 'package:akademik_bot/src/retrieval.dart';

/// Uji pencarian dari terminal, tanpa perlu Telegram.
///
/// Cara pakai: dart run bin/cari.dart "bagaimana cara daftar ulang"
Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stdout.writeln('Cara pakai: dart run bin/cari.dart "pertanyaan Anda"');
    exitCode = 64;
    return;
  }

  final kueri = args.join(' ');
  final indeks = await muatIndeks(pathIndeks);
  final pp = Preprocessor(
    stopwords: await muatStopwords(pathStopwords),
    sinonim: await muatSinonim(pathSinonim),
    gunakanStemming: indeks.stemming,
  );
  final mesin = MesinPencarian(indeks: indeks, preprocessor: pp);
  final hasil = mesin.cari(kueri);

  stdout.writeln('Kueri : $kueri');
  stdout.writeln('Token : ${pp.proses(kueri).join(' ')}');

  if (hasil.isEmpty) {
    stdout.writeln(
      'Hasil : tidak ada yang relevan (skor tidak melebihi $ambangSkor).',
    );
    return;
  }

  for (var i = 0; i < hasil.length; i++) {
    final h = hasil[i];
    final teks = h.chunk.teks.replaceAll('\n', ' ');
    final pratinjau = teks.length > 120 ? '${teks.substring(0, 120)}...' : teks;

    stdout.writeln('');
    stdout.writeln('[${i + 1}] skor ${h.skor.toStringAsFixed(4)}');
    stdout.writeln('    sumber : ${h.chunk.sumber}');
    stdout.writeln('    bagian : ${h.chunk.bagian}');
    stdout.writeln('    teks   : $pratinjau');
  }
}