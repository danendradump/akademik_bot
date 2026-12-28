import 'chunking.dart';
import 'catatan.dart';
import 'config.dart';
import 'extraction.dart' show formatTanggal;
import 'indexer.dart';
import 'preprocessing.dart';
import 'reindex.dart';
import 'retrieval.dart';
import 'telegram_client.dart';

Future<MesinPencarian> muatMesin() async {
  final indeks = await muatIndeks(pathIndeks);
  final pp = Preprocessor(
    stopwords: await muatStopwords(pathStopwords),
    sinonim: await muatSinonim(pathSinonim),
    gunakanStemming: indeks.stemming,
  );
  return MesinPencarian(indeks: indeks, preprocessor: pp);
}

String? perintahDari(String teks) {
  final bersih = teks.trim();
  if (!bersih.startsWith('/')) return null;
  final kata = bersih.split(RegExp(r'\s+')).first;
  return kata.split('@').first.toLowerCase();
}

String pratinjauTeks(String teks, {int maks = panjangPratinjau}) {
  final bersih = teks.trim();
  if (bersih.length <= maks) return bersih;

  var potong = bersih.lastIndexOf(' ', maks);
  if (potong < maks ~/ 2) potong = maks;
  return '${bersih.substring(0, potong).trimRight()}...';
}

String potongPesan(String teks, {int maks = maksPanjangPesan}) {
  if (teks.length <= maks) return teks;

  const sisipan = '\n\n(... pesan dipotong)';
  final potong = maks - sisipan.length;

  var titik = teks.lastIndexOf('\n', potong);
  if (titik < potong ~/ 2) titik = teks.lastIndexOf(' ', potong);
  if (titik < potong ~/ 2) titik = potong;

  return '${teks.substring(0, titik).trimRight()}$sisipan';
}

bool _terlihatSepertiMenu(String teks) {
  final lower = teks.toLowerCase();
  if (lower.contains('beranda /') || lower.contains('pilih jurnal')) {
    return true;
  }
  final kata = lower.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (kata.length < 7) return true;

  // Deteksi deretan nama prodi/menu yang tidak punya tanda baca kalimat.
  final hasPunct = RegExp(r'[.!?]').hasMatch(teks);
  final jurusanHits = [
    'informatika',
    'sistem informasi',
    'kebidanan',
    'fisioterapi',
    'himne',
    'struktur organisasi',
  ].where((k) => lower.contains(k)).length;
  if (!hasPunct && jurusanHits >= 2) return true;

  return false;
}

List<String> _ekstrakKalimatBersih(String teks, Set<String> sudahAda) {
  final parts = teks
      .replaceAll(RegExp(r'\s+'), ' ')
      .split(RegExp(r'(?<=[.!?])\s+|\n+'));

  final hasil = <String>[];
  for (final raw in parts) {
    final s = raw.trim();
    if (s.length < 35 || _terlihatSepertiMenu(s)) continue;
    final key = s.toLowerCase();
    if (sudahAda.add(key)) {
      hasil.add(s);
    }
  }
  return hasil;
}

int _overlapSkor(String teks, Set<String> kataKueri) {
  if (kataKueri.isEmpty) return 0;
  final kata = teks
      .toLowerCase()
      .split(RegExp(r'[^a-z0-9]+'))
      .where((w) => w.length >= 3)
      .toSet();
  var skor = 0;
  for (final k in kataKueri) {
    if (kata.contains(k)) skor++;
  }
  return skor;
}

