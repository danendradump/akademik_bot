import 'package:akademik_bot/src/telegram_client.dart';
import 'package:test/test.dart';

void main() {
  group('parsePesanMasuk', () {
    test('pesan teks dibaca lengkap: updateId, chatId, userId, dan teks', () {
      final p = parsePesanMasuk({
        'update_id': 10,
        'message': {
          'message_id': 1,
          'from': {'id': 42},
          'chat': {'id': 99},
          'text': 'halo',
        },
      });

      expect(p, isNotNull);
      expect(p!.updateId, 10);
      expect(p.chatId, 99);
      expect(p.userId, 42);
      expect(p.teks, 'halo');
    });

    test('update selain message (misalnya edited_message) diabaikan', () {
      final p = parsePesanMasuk({
        'update_id': 11,
        'edited_message': {
          'chat': {'id': 99},
          'text': 'revisi',
        },
      });

      expect(p, isNull);
    });

    test('pesan tanpa teks, misalnya foto, memiliki teks null', () {
      final p = parsePesanMasuk({
        'update_id': 12,
        'message': {
          'from': {'id': 42},
          'chat': {'id': 99},
          'photo': <dynamic>[],
        },
      });

      expect(p, isNotNull);
      expect(p!.teks, isNull);
      expect(p.chatId, 99);
    });

    test('pesan tanpa from memiliki userId null', () {
      final p = parsePesanMasuk({
        'update_id': 13,
        'message': {
          'chat': {'id': 99},
          'text': 'halo',
        },
      });

      expect(p, isNotNull);
      expect(p!.userId, isNull);
    });
  });
}