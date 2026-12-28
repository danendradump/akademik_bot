import 'dart:convert';
import 'dart:io';

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as htmlparser;
import 'package:http/http.dart' as http;

class MetadataDokumen {
  const MetadataDokumen({
    required this.judul,
    required this.sumber,
    required this.berlakuSampai,
  });

  final String judul;
  final String sumber;
  final DateTime? berlakuSampai;
}

class Bagian {
  const Bagian({required this.heading, required this.isi});

  final String heading;
  final String isi;
}

class DokumenSumber {
  const DokumenSumber({
    required this.berkas,
    required this.metadata,
    required this.bagian,
  });

  final String berkas;
  final MetadataDokumen metadata;
  final List<Bagian> bagian;
}

class HasilFilter {
  const HasilFilter({required this.lolos, this.alasan});

  final bool lolos;
  final String? alasan;
}

String formatTanggal(DateTime t) {
  final tahun = t.year.toString().padLeft(4, '0');
  final bulan = t.month.toString().padLeft(2, '0');
  final hari = t.day.toString().padLeft(2, '0');
  return '$tahun-$bulan-$hari';
}

MetadataDokumen parseMetadata(String baris) {
  final nilai = <String, String>{};
  for (final bagian in baris.split('|')) {
    final idx = bagian.indexOf(':');
    if (idx == -1) continue;
    nilai[bagian.substring(0, idx).trim()] = bagian.substring(idx + 1).trim();
  }

  final judul = nilai['judul_dokumen'] ?? '';
  final sumber = nilai['sumber'] ?? '';
  if (judul.isEmpty) {
    throw FormatException('judul_dokumen kosong di baris pertama: $baris');
  }

  final tanggal = nilai['berlaku_sampai'] ?? '';
  return MetadataDokumen(
    judul: judul,
    sumber: sumber,
    berlakuSampai: tanggal.isEmpty ? null : DateTime.parse(tanggal),
  );
}

DokumenSumber parseDokumen(String isi, {required String berkas}) {
  final bersih = isi.replaceFirst('\uFEFF', '');
  final daftarBaris = const LineSplitter().convert(bersih);
  if (daftarBaris.isEmpty) {
    throw FormatException('berkas kosong: $berkas');
  }

  final metadata = parseMetadata(daftarBaris.first);
  final bagian = <Bagian>[];
  final buffer = <String>[];
  var heading = metadata.judul;

  void simpan() {
    final teks = buffer.join('\n').trim();
    if (teks.isNotEmpty) {
      bagian.add(Bagian(heading: heading, isi: teks));
    }
    buffer.clear();
  }

  for (final b in daftarBaris.skip(1)) {
    if (b.startsWith('## ')) {
      simpan();
      heading = b.substring(3).trim();
    } else {
      buffer.add(b);
    }
  }
  simpan();

  return DokumenSumber(berkas: berkas, metadata: metadata, bagian: bagian);
}

Future<DokumenSumber> bacaDokumen(String berkas) async {
  final isi = await File(berkas).readAsString();
  return parseDokumen(isi, berkas: berkas);
}

Future<List<DokumenSumber>> bacaFolderRaw(
  String folder, {
  void Function(String pesan)? catat,
}) async {
  final dir = Directory(folder);
  if (!await dir.exists()) {
    catat?.call('folder tidak ditemukan: $folder');
    return [];
  }

  final entitas = await dir.list().toList();
  final berkas = entitas
      .whereType<File>()
      .map((f) => f.path)
      .where((p) => p.endsWith('.md') || p.endsWith('.txt'))
      .toList()
    ..sort();

  final hasil = <DokumenSumber>[];
  for (final path in berkas) {
    try {
      hasil.add(await bacaDokumen(path));
    } on FormatException catch (e) {
      catat?.call('dilewati, format salah: $path (${e.message})');
    }
  }
  return hasil;
}

HasilFilter periksaFilter(MetadataDokumen metadata, DateTime sekarang) {
  final hariIni = DateTime(sekarang.year, sekarang.month, sekarang.day);
  final berlaku = metadata.berlakuSampai;
  final judulKecil = metadata.judul.toLowerCase();

  if (berlaku != null && berlaku.isBefore(hariIni)) {
    return HasilFilter(
      lolos: false,
      alasan: 'berlaku_sampai ${formatTanggal(berlaku)} sudah lewat',
    );
  }

  final pengumuman =
      judulKecil.contains('pengumuman') || judulKecil.contains('berita');
  if (pengumuman && berlaku == null) {
    return const HasilFilter(
      lolos: false,
      alasan: 'pengumuman/berita tanpa berlaku_sampai dianggap sudah lama',
    );
  }

  return const HasilFilter(lolos: true);
}

