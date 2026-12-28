import 'dart:io';

import 'package:akademik_bot/src/chunking.dart';
import 'package:akademik_bot/src/extraction.dart';

/// Alat bantu untuk melihat hasil ekstraksi dan chunking satu dokumen.
///
/// Cara pakai:
///   dart run bin/cek_chunk.dart
///   dart run bin/cek_chunk.dart data/raw/nama_berkas.md
Future<void> main(List<String> args) async {
  final berkas = args.isNotEmpty ? args.first : 'data/raw/pedoman_contoh.md';
  final dokumen = await bacaDokumen(berkas);
  final m = dokumen.metadata;

  final filter = periksaFilter(m, DateTime.now());
  final tgl = m.berlakuSampai;
  final berlaku = tgl == null ? '-' : formatTanggal(tgl);

  stdout.writeln('Dokumen : ${m.judul}');
  stdout.writeln('Sumber  : ${m.sumber}');
  stdout.writeln('Berlaku : $berlaku');

  if (!filter.lolos) {
    stdout.writeln('Status  : DISARING (${filter.alasan})');
    return;
  }
  stdout.writeln('Status  : lolos filter');

  final chunks = pecahDokumen(dokumen);
  stdout.writeln('Jumlah chunk: ${chunks.length}');

  for (var i = 0; i < chunks.length; i++) {
    final c = chunks[i];
    stdout.writeln('');
    stdout.writeln('[chunk ${i + 1}]');
    stdout.writeln('  id          : ${c.id}');
    stdout.writeln('  bagian      : ${c.bagian}');
    stdout.writeln('  jumlah_kata : ${c.jumlahKata}');
    stdout.writeln('  teks        : ${pratinjau(c.teks)}');
  }
}

/// Potongan teks satu baris untuk ditampilkan di terminal.
String pratinjau(String teks) {
  final satuBaris = teks.replaceAll('\n', ' ');
  return satuBaris.length > 120
      ? '${satuBaris.substring(0, 120)}...'
      : satuBaris;
}