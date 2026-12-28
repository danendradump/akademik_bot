import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Galat dari Telegram Bot API atau dari jaringan.
///
/// Pesannya tidak pernah memuat token bot, sehingga aman untuk dicatat.
class TelegramException implements Exception {
  TelegramException(this.pesan);

  final String pesan;

  @override
  String toString() => 'TelegramException: $pesan';
}

/// Satu pesan teks masuk dari pengguna.
class PesanMasuk {
  const PesanMasuk({
    required this.updateId,
    required this.chatId,
    required this.userId,
    required this.teks,
  });

  final int updateId;
  final int chatId;

  /// ID pengirim. Dipakai untuk memeriksa hak admin. Null jika tidak ada.
  final int? userId;

  /// Isi pesan teks. Null jika pesan berupa foto, stiker, atau lainnya.
  final String? teks;
}

/// Membaca satu update dari Telegram menjadi [PesanMasuk].
///
/// Mengembalikan null jika update bukan pesan biasa, misalnya edited_message.
PesanMasuk? parsePesanMasuk(Map<String, dynamic> update) {
  final id = update['update_id'];
  final pesan = update['message'];
  if (id is! int || pesan is! Map<String, dynamic>) return null;

  final chat = pesan['chat'];
  if (chat is! Map<String, dynamic>) return null;

  final from = pesan['from'];
  final teks = pesan['text'];

  return PesanMasuk(
    updateId: id,
    chatId: chat['id'] as int,
    userId: from is Map<String, dynamic> ? from['id'] as int? : null,
    teks: teks is String ? teks : null,
  );
}

/// Klien Bot API. Modul ini tidak tahu apa pun tentang pencarian informasi.
///
/// Semua permintaan memakai http. Pada long polling, getUpdates menahan
/// koneksi sampai ada pesan baru atau 30 detik habis.
class TelegramClient {
  TelegramClient({required String token, http.Client? klien})
      : _token = token,
        _klien = klien ?? http.Client();

  final String _token;
  final http.Client _klien;

  Uri _alamat(String metode, [Map<String, String>? query]) =>
      Uri.https('api.telegram.org', '/bot$_token/$metode', query);

  /// Menyembunyikan token dari teks galat sebelum diteruskan ke pencatat.
  String _sensor(Object e) => e.toString().replaceAll(_token, '<token>');

  /// Memanggil satu metode API dan memastikan respons berisi "ok": true.
  Future<Map<String, dynamic>> _panggil(
    String metode, {
    Map<String, String>? query,
    Map<String, dynamic>? isi,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    try {
      final http.Response respon;
      if (isi == null) {
        respon = await _klien.get(_alamat(metode, query)).timeout(timeout);
      } else {
        respon = await _klien
            .post(
              _alamat(metode),
              headers: {'Content-Type': 'application/json; charset=utf-8'},
              body: jsonEncode(isi),
            )
            .timeout(timeout);
      }

      final json =
          jsonDecode(utf8.decode(respon.bodyBytes)) as Map<String, dynamic>;
      if (json['ok'] != true) {
        final keterangan = json['description'] ?? 'tanpa keterangan';
        throw TelegramException('$metode gagal: $keterangan');
      }
      return json;
    } on TimeoutException {
      throw TelegramException('$metode timeout');
    } on TelegramException {
      rethrow;
    } catch (e) {
      throw TelegramException('$metode error: ${_sensor(e)}');
    }
  }

  /// Mengambil update baru. [offset] = update_id terakhir + 1, supaya
  /// update yang sudah diproses tidak diambil lagi.
  Future<List<Map<String, dynamic>>> getUpdates({int? offset}) async {
    final query = <String, String>{'timeout': '30'};
    if (offset != null) query['offset'] = '$offset';

    final json = await _panggil(
      'getUpdates',
      query: query,
      timeout: const Duration(seconds: 40),
    );
    final daftar = (json['result'] as List<dynamic>?) ?? const <dynamic>[];
    return daftar.map((u) => u as Map<String, dynamic>).toList();
  }

  /// Mengirim pesan teks biasa (tanpa format Markdown, agar tidak perlu escape).
  Future<void> kirimPesan(int chatId, String teks) async {
    await _panggil(
      'sendMessage',
      isi: {'chat_id': chatId, 'text': teks},
    );
  }

  /// Menampilkan indikator "sedang mengetik" di chat.
  Future<void> kirimAksi(int chatId, {String aksi = 'typing'}) async {
    await _panggil(
      'sendChatAction',
      isi: {'chat_id': chatId, 'action': aksi},
      timeout: const Duration(seconds: 10),
    );
  }

  void tutup() => _klien.close();
}