class RobotsTxt {
  RobotsTxt(this.disallow);

  final List<String> disallow;

  factory RobotsTxt.parse(String isi) {
    final larangan = <String>[];
    var grupKita = false;
    var barisSebelumnya = '';

    for (final mentah in const LineSplitter().convert(isi)) {
      final tanpaKomentar = mentah.split('#').first.trim();
      if (tanpaKomentar.isEmpty) continue;

      final idx = tanpaKomentar.indexOf(':');
      if (idx == -1) continue;

      final kunci = tanpaKomentar.substring(0, idx).trim().toLowerCase();
      final nilai = tanpaKomentar.substring(idx + 1).trim();

      if (kunci == 'user-agent') {
        if (barisSebelumnya != 'user-agent') grupKita = false;
        if (nilai == '*') grupKita = true;
      } else if (kunci == 'disallow' && grupKita && nilai.isNotEmpty) {
        larangan.add(nilai);
      }
      barisSebelumnya = kunci;
    }
    return RobotsTxt(larangan);
  }

  bool bolehDiambil(String path) {
    final normalPath = path.isEmpty ? '/' : path;
    return !disallow.any((p) => normalPath.startsWith(p));
  }
}

Future<RobotsTxt?> ambilRobots(
  Uri situs, {
  void Function(String pesan)? catat,
}) async {
  final alamat = Uri(scheme: situs.scheme, host: situs.host, path: '/robots.txt');
  try {
    final respon = await http.get(alamat).timeout(const Duration(seconds: 15));
    if (respon.statusCode == 404) return RobotsTxt(const []);
    if (respon.statusCode != 200) {
      catat?.call('robots.txt status ${respon.statusCode}, scraping dibatalkan');
      return null;
    }
    return RobotsTxt.parse(utf8.decode(respon.bodyBytes, allowMalformed: true));
  } catch (e) {
    catat?.call('robots.txt gagal dibaca, scraping dibatalkan: $e');
    return null;
  }
}

Uri? _normalisasiUrl(Uri url) {
  if (url.scheme != 'http' && url.scheme != 'https') return null;
  final path = url.path.isEmpty ? '/' : url.path;
  return url.replace(path: path, fragment: '');
}

bool _isBerkasNonHtml(Uri url) {
  final p = url.path.toLowerCase();
  return p.endsWith('.pdf') ||
      p.endsWith('.jpg') ||
      p.endsWith('.jpeg') ||
      p.endsWith('.png') ||
      p.endsWith('.gif') ||
      p.endsWith('.webp') ||
      p.endsWith('.zip') ||
      p.endsWith('.rar') ||
      p.endsWith('.doc') ||
      p.endsWith('.docx') ||
      p.endsWith('.xls') ||
      p.endsWith('.xlsx') ||
      p.endsWith('.ppt') ||
      p.endsWith('.pptx');
}

bool _isPathTerlarang(Uri url) {
  final path = url.path.toLowerCase();
  return path.contains('/cdn-cgi/') ||
      path.contains('/wp-json/') ||
      path.contains('/feed/') ||
      path.contains('/xmlrpc.php') ||
      path.contains('/arsip/berita/detail/');
}

bool _diDalamNoise(dom.Element el) {
  dom.Node? curr = el;
  while (curr != null) {
    if (curr is dom.Element) {
      final tag = curr.localName?.toLowerCase() ?? '';
      if (tag == 'header' ||
          tag == 'nav' ||
          tag == 'footer' ||
          tag == 'aside') {
        return true;
      }
      final cls = (curr.className ?? '').toString().toLowerCase();
      final id = (curr.id ?? '').toLowerCase();
      if (cls.contains('menu') ||
          cls.contains('nav') ||
          cls.contains('breadcrumb') ||
          cls.contains('sidebar') ||
          cls.contains('footer') ||
          cls.contains('header') ||
          id.contains('menu') ||
          id.contains('nav') ||
          id.contains('footer') ||
          id.contains('header')) {
        return true;
      }
    }
    curr = curr.parent;
  }
  return false;
}