String formatHasil(List<HasilPencarian> hasil, {String kueri = ''}) {
  final kataKueri = kueri
      .toLowerCase()
      .split(RegExp(r'[^a-z0-9]+'))
      .where((w) => w.length >= 3)
      .toSet();

  // Urutkan ulang ringan agar chunk yang judul/bagiannya cocok dengan kueri naik.
  final urut = List<HasilPencarian>.from(hasil)..sort((a, b) {
    final bonusA = _overlapSkor('${a.chunk.judul} ${a.chunk.bagian}', kataKueri);
    final bonusB = _overlapSkor('${b.chunk.judul} ${b.chunk.bagian}', kataKueri);
    final totalA = a.skor + bonusA * 0.25;
    final totalB = b.skor + bonusB * 0.25;
    return totalB.compareTo(totalA);
  });

  final sudahAda = <String>{};
  final kalimatTerpilih = <String>[];
  final sumberDipakai = <String>[];

  for (final h in urut) {
    final c = h.chunk;
    final kandidat = _ekstrakKalimatBersih(c.teks, sudahAda);
    if (kandidat.isEmpty) continue;

    kandidat.sort((a, b) =>
        _overlapSkor(b, kataKueri).compareTo(_overlapSkor(a, kataKueri)));

    for (final kal in kandidat.take(2)) {
      kalimatTerpilih.add(kal);
      if (!sumberDipakai.contains(c.judul)) {
        sumberDipakai.add(c.judul);
      }
      if (kalimatTerpilih.length >= 4) break;
    }
    if (kalimatTerpilih.length >= 4) break;
  }

  if (kalimatTerpilih.isEmpty) {
    return 'Maaf, bagian yang terambil dari situs masih berupa menu/navigasi '
        'dan belum memuat paragraf penjelasan yang jelas untuk "$kueri". '
        'Coba tambahkan ringkasan resmi ke folder data/raw atau cek $websiteResmi';
  }

  final buf = StringBuffer();
  buf.writeln(kalimatTerpilih.join(' '));
  buf.writeln();
  buf.write('Sumber: ${sumberDipakai.take(2).join(', ')}.');
  return buf.toString();
}

String teksSumber(Indeks indeks) {
  final unik = <String, Chunk>{};
  for (final c in indeks.chunks) {
    unik.putIfAbsent(c.sumber, () => c);
  }

  final buf = StringBuffer('Dokumen yang diindeks:\n');
  var nomor = 1;
  for (final c in unik.values) {
    buf.write('\n$nomor. ${c.judul}\n');
    if (c.sumber.startsWith('http')) buf.write('   Tautan: ${c.sumber}\n');
    final tgl = c.berlakuSampai;
    if (tgl != null) buf.write('   Berlaku sampai: ${formatTanggal(tgl)}\n');
    nomor++;
  }
  buf.write('\nIndeks terakhir dibuat: ${formatTanggal(indeks.dibuat)}');
  return buf.toString();
}

String teksStart() =>
    'Halo! Saya asisten informasi akademik.\n\n'
    'Ketik pertanyaan Anda dalam bahasa Indonesia, misalnya '
    '"bagaimana cara daftar ulang?". Ketik /help untuk contoh pertanyaan '
    'dan daftar perintah.';

String teksHelp() =>
    'Contoh pertanyaan:\n'
    '- bagaimana cara daftar ulang\n'
    '- apa itu SKS\n'
    '- syarat cuti akademik\n\n'
    'Perintah:\n'
    '/start : sapaan awal\n'
    '/help : bantuan ini\n'
    '/sumber : daftar dokumen yang diindeks\n'
    '/chunks : ringkasan isi chunk yang terindeks (admin)\n\n'
    'Jawaban disusun dari dokumen yang sudah diindeks.';

String teksTidakDitemukan() =>
    'Maaf, saya tidak menemukan informasi yang relevan dengan pertanyaan '
    'Anda di dokumen yang tersedia. Coba gunakan kata kunci lain, atau '
    'hubungi BAAK atau kunjungi $websiteResmi';

String teksGagal() =>
    'Maaf, terjadi kesalahan saat memproses pertanyaan Anda. '
    'Silakan coba lagi beberapa saat lagi.';

class Bot {
  Bot({
    required this.klien,
    required this.catatan,
    this.mesin,
  });

  final TelegramClient klien;
  final Catatan catatan;
  MesinPencarian? mesin;

  Future<void> tangani(Map<String, dynamic> update) async {
    final pesan = parsePesanMasuk(update);
    if (pesan == null) return;

    try {
      await _proses(pesan);
    } catch (e) {
      catatan.galat('gagal memproses pesan dari chat ${pesan.chatId}: $e');
      await _kirimAman(pesan.chatId, teksGagal());
    }
  }

