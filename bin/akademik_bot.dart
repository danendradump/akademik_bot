import 'package:akademik_bot/src/bot.dart';
import 'package:akademik_bot/src/catatan.dart';
import 'package:akademik_bot/src/retrieval.dart';
import 'package:akademik_bot/src/telegram_client.dart';
import 'package:dotenv/dotenv.dart';

/// Menjalankan bot Telegram dengan long polling.
///
/// Cara pakai: dart run bin/akademik_bot.dart
/// Token dibaca dari TELEGRAM_BOT_TOKEN di file .env. Token tidak pernah dicetak.
Future<void> main() async {
  final catatan = Catatan();

  final env = DotEnv(includePlatformEnvironment: true);
  try {
    env.load();
  } catch (e) {
    catatan.galat('file .env tidak bisa dibaca: $e');
  }

  final token = env['TELEGRAM_BOT_TOKEN'];
  if (token == null || token.isEmpty) {
    catatan.galat('TELEGRAM_BOT_TOKEN belum diisi di file .env');
    return;
  }

  // Bot tetap berjalan meskipun indeks belum ada. Admin bisa menjalankan /reindex.
  MesinPencarian? mesin;
  try {
    mesin = await muatMesin();
    catatan.info('indeks dimuat: ${mesin.indeks.chunks.length} chunk');
  } catch (e) {
    catatan.galat('indeks belum bisa dimuat: $e');
  }

  final klien = TelegramClient(token: token);
  final bot = Bot(klien: klien, catatan: catatan, mesin: mesin);
  catatan.info('bot berjalan. Tekan Ctrl+C untuk berhenti.');

  int? offset;
  while (true) {
    try {
      final updates = await klien.getUpdates(offset: offset);
      for (final update in updates) {
        // Offset dimajukan sebelum update diproses, supaya update yang
        // gagal tidak diambil ulang tanpa henti.
        offset = (update['update_id'] as int) + 1;
        await bot.tangani(update);
      }
    } catch (e) {
      catatan.galat('polling gagal, mencoba lagi dalam 5 detik: $e');
      await Future<void>.delayed(const Duration(seconds: 5));
    }
  }
}