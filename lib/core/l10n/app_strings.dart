import 'package:flutter/material.dart';

/// A small, dependency-free translation layer for the strings Yahya Drive
/// shows most often. English is the source language: any key missing from
/// [indonesian] simply reads as written, so new UI never breaks a locale.
final class AppStrings {
  static const Locale english = Locale('en');
  static const Locale indonesian = Locale('id');

  static const Map<String, String> indonesianStrings = {
    // Navigation
    'Home': 'Beranda',
    'Files': 'Berkas',
    'Photos': 'Foto',
    'Starred': 'Favorit',
    'Recent': 'Terbaru',
    'Albums': 'Album',
    'Available offline': 'Tersedia offline',
    'Folder sync': 'Sinkron folder',
    'Trash': 'Tempat Sampah',
    'Transfers': 'Transfer',
    'Settings': 'Pengaturan',
    'Search': 'Cari',
    'New': 'Buat',
    'Stop': 'Hentikan',

    // Files
    'Name': 'Nama',
    'Kind': 'Jenis',
    'Size': 'Ukuran',
    'Modified': 'Diubah',
    'Folders': 'Folder',
    'Download': 'Unduh',
    'Send': 'Kirim',
    'Move': 'Pindahkan',
    'Star': 'Favorit',
    'Rename': 'Ganti nama',
    'Copy link': 'Salin tautan',
    'Open': 'Buka',
    'Open with': 'Buka dengan',
    'Save to device': 'Simpan ke perangkat',
    'Share': 'Bagikan',
    'Select all': 'Pilih semua',
    'Deselect all': 'Batalkan semua',
    'Select': 'Pilih',
    'Done': 'Selesai',
    'Refresh': 'Muat ulang',
    'Nothing here yet': 'Belum ada apa pun di sini',
    'This folder is empty': 'Folder ini kosong',
    'Upload files': 'Unggah berkas',
    'Upload folder': 'Unggah folder',
    'New folder': 'Folder baru',
    'Paste': 'Tempel',
    'Cancel': 'Batal',
    'Delete': 'Hapus',
    'Delete forever': 'Hapus permanen',
    'Restore': 'Pulihkan',
    'Empty trash': 'Kosongkan tempat sampah',

    // Settings
    'Theme': 'Tema',
    'System': 'Sistem',
    'Light': 'Terang',
    'Dark': 'Gelap',
    'Accent color': 'Warna aksen',
    'Blue': 'Biru',
    'Green': 'Hijau',
    'Purple': 'Ungu',
    'Amber': 'Oranye',
    'Red': 'Merah',
    'True black in dark theme': 'Hitam pekat pada tema gelap',
    'Pure black background, easier on OLED screens':
        'Latar hitam murni, lebih nyaman di layar OLED',
    'Compact density': 'Tampilan ringkas',
    'Tighter rows in file lists': 'Baris lebih rapat pada daftar berkas',
    'Show files as a grid': 'Tampilkan berkas sebagai grid',
    'Show Recent on Home': 'Tampilkan Terbaru di Beranda',
    'Changelog': 'Catatan perubahan',
    "What's new in each release": 'Yang baru di setiap rilis',
    'Check for updates': 'Periksa pembaruan',
    'From GitHub Releases': 'Dari GitHub Releases',
    'Open app folder': 'Buka folder aplikasi',
    'Where Yahya Drive keeps its settings and files':
        'Tempat Yahya Drive menyimpan pengaturan dan berkas',
    'Version': 'Versi',
    'About': 'Tentang',
    'Language': 'Bahasa',
    'Follow system': 'Ikuti sistem',
    'Close': 'Tutup',
    'Later': 'Nanti',
    'Release page': 'Halaman rilis',
    'Update & restart': 'Perbarui & mulai ulang',
    'Open-source licenses': 'Lisensi sumber terbuka',
    'Source code': 'Kode sumber',
    'Drive in File Explorer': 'Drive di File Explorer',
    'Mount Yahya Drive on startup': 'Pasang Yahya Drive saat startup',
    'Allow files up to 4 GB': 'Izinkan berkas hingga 4 GB',
    'Keep running in the background': 'Tetap berjalan di latar belakang',
    'Open at login': 'Buka saat login',
    'Show in Windows Send to menu': 'Tampilkan di menu Send to Windows',

    // Common
    'Saving': 'Menyimpan',
    'Loading': 'Memuat',
    'Retry': 'Coba lagi',
    'Error': 'Kesalahan',
    'Success': 'Berhasil',
    'Yes': 'Ya',
    'No': 'Tidak',
    'OK': 'Oke',
    'Search files': 'Cari berkas',
    'No results': 'Tidak ada hasil',
  };

  /// The active locale, mirrored here so code outside the widget tree
  /// (window titles, menu bars) can translate too.
  static Locale current = english;

  /// Translation without a [BuildContext].
  static String t(String source) => current.languageCode == 'id' ? (indonesianStrings[source] ?? source) : source;

  static AppStrings of(BuildContext context) =>
      Localizations.of<AppStrings>(context, AppStrings) ?? AppStrings(english);

  final Locale locale;

  const AppStrings(this.locale);

  String translate(String source) =>
      locale.languageCode == 'id' ? (indonesianStrings[source] ?? source) : source;
}

class AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const AppStringsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'en' || locale.languageCode == 'id';

  @override
  Future<AppStrings> load(Locale locale) async => AppStrings(locale);

  @override
  bool shouldReload(AppStringsDelegate old) => false;
}

extension AppL10nContext on BuildContext {
  /// Translates a source-language string into the chosen UI language.
  String tr(String source) => AppStrings.of(this).translate(source);
}
