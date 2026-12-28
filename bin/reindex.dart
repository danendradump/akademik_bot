import 'dart:io';

import 'package:akademik_bot/src/reindex.dart';

/// Membangun ulang indeks dari terminal.
///
/// Cara pakai: dart run bin/reindex.dart
Future<void> main() async {
  try {
    final hasil = await jalankanReindex(
      catat: (pesan) => stdout.writeln(pesan),
    );
    stdout.writeln(
      'Selesai: ${hasil.jumlahChunk} chunk, ${hasil.jumlahTerm} term.',
    );
  } on StateError catch (e) {
    stderr.writeln('Gagal: ${e.message}');
    exitCode = 1;
  }
}