Future<DokumenSumber?> ambilHalamanWeb(
  Uri url,
  RobotsTxt robots, {
  void Function(String pesan)? catat,
  List<Uri>? tautanDitemukan,
}) async {
  if (_isPathTerlarang(url)) {
    catat?.call('dilewati, path diblokir: $url');
    return null;
  }

  if (!robots.bolehDiambil(url.path)) {
    catat?.call('dilewati, dilarang robots.txt: $url');
    return null;
  }

  try {
    final respon = await http.get(url).timeout(const Duration(seconds: 15));
    if (respon.statusCode != 200) {
      catat?.call('gagal, status ${respon.statusCode}: $url');
      return null;
    }

    final contentType = (respon.headers['content-type'] ?? '').toLowerCase();
    if (contentType.isNotEmpty && !contentType.contains('text/html')) {
      catat?.call('dilewati, bukan HTML ($contentType): $url');
      return null;
    }

    final htmlStr = utf8.decode(respon.bodyBytes, allowMalformed: true);
    final parsed = htmlparser.parse(htmlStr);

    if (tautanDitemukan != null) {
      for (final a in parsed.querySelectorAll('a[href]')) {
        final href = a.attributes['href']?.trim();
        if (href == null ||
            href.isEmpty ||
            href.startsWith('#') ||
            href.startsWith('mailto:') ||
            href.startsWith('tel:') ||
            href.startsWith('javascript:')) {
          continue;
        }
        final resolved = _normalisasiUrl(url.resolve(href));
        if (resolved == null) continue;
        if (resolved.host != url.host) continue;
        if (_isBerkasNonHtml(resolved)) continue;
        if (_isPathTerlarang(resolved)) continue;
        tautanDitemukan.add(resolved);
      }
    }

    for (final el in parsed.querySelectorAll(
      'script, style, noscript, svg, header, nav, footer, aside',
    )) {
      el.remove();
    }

    final root = parsed.querySelector('main') ??
        parsed.querySelector('article') ??
        parsed.body;
    if (root == null) return null;

    final judulTag = parsed.querySelector('title')?.text.trim() ?? '';
    final judul = judulTag.isEmpty ? url.toString() : judulTag;

    final bagian = <Bagian>[];
    final buffer = <String>[];
    var heading = judul;

    void simpan() {
      if (buffer.isEmpty) return;
      bagian.add(Bagian(heading: heading, isi: buffer.join('\n\n')));
      buffer.clear();
    }

    for (final el in root.querySelectorAll('h1, h2, h3, p')) {
      if (_diDalamNoise(el)) continue;

      final teks = el.text.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (teks.isEmpty) continue;

      if (el.localName == 'h2' || el.localName == 'h3') {
        simpan();
        heading = teks;
      } else if (el.localName == 'p' && teks.split(' ').length >= 6) {
        if (teks.toLowerCase().contains('beranda /')) continue;
        buffer.add(teks);
      }
    }
    simpan();

    if (bagian.isEmpty) return null;

    return DokumenSumber(
      berkas: '${url.host}${url.path}',
      metadata: MetadataDokumen(
        judul: judul,
        sumber: url.toString(),
        berlakuSampai: null,
      ),
      bagian: bagian,
    );
  } catch (e) {
    catat?.call('gagal mengambil $url: $e');
    return null;
  }
}

Future<List<DokumenSumber>> scrapeSitus(
  List<Uri> daftarUrl, {
  void Function(String pesan)? catat,
  int maksKedalaman = 2,
  int maksHalaman = 30,
  Duration jeda = const Duration(seconds: 1),
}) async {
  if (daftarUrl.isEmpty) return [];

  final situs = daftarUrl.first;
  final robots = await ambilRobots(situs, catat: catat);
  if (robots == null) return [];

  final hasil = <DokumenSumber>[];
  final antrean = <({Uri uri, int kedalaman})>[];
  final dikunjungi = <String>{};

  for (final raw in daftarUrl) {
    if (raw.host != situs.host) {
      catat?.call('dilewati, beda situs: $raw');
      continue;
    }
    final normal = _normalisasiUrl(raw);
    if (normal != null &&
        !_isPathTerlarang(normal) &&
        dikunjungi.add(normal.toString())) {
      antrean.add((uri: normal, kedalaman: 0));
    }
  }

  while (antrean.isNotEmpty && hasil.length < maksHalaman) {
    final item = antrean.removeAt(0);
    final tautan = <Uri>[];
    final dok = await ambilHalamanWeb(
      item.uri,
      robots,
      catat: catat,
      tautanDitemukan: item.kedalaman < maksKedalaman ? tautan : null,
    );

    if (dok != null) {
      hasil.add(dok);
    }

    if (item.kedalaman < maksKedalaman) {
      for (final link in tautan) {
        if (dikunjungi.length >= maksHalaman * 4) break;
        if (dikunjungi.add(link.toString())) {
          antrean.add((uri: link, kedalaman: item.kedalaman + 1));
        }
      }
    }

    if (jeda > Duration.zero && antrean.isNotEmpty) {
      await Future<void>.delayed(jeda);
    }
  }

  return hasil;
}