  Future<void> _proses(PesanMasuk p) async {
    final teks = p.teks;
    if (teks == null || teks.trim().isEmpty) {
      await _kirim(p.chatId, 'Mohon kirim pertanyaan dalam bentuk teks.');
      return;
    }

    final perintah = perintahDari(teks);
    if (perintah != null) {
      switch (perintah) {
        case '/start':
          await _kirim(p.chatId, teksStart());
          return;
        case '/help':
          await _kirim(p.chatId, teksHelp());
          return;
        case '/sumber':
          await _sumber(p.chatId);
          return;
        case '/chunks':
          await _chunks(p);
          return;
        case '/reindex':
          await _reindex(p);
          return;
        default:
          await _kirim(
            p.chatId,
            'Perintah $perintah tidak dikenal. Ketik /help untuk daftar perintah.',
          );
          return;
      }
    }

    if (teks.length > maksPanjangKueri) {
      await _kirim(
        p.chatId,
        'Pertanyaan terlalu panjang. Batasi hingga $maksPanjangKueri karakter.',
      );
      return;
    }

    await _aksiAman(p.chatId);

    final m = mesin;
    if (m == null) {
      await _kirim(
        p.chatId,
        'Indeks belum tersedia. Admin perlu menjalankan /reindex.',
      );
      return;
    }

    final hasil = m.cari(teks);
    catatan.info('kueri dari chat ${p.chatId}: ${hasil.length} hasil');
    final balasan = hasil.isEmpty
        ? teksTidakDitemukan()
        : formatHasil(hasil, kueri: teks);
    await _kirim(p.chatId, balasan);
  }

  Future<void> _sumber(int chatId) async {
    final m = mesin;
    if (m == null) {
      await _kirim(chatId, 'Indeks belum tersedia.');
      return;
    }
    await _kirim(chatId, teksSumber(m.indeks));
  }

  Future<void> _chunks(PesanMasuk p) async {
    final userId = p.userId;
    if (userId == null || !adminIds.contains(userId)) {
      await _kirim(p.chatId, 'Perintah ini hanya untuk admin.');
      return;
    }

    final m = mesin;
    if (m == null) {
      await _kirim(p.chatId, 'Indeks belum tersedia.');
      return;
    }

    final daftar = m.indeks.chunks;
    final buf = StringBuffer(
      'Total chunk: ${daftar.length}, total term: ${m.indeks.idf.length}\n',
    );
    final batas = daftar.length > 25 ? 25 : daftar.length;
    for (var i = 0; i < batas; i++) {
      final c = daftar[i];
      buf.write(
        '\n${i + 1}. [${c.id}] ${c.judul} — ${c.bagian} (${c.jumlahKata} kata)\n'
        '   ${pratinjauTeks(c.teks, maks: 120)}\n',
      );
    }
    if (daftar.length > batas) {
      buf.write('\n... dan ${daftar.length - batas} chunk lainnya.');
    }
    await _kirim(p.chatId, buf.toString());
  }

  Future<void> _reindex(PesanMasuk p) async {
    final userId = p.userId;
    if (userId == null || !adminIds.contains(userId)) {
      await _kirim(p.chatId, 'Perintah ini hanya untuk admin.');
      return;
    }

    await _kirim(p.chatId, 'Memulai reindex. Mohon tunggu.');
    try {
      final hasil = await jalankanReindex(catat: catatan.info);
      mesin = await muatMesin();
      await _kirim(
        p.chatId,
        'Reindex selesai: ${hasil.jumlahChunk} chunk, ${hasil.jumlahTerm} term.',
      );
    } catch (e) {
      catatan.galat('reindex gagal: $e');
      await _kirim(p.chatId, 'Reindex gagal. Periksa log untuk detailnya.');
    }
  }

  Future<void> _kirim(int chatId, String teks) async {
    await klien.kirimPesan(chatId, potongPesan(teks));
  }

  Future<void> _kirimAman(int chatId, String teks) async {
    try {
      await _kirim(chatId, teks);
    } catch (e) {
      catatan.galat('gagal mengirim balasan ke chat $chatId: $e');
    }
  }

  Future<void> _aksiAman(int chatId) async {
    try {
      await klien.kirimAksi(chatId);
    } catch (e) {
      catatan.galat('gagal mengirim indikator mengetik: $e');
    }
  }
}