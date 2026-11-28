// Yahya Drive website script. No tracking, no cookies.
// Only external request: GitHub Releases API for binolus/yahya-drive.
(function () {
  'use strict';

  var REPO = 'binolus/yahya-drive';
  var FALLBACK_VERSION = '1.1.0';
  var FALLBACK_TAG = 'v' + FALLBACK_VERSION;
  var currentRelease = {
    version: FALLBACK_VERSION,
    url: 'https://github.com/' + REPO + '/releases/tag/' + FALLBACK_TAG,
    exe: {
      name: 'YahyaDrive.exe',
      url: 'https://github.com/' + REPO + '/releases/download/' + FALLBACK_TAG + '/YahyaDrive.exe',
      size: 52798676
    }
  };

  var root = document.documentElement;
  var $ = function (sel, ctx) { return (ctx || document).querySelector(sel); };
  var $$ = function (sel, ctx) { return Array.prototype.slice.call((ctx || document).querySelectorAll(sel)); };

  function store(kind, key, value) {
    try {
      var s = window[kind];
      if (value === undefined) return s.getItem(key);
      s.setItem(key, value);
    } catch (e) {}
    return null;
  }

  // Bilingual EN / ID dictionary
  var ID_STRINGS = {
    'page.title.home': 'Yahya Drive · Cloud Drive Gratis Pakai Telegram untuk Windows',
    'page.title.privacy': 'Privasi · Yahya Drive',
    'page.title.404': 'Halaman tidak ditemukan · Yahya Drive',

    'skip': 'Langsung ke isi utama',
    'nav.preview': 'Tampilan',
    'nav.features': 'Fitur',
    'nav.security': 'Keamanan',
    'nav.install': 'Cara Mulai',
    'nav.faq': 'Tanya Jawab',
    'nav.privacy': 'Privasi',
    'nav.download': 'Download',

    'hero.eyebrow': 'Windows 10 & 11 (64-bit) · Portable · Open Source',
    'hero.title': 'Ubah akun Telegram kamu jadi cloud drive gratis di Windows.',
    'hero.lead': 'Download satu file dan langsung pakai, tanpa perlu proses install. Simpan foto, video, dan arsip besar di channel Telegram pribadi kamu, buka langsung dari File Explorer seperti flashdisk biasa, dan akses folder yang sama dari HP.',
    'hero.cta.download': 'Download untuk Windows',
    'hero.cta.steps': 'Lihat Cara Mulai',
    'hero.meta.os': 'Windows 10 & 11 (64-bit)',
    'hero.version': 'Versi',
    'hero.changelog': 'Yang baru',
    'hero.source': 'GitHub',
    'hero.trust.1': 'Tanpa install, semua tersimpan rapi di satu folder',
    'hero.trust.2': 'Tidak perlu bikin akun baru atau bayar langganan',
    'hero.trust.3': 'Bisa dibuka juga di HP lewat Telegrive untuk Android, iPhone, dan Mac',

    'preview.new': '+ Baru',
    'preview.nav.home': 'Beranda',
    'preview.nav.files': 'File',
    'preview.nav.photos': 'Foto',
    'preview.nav.transfers': 'Transfer',
    'preview.webdav.title': 'Drive Y: Aktif',
    'preview.webdav.sub': 'Buka di File Explorer',
    'preview.drive': 'Drive Saya',
    'preview.synced': 'Tersinkron',
    'preview.transfer.label': 'Mengunggah Holiday_Video_4K.mp4',
    'preview.caption': 'Pratinjau tampilan antarmuka aplikasi Yahya Drive di Windows.',

    'promise.1.title': 'Satu file, tidak bikin berantakan',
    'promise.1.body': 'Taruh YahyaDrive.exe di folder mana saja di PC atau harddisk eksternal. Pengaturan, pratinjau, dan file unduhan tetap di folder yang sama.',
    'promise.2.title': 'Langsung ke Telegram kamu',
    'promise.2.body': 'Tanpa server perantara, tanpa iklan, dan tanpa pelacakan. Komputer kamu terhubung langsung ke channel Telegram pribadi kamu sendiri.',
    'promise.3.title': 'Gratis dan sumber terbuka',
    'promise.3.body': 'Dirilis di bawah lisensi GNU GPL v3.0 dengan kode terbuka di GitHub. Semua fitur lengkap bisa langsung dipakai sejak hari pertama.',

    'tour.kicker': 'Tampilan Aplikasi',
    'tour.title': 'Tampilan bersih, nyaman dipakai harian di Windows',
    'tour.desc': 'Pilih salah satu menu di bawah untuk melihat bagaimana Yahya Drive bekerja di komputer kamu sebelum mengunduhnya.',
    'tour.t1.title': '1. Drive di File Explorer',
    'tour.t1.sub': 'Pilih huruf drive sendiri dan buka lewat This PC',
    'tour.t2.title': '2. Upload Ctrl+V & File Besar',
    'tour.t2.sub': 'Tempel atau tarik file, termasuk video di atas 2 GB',
    'tour.t3.title': '3. Folder Portable yang Rapi',
    'tour.t3.sub': 'Satu folder berisi aplikasi, login, dan unduhan',
    'tour.t4.title': '4. Tenang di Tray & Update 1 Klik',
    'tour.t4.sub': 'Atur drive langsung dari pojok taskbar Windows',

    'tour.v1.path': 'This PC › Devices and drives',
    'tour.v1.csub': '84,2 GB kosong dari 476 GB',
    'tour.v1.ysub': 'Terhubung ke Telegram',
    'tour.v1.h3': 'Dipakai persis seperti flashdisk biasa',
    'tour.v1.p': 'Aktifkan mode drive di Settings lalu pilih huruf drive kosong seperti Y:. Kamu bisa buka dokumen, simpan foto, atau salin folder langsung dari File Explorer.',

    'tour.v2.banner': 'Tekan Ctrl+V: 2 file besar masuk antrean',
    'tour.v2.q1': '4,8 GB · Otomatis dipotong untuk Telegram',
    'tour.v2.done': 'Tersimpan',
    'tour.v2.q2': '2,9 GB · Siap dibuka di PC dan HP',
    'tour.v2.h3': 'Salin di Explorer, tempel langsung upload',
    'tour.v2.p': 'Salin file atau folder mana pun di Windows, tekan Ctrl+V di Yahya Drive, dan upload langsung berjalan. File lebih dari 2 GB otomatis dipotong dan disatukan kembali.',

    'tree.exe': '|-- <span class="hl">YahyaDrive.exe</span>   (aplikasi utama)',
    'tree.data': '|-- data\\            (login &amp; pengaturan)',
    'tree.cache': '|-- cache\\           (pratinjau foto)',
    'tree.dl': '|-- downloads\\       (file yang diunduh)',
    'tree.rt': '`-- runtime\\         <span class="ok">(otomatis dibuat 1x)</span>',
    'tour.v3.h3': 'Tidak menyebar ke mana-mana di Windows',
    'tour.v3.p': 'Semua data pendukung tinggal di samping YahyaDrive.exe. Kamu bebas memindahkan foldernya ke disk lain, atau menghapus foldernya kalau sudah tidak dipakai.',

    'tour.v4.m1': 'Buka Yahya Drive',
    'tour.v4.m2': 'Drive Y: Tersambung',
    'tour.v4.m3': 'Cek pembaruan',
    'tour.v4.m4': 'Keluar',
    'tour.v4.badge': 'Versi terbaru',
    'tour.v4.note': 'Pembaruan mengganti YahyaDrive.exe otomatis tanpa menghapus sesi login atau folder kamu.',
    'tour.v4.h3': 'Tidak mengganggu sampai kamu butuh',
    'tour.v4.p': 'Yahya Drive bisa otomatis menyala diam-diam di pojok taskbar saat Windows dinyalakan. Klik kanan ikonnya untuk buka atau lepas drive, dan update lewat Settings cukup 1 klik.',

    'feat.kicker': 'Dirancang untuk Windows',
    'feat.title': 'Semua yang dibutuhkan untuk simpan file harian',
    'feat.desc': 'Dikembangkan dari <a href="https://github.com/daveragos/telegrive">Telegrive</a> khusus untuk PC Windows agar penyimpanan harian terasa cepat, rapi, dan gampang dipahami.',

    'feat.c1.tag': 'Portable',
    'feat.c1.title': 'Cukup satu file, taruh di mana saja',
    'feat.c1.body': 'Taruh <code>YahyaDrive.exe</code> di folder mana pun di PC atau harddisk eksternal. Semua pengaturan dan file unduhan tetap rapi di folder yang sama.',
    'feat.c1.foot': 'Tidak perlu installer atau izin administrator',

    'feat.c2.tag': 'File Explorer',
    'feat.c2.title': 'Muncul langsung di This PC',
    'feat.c2.body': 'Pilih huruf drive favorit kamu (misalnya <code>Y:</code>) lalu buka, salin, atau simpan file langsung dari Windows File Explorer.',
    'feat.c2.foot': 'Ada tombol 1 klik untuk batas 4 GB di Explorer',

    'feat.c3.tag': 'Upload Cepat',
    'feat.c3.title': 'Copy-paste atau tarik file',
    'feat.c3.body': 'Tekan <code>Ctrl+V</code> atau tarik satu folder sekaligus ke Yahya Drive untuk mulai upload, termasuk video dan arsip berukuran gigabyte.',
    'feat.c3.foot': 'File di atas 2 GB ditangani otomatis',

    'feat.c4.tag': 'Nyaman Harian',
    'feat.c4.title': 'Jalan tenang di pojok tray',
    'feat.c4.body': 'Bisa jalan otomatis saat Windows menyala. Arahkan kursor untuk lihat progres upload, atau klik kanan untuk membuka dan melepas drive.',
    'feat.c4.foot': 'Taskbar tetap rapi dan bersih',

    'feat.c5.tag': 'Pembaruan',
    'feat.c5.title': 'Cek update dalam 1 klik',
    'feat.c5.body': 'Cek versi terbaru langsung dari menu Settings dan perbarui di tempat. Sesi login, pengaturan, dan file unduhan tetap aman.',
    'feat.c5.foot': 'Diunduh langsung dari GitHub Releases',

    'feat.c6.tag': 'Lintas Perangkat',
    'feat.c6.title': 'Satu drive untuk PC dan HP',
    'feat.c6.body': 'Semua folder yang kamu upload dari Windows langsung muncul di Android, iPhone, dan Mac lewat aplikasi resmi Telegrive.',
    'feat.c6.foot': 'Cukup masuk pakai akun Telegram yang sama',

    'sec.kicker': 'Privasi yang Jelas',
    'sec.title': 'Bagaimana file dan login kamu tetap terjaga',
    'sec.sub': 'Karena semua data tersimpan di dalam folder Yahya Drive, berikut penjelasan sederhana bagian mana yang terkunci ke PC kamu dan mana yang berupa file biasa.',
    'sec.r1.title': 'Sesi login Telegram terkunci ke akun Windows kamu',
    'sec.r1.body': 'Sesi login di dalam folder <code>data\\</code> dienkripsi menggunakan perlindungan bawaan Windows yang terikat ke akun pengguna kamu. Kalau folder ini disalin ke komputer lain, orang lain tetap tidak bisa membuka Telegram kamu.',
    'sec.r2.title': 'File hanya tersimpan di channel Telegram pribadi kamu',
    'sec.r2.body': 'Yahya Drive tidak memakai server tambahan, tidak ada iklan, dan tidak ada analitik. Setiap file berpindah langsung dari PC Windows kamu ke channel pribadi milik akun Telegram kamu sendiri.',
    'sec.r3.title': 'Folder lokal biasa supaya tetap cepat dan mudah di-backup',
    'sec.r3.body': 'File hasil unduhan (<code>downloads\\</code>), pratinjau foto kecil (<code>cache\\</code>), dan daftar folder (<code>data\\</code>) disimpan sebagai file biasa agar cepat dibuka. Jika dibawa di flashdisk, kunci flashdisk dengan BitLocker.',
    'sec.r4.title': 'Bisa keluar atau hapus aplikasi kapan saja',
    'sec.r4.body': 'Tutup aplikasi dari ikon tray lalu hapus foldernya untuk membersihkan Yahya Drive sepenuhnya dari PC. Kamu juga bisa memutus sesi dari jarak jauh lewat Telegram di HP (<strong>Settings &rsaquo; Devices</strong>).',
    'sec.more': 'Mau baca penjelasan lengkapnya? Lihat halaman <a href="privacy.html">Privasi &amp; Data Kamu</a>.',

    'install.kicker': 'Panduan Singkat',
    'install.title': 'Siap pakai di Windows dalam tiga langkah',
    'install.sub': 'Tidak perlu proses install, tidak butuh izin administrator, dan tidak perlu daftar akun baru.',
    'install.b1': 'Langkah 1',
    'install.s1.title': 'Taruh di folder sendiri',
    'install.s1.body': 'Download <a data-dl="exe" href="https://github.com/binolus/yahya-drive/releases/download/v1.1.0/YahyaDrive.exe">YahyaDrive.exe</a> lalu pindahkan ke folder khusus (misalnya <code>D:\\Yahya Drive\\</code>) supaya semua filenya tetap rapi di satu tempat.',
    'install.b2': 'Langkah 2',
    'install.s2.title': 'Masuk pakai Telegram',
    'install.s2.body': 'Buka <code>YahyaDrive.exe</code> lalu masuk menggunakan nomor HP atau scan QR code. Yahya Drive akan membuat channel Telegram pribadi yang hanya bisa dilihat oleh kamu.',
    'install.b3': 'Langkah 3',
    'install.s3.title': 'Mulai simpan file kamu',
    'install.s3.body': 'Tarik file ke jendela aplikasi, tekan <code>Ctrl+V</code>, atau aktifkan <strong>Settings &rsaquo; Drive in File Explorer</strong> supaya muncul seperti disk biasa di This PC.',
    'install.smartscreen.q': 'Tentang pesan "Windows protected your PC"',
    'install.smartscreen.a': 'Yahya Drive adalah proyek komunitas gratis tanpa sertifikat berbayar dari Microsoft, sehingga Windows bisa memunculkan peringatan SmartScreen pada rilis baru. Klik <strong>More info</strong> lalu <strong>Run anyway</strong> untuk membukanya. Seluruh kode terbuka dan bisa diperiksa di <a href="https://github.com/binolus/yahya-drive">GitHub</a>.',

    'dlbox.title': 'Siap coba Yahya Drive di Windows?',
    'dlbox.sub': 'Satu file portable untuk Windows 10 & 11 (64-bit)',
    'dlbox.cta': 'Download YahyaDrive.exe',
    'dlbox.github': 'Lihat di GitHub',

    'faq.kicker': 'Tanya Jawab',
    'faq.title': 'Pertanyaan yang sering ditanyakan',
    'faq.q1': 'Gimana cara update tanpa kehilangan file atau login?',
    'faq.a1': 'Buka <strong>Settings &rsaquo; About</strong> di dalam Yahya Drive lalu klik <strong>Check for updates</strong>. Kalau ada versi baru, tinggal klik <strong>Update &amp; restart</strong>. Kamu juga bisa update manual dengan menutup aplikasi dari ikon tray lalu mengganti file <code>YahyaDrive.exe</code>. File dan login kamu tetap aman.',
    'faq.q2': 'Apakah file di sini bisa dilihat orang lain?',
    'faq.a2': 'Tidak. Semua file disimpan di channel pribadi milik akun Telegram kamu sendiri. Yahya Drive tidak punya server tambahan, tidak ada iklan, dan tidak melacak aktivitas kamu, jadi komputer kamu langsung terhubung ke Telegram.',
    'faq.q3': 'Bisa dibuka juga di HP Android, iPhone, atau Mac?',
    'faq.a3': 'Bisa. Pasang aplikasi resmi <a href="https://daveragos.github.io/telegrive/">Telegrive</a> di HP atau Mac lalu masuk pakai akun Telegram yang sama. Semua folder dan file kamu otomatis tersinkron.',
    'faq.q4': 'Kalau ukuran filenya lebih dari 2 GB gimana?',
    'faq.a4': 'Aman. Yahya Drive memotong file besar secara otomatis saat upload dan menyatukannya lagi ketika kamu buka atau unduh, tanpa langkah tambahan.',
    'faq.q5': 'Kenapa di File Explorer ada file di atas 50 MB yang tidak bisa dibuka?',
    'faq.a5': 'Bawaan Windows memang membatasi file di drive jaringan maksimal 50 MB. Kamu bisa menaikkannya ke 4 GB dalam 1 klik lewat <strong>Settings &rsaquo; Drive in File Explorer &rsaquo; Allow files up to 4 GB</strong>, atau buka file besar langsung di jendela Yahya Drive.',

    'fb.title': 'Nemu masalah atau punya saran fitur?',
    'fb.sub': 'Punya ide biar Yahya Drive makin enak dipakai, atau ada kendala di PC kamu? Kirim laporan atau saran di GitHub.',
    'fb.bug': 'Laporkan masalah',
    'fb.feat': 'Usulkan fitur',

    'foot.sub': 'Cloud drive Telegram portable gratis untuk Windows',
    'foot.home': 'Beranda',
    'foot.download': 'Download',
    'foot.releases': 'Rilis',
    'foot.changelog': 'Yang baru',
    'foot.source': 'GitHub',
    'foot.issues': 'Masukan',
    'foot.privacy': 'Privasi',
    'foot.upstream': 'Telegrive',
    'foot.fine': 'Yahya Drive adalah edisi Windows gratis dan independen yang dikembangkan dari <a href="https://github.com/daveragos/telegrive">Telegrive</a> (&copy; <span data-year>2026</span> Dawit Beyene), dikelola oleh Binolus. Tidak dibuat oleh atau berafiliasi dengan Telegram. Open source di bawah lisensi <a href="https://github.com/binolus/yahya-drive/blob/main/LICENSE">GNU GPL v3.0</a>.',

    'priv.back': 'Kembali ke Yahya Drive',
    'priv.title': 'Privasi & Data Kamu',
    'priv.summary': 'Yahya Drive tidak punya server sendiri, tidak ada pelacakan, dan tanpa iklan. File kamu berpindah langsung antara PC dan akun Telegram kamu sendiri.',
    'priv.h1': 'Di mana file kamu disimpan',
    'priv.p1': 'Setiap file yang kamu upload disimpan di channel pribadi milik akun Telegram kamu sendiri. Yahya Drive terhubung langsung ke Telegram tanpa melewati server pihak ketiga mana pun.',
    'priv.h2': 'Apa saja yang disimpan di PC kamu',
    'priv.p2': 'Karena Yahya Drive bersifat portable, semua file pendukungnya disimpan di samping <code>YahyaDrive.exe</code>:',
    'priv.l1': '<strong>Terkunci otomatis:</strong> sesi login Telegram kamu di dalam folder <code>data\\</code> dienkripsi dan dikunci ke akun Windows kamu. Menyalin folder ke PC lain tidak akan membocorkan login Telegram kamu.',
    'priv.l2': '<strong>Disimpan sebagai file biasa:</strong> daftar folder, pengaturan aplikasi, pratinjau gambar (<code>cache\\</code>), dan file hasil unduhan (<code>downloads\\</code>). Jika dibawa di flashdisk, sebaiknya kunci dengan BitLocker bawaan Windows.',
    'priv.h3': 'Koneksi internet',
    'priv.n1': '<strong>Aplikasi:</strong> terhubung langsung ke Telegram untuk file kamu, dan hanya menghubungi GitHub saat kamu menekan <em>Check for updates</em> di Settings.',
    'priv.n2': '<strong>Website ini:</strong> tidak memakai cookie dan tidak melacak pengunjung. Hanya mengecek GitHub untuk memastikan tombol download selalu ke versi terbaru.',
    'priv.h4': 'Cara menghapus semua data',
    'priv.p4': 'Untuk menghapus Yahya Drive dari PC, klik kanan ikonnya di tray, pilih <strong>Quit</strong>, lalu hapus folder tempat <code>YahyaDrive.exe</code> berada. Untuk keluar dari jarak jauh, buka Telegram di HP &rsaquo; Settings &rsaquo; Devices lalu hentikan sesi Yahya Drive.',

    'err.title': 'Halaman tidak ditemukan',
    'err.summary': 'Sepertinya link ini sudah tidak ada atau salah ketik. Kembali ke beranda untuk download Yahya Drive versi terbaru untuk Windows.',
    'err.home': 'Kembali ke beranda'
  };

  // Capture English defaults from initial DOM so switching back is exact.
  var EN_STRINGS = {
    'page.title.home': 'Yahya Drive · Free Telegram Cloud Drive for Windows',
    'page.title.privacy': 'Privacy · Yahya Drive',
    'page.title.404': 'Page not found · Yahya Drive'
  };
  $$('[data-i18n]').forEach(function (el) {
    EN_STRINGS[el.getAttribute('data-i18n')] = el.textContent;
  });
  $$('[data-i18n-html]').forEach(function (el) {
    EN_STRINGS[el.getAttribute('data-i18n-html')] = el.innerHTML;
  });

  function applyYear() {
    var year = String(new Date().getFullYear());
    $$('[data-year]').forEach(function (el) { el.textContent = year; });
  }

  function formatSize(bytes) {
    if (!bytes) return '';
    return (bytes / (1024 * 1024)).toFixed(1) + '\u00a0MB';
  }

  function applyRelease(rel) {
    $$('[data-dl="exe"]').forEach(function (a) { a.href = rel.exe.url; });
    $$('[data-version]').forEach(function (el) { el.textContent = rel.version; });
    $$('[data-size="exe"]').forEach(function (el) {
      var txt = formatSize(rel.exe.size);
      if (txt) el.textContent = txt;
    });
    $$('[data-release-link]').forEach(function (a) { a.href = rel.url; });
  }

  function updateMenuLabel(open) {
    var btn = $('[data-menu-toggle]');
    if (!btn) return;
    var isId = root.getAttribute('lang') === 'id';
    btn.setAttribute(
      'aria-label',
      open
        ? (isId ? 'Tutup menu navigasi' : 'Close navigation menu')
        : (isId ? 'Buka menu navigasi' : 'Open navigation menu')
    );
  }

  function setLang(lang, persist) {
    var dict = lang === 'id' ? ID_STRINGS : EN_STRINGS;
    root.setAttribute('lang', lang);
    if (persist) store('localStorage', 'yahya-drive-lang', lang);

    var page = root.getAttribute('data-page') || 'home';
    var titleKey = 'page.title.' + page;
    if (dict[titleKey]) document.title = dict[titleKey];

    $$('[data-i18n]').forEach(function (el) {
      var key = el.getAttribute('data-i18n');
      if (dict[key] !== undefined) el.textContent = dict[key];
    });
    $$('[data-i18n-html]').forEach(function (el) {
      var key = el.getAttribute('data-i18n-html');
      if (dict[key] !== undefined) el.innerHTML = dict[key];
    });
    $$('[data-lang-btn]').forEach(function (btn) {
      btn.setAttribute('aria-pressed', btn.getAttribute('data-lang-btn') === lang ? 'true' : 'false');
    });

    var menuBtn = $('[data-menu-toggle]');
    updateMenuLabel(menuBtn ? menuBtn.getAttribute('aria-expanded') === 'true' : false);
    applyRelease(currentRelease);
    applyYear();
  }

  $$('[data-lang-btn]').forEach(function (btn) {
    btn.addEventListener('click', function () {
      setLang(btn.getAttribute('data-lang-btn'), true);
    });
  });

  var savedLang = store('localStorage', 'yahya-drive-lang');
  var initialLang = (savedLang === 'id' || savedLang === 'en')
    ? savedLang
    : (/^id\b/i.test(navigator.language || '') ? 'id' : 'en');
  setLang(initialLang, false);

  // Theme toggle
  function syncThemeMeta(theme) {
    var meta = $('meta[name="theme-color"]');
    if (meta) meta.setAttribute('content', theme === 'dark' ? '#0f141c' : '#f8fafc');
  }

  function setTheme(theme) {
    root.setAttribute('data-theme', theme);
    store('localStorage', 'yahya-drive-theme', theme);
    syncThemeMeta(theme);
  }

  syncThemeMeta(root.getAttribute('data-theme') || 'light');

  var toggle = $('[data-theme-toggle]');
  if (toggle) {
    toggle.addEventListener('click', function () {
      var current = root.getAttribute('data-theme') || 'light';
      setTheme(current === 'dark' ? 'light' : 'dark');
    });
  }

  // Mobile navigation drawer
  var menuToggle = $('[data-menu-toggle]');
  var mobileNav = $('#mobile-nav');

  function setMenuOpen(open) {
    if (!menuToggle || !mobileNav) return;
    menuToggle.setAttribute('aria-expanded', String(open));
    mobileNav.hidden = !open;
    updateMenuLabel(open);
  }

  if (menuToggle && mobileNav) {
    menuToggle.addEventListener('click', function () {
      var isOpen = menuToggle.getAttribute('aria-expanded') === 'true';
      setMenuOpen(!isOpen);
    });

    $$('a', mobileNav).forEach(function (link) {
      link.addEventListener('click', function () { setMenuOpen(false); });
    });

    document.addEventListener('keydown', function (event) {
      if (event.key === 'Escape' && menuToggle.getAttribute('aria-expanded') === 'true') {
        setMenuOpen(false);
        menuToggle.focus();
      }
    });

    window.addEventListener('resize', function () {
      if (window.innerWidth >= 900 && menuToggle.getAttribute('aria-expanded') === 'true') {
        setMenuOpen(false);
      }
    });
  }

  // Accessible App Preview Tour Tabs
  var tourTabs = $$('[role="tab"].tour-tab');
  var tourViews = $$('[data-tour-view]');
  var tourPanel = $('#tour-panel');

  function activateTourTab(tab, moveFocus) {
    var key = tab.getAttribute('data-tour-key');
    tourTabs.forEach(function (item) {
      var selected = item === tab;
      item.setAttribute('aria-selected', String(selected));
      item.tabIndex = selected ? 0 : -1;
    });
    if (tourPanel) {
      tourPanel.setAttribute('aria-labelledby', tab.id);
    }
    tourViews.forEach(function (view) {
      view.hidden = view.getAttribute('data-tour-view') !== key;
    });
    if (moveFocus) {
      tab.focus();
    }
  }

  tourTabs.forEach(function (tab, index) {
    tab.addEventListener('click', function () {
      activateTourTab(tab, false);
    });

    tab.addEventListener('keydown', function (event) {
      var nextIndex = null;
      if (event.key === 'ArrowDown' || event.key === 'ArrowRight') {
        nextIndex = (index + 1) % tourTabs.length;
      } else if (event.key === 'ArrowUp' || event.key === 'ArrowLeft') {
        nextIndex = (index - 1 + tourTabs.length) % tourTabs.length;
      } else if (event.key === 'Home') {
        nextIndex = 0;
      } else if (event.key === 'End') {
        nextIndex = tourTabs.length - 1;
      }

      if (nextIndex !== null) {
        event.preventDefault();
        activateTourTab(tourTabs[nextIndex], true);
      }
    });
  });

  // Latest release lookup
  function parseRelease(data) {
    if (!data || !data.tag_name || !Array.isArray(data.assets)) return null;
    var asset = null;
    for (var i = 0; i < data.assets.length; i++) {
      if (/\.exe$/i.test(data.assets[i].name)) {
        asset = data.assets[i];
        break;
      }
    }
    if (!asset) return null;
    return {
      version: data.tag_name.replace(/^v/i, ''),
      url: data.html_url,
      exe: {
        name: asset.name,
        url: asset.browser_download_url,
        size: asset.size || 0
      }
    };
  }

  (function fetchLatest() {
    var cached = null;
    try {
      cached = JSON.parse(store('sessionStorage', 'yahya-drive-release') || 'null');
    } catch (e) {}
    if (cached && cached.release && Date.now() - cached.at < 10 * 60 * 1000) {
      currentRelease = cached.release;
      applyRelease(currentRelease);
      return;
    }
    if (!window.fetch) return;
    var ctrl = window.AbortController ? new AbortController() : null;
    var timer = setTimeout(function () { if (ctrl) ctrl.abort(); }, 6000);
    fetch('https://api.github.com/repos/' + REPO + '/releases/latest', {
      headers: { Accept: 'application/vnd.github+json' },
      signal: ctrl ? ctrl.signal : undefined
    })
      .then(function (r) { return r.ok ? r.json() : null; })
      .then(function (data) {
        var found = parseRelease(data);
        if (found) {
          currentRelease = found;
          store('sessionStorage', 'yahya-drive-release', JSON.stringify({
            at: Date.now(),
            release: found
          }));
          applyRelease(currentRelease);
        }
      })
      .catch(function () {})
      .then(function () { clearTimeout(timer); });
  })();
})();
