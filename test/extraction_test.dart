import 'package:akademik_bot/src/extraction.dart';
import 'package:test/test.dart';

void main() {
  group('parseMetadata', () {
    test('membaca tiga field dari baris pertama', () {
      final m = parseMetadata(
        'judul_dokumen: Pedoman | sumber: data/raw/p.md | berlaku_sampai: 2028-12-31',
      );

      expect(m.judul, 'Pedoman');
      expect(m.sumber, 'data/raw/p.md');
      expect(m.berlakuSampai, DateTime(2028, 12, 31));
    });

    test('berlaku_sampai kosong berarti tanpa batas', () {
      final m = parseMetadata('judul_dokumen: Pedoman | sumber: x | berlaku_sampai: ');

      expect(m.berlakuSampai, isNull);
    });

    test('nilai yang mengandung titik dua tetap utuh', () {
      final m = parseMetadata(
        'judul_dokumen: Info: edisi 2026 | sumber: https://contoh.ac.id/a | berlaku_sampai: ',
      );

      expect(m.judul, 'Info: edisi 2026');
      expect(m.sumber, 'https://contoh.ac.id/a');
    });
  });

  group('periksaFilter', () {
    final sekarang = DateTime(2026, 12, 28);

    test('dokumen yang berlaku_sampai-nya sudah lewat disaring', () {
      final m = MetadataDokumen(
        judul: 'Kalender 2025',
        sumber: 'x',
        berlakuSampai: DateTime(2025, 12, 31),
      );

      expect(periksaFilter(m, sekarang).lolos, isFalse);
    });

    test('dokumen yang berlaku sampai hari ini tetap lolos', () {
      final m = MetadataDokumen(
        judul: 'Kalender',
        sumber: 'x',
        berlakuSampai: DateTime(2026, 12, 28),
      );

      expect(periksaFilter(m, sekarang).lolos, isTrue);
    });

    test('pengumuman tanpa berlaku_sampai dianggap sudah lama', () {
      const m = MetadataDokumen(
        judul: 'Pengumuman Libur',
        sumber: 'x',
        berlakuSampai: null,
      );
      final hasil = periksaFilter(m, sekarang);

      expect(hasil.lolos, isFalse);
      expect(hasil.alasan, contains('pengumuman'));
    });
  });

  group('parseDokumen', () {
    test('setiap heading ## memulai bagian baru', () {
      const isi = 'judul_dokumen: Uji | sumber: uji | berlaku_sampai: \n'
          'pembuka\n'
          '## Bagian A\n'
          'isi a\n'
          '## Bagian B\n'
          'isi b';

      final dok = parseDokumen(isi, berkas: 'uji.md');

      expect(
        dok.bagian.map((b) => b.heading).toList(),
        ['Uji', 'Bagian A', 'Bagian B'],
      );
      expect(dok.bagian[1].isi, 'isi a');
    });
  });

  group('RobotsTxt', () {
    test('path yang dilarang ditolak, path lain diizinkan', () {
      final robots = RobotsTxt.parse('User-agent: *\nDisallow: /admin/\n');

      expect(robots.bolehDiambil('/admin/login'), isFalse);
      expect(robots.bolehDiambil('/akademik/kalender'), isTrue);
    });

    test('aturan untuk bot lain tidak berlaku untuk kita', () {
      final robots = RobotsTxt.parse('User-agent: BotLain\nDisallow: /\n');

      expect(robots.bolehDiambil('/akademik'), isTrue);
    });
  });
}