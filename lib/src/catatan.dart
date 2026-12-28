import 'dart:io';

import 'config.dart';

/// Pencatat log sederhana. Setiap baris ditulis ke layar dan ditambahkan
/// ke file log, lengkap dengan waktu dan tingkatnya.
///
/// Catatan: token bot tidak pernah dikirim ke sini. TelegramClient sudah
/// menyembunyikan token sebelum galat diteruskan.
class Catatan {
  Catatan({this.berkas = pathLogBot});

  final String berkas;

  void info(String pesan) => _tulis('INFO ', pesan);

  void galat(String pesan) => _tulis('ERROR', pesan);

  void _tulis(String level, String pesan) {
    final baris = '[${DateTime.now().toIso8601String()}] $level $pesan';
    stdout.writeln(baris);
    try {
      final file = File(berkas);
      file.parent.createSync(recursive: true);
      file.writeAsStringSync('$baris\n', mode: FileMode.append);
    } catch (_) {
      // Jika file log tidak bisa ditulis, pesan tetap tampil di layar.
    }
  }
}