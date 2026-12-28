/// Parameter sistem yang dipakai bersama oleh indexer, retrieval, dan bot.
/// Ubah nilai di file ini, bukan di dalam kode lain.

/// Skema perhitungan TF. Rumus masing-masing ada di indexer.dart.
enum SkemaTf { raw, logNormalized, augmented }

/// Skema TF yang dipakai saat membangun indeks.
const SkemaTf skemaTfDefault = SkemaTf.logNormalized;

/// Jika true, IDF memakai log(1 + N / df). Jika false, log(N / df).
const bool idfSmoothingDefault = false;

/// Apakah stemming dipakai. Nilai ini harus sama untuk reindex dan bot.
/// Jika berbeda, bot menolak berjalan dan meminta reindex ulang.
const bool gunakanStemmingDefault = true;

/// Jumlah hasil teratas yang ditampilkan.
const int topK = 3;

/// Skor cosine minimum agar sebuah chunk dianggap relevan (skor harus lebih besar).
const double ambangSkor = 0.1;

/// ID Telegram admin yang boleh menjalankan /reindex dan /chunks.
/// Ganti dengan user ID Telegram admin Anda.
const List<int> adminIds = <int>[];

/// Lokasi folder dan file.
const String folderRaw = 'data/raw';
const String pathStopwords = 'data/stopwords.txt';
const String pathSinonim = 'data/synonyms.json';
const String pathIndeks = 'data/index/index.json';
const String pathLogReindex = 'data/processed/log_reindex.txt';

/// Halaman web yang di-scrape saat reindex.
/// Diambil hanya jika lolos aturan robots.txt.
const List<String> daftarUrlScrape = <String>[
  'https://amikompurwokerto.ac.id/',
  'https://amikompurwokerto.ac.id/arsip/berita',
  'https://amikompurwokerto.ac.id/arsip/info_kampus',
  'https://amikompurwokerto.ac.id/arsip/info_karir',
  'https://amikompurwokerto.ac.id/profil/fasilitas',
];

/// Batas crawling internal untuk domain yang sama.
const int maksKedalamanCrawl = 2;
const int maksHalamanCrawl = 30;
const Duration jedaCrawl = Duration(milliseconds: 1000);

/// Lokasi log bot (berjalan terus). Log reindex dipisah di pathLogReindex.
const String pathLogBot = 'data/processed/log_bot.txt';

/// Batas panjang satu pesan Telegram. Batas resmi API adalah 4096 karakter.
const int maksPanjangPesan = 4096;

/// Batas panjang pertanyaan dari pengguna. Pertanyaan lebih panjang ditolak.
const int maksPanjangKueri = 500;

/// Panjang pratinjau teks setiap chunk dalam balasan.
const int panjangPratinjau = 600;

/// Website resmi yang disarankan saat informasi tidak ditemukan.
const String websiteResmi = 'https://amikompurwokerto.ac.id/';
