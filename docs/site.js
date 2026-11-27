// Yahya Drive website script. No tracking, no cookies.
// Only external request: GitHub Releases API for binolus/yahya-drive.
(function () {
  'use strict';

  var REPO = 'binolus/yahya-drive';
  var FALLBACK_VERSION = '1.0.0';
  var FALLBACK_TAG = 'v' + FALLBACK_VERSION;
  var currentRelease = {
    version: FALLBACK_VERSION,
    url: 'https://github.com/' + REPO + '/releases/tag/' + FALLBACK_TAG,
    exe: {
      name: 'YahyaDrive.exe',
      url: 'https://github.com/' + REPO + '/releases/download/' + FALLBACK_TAG + '/YahyaDrive.exe',
      size: 52750693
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

  // ── Bilingual EN / ID ──────────────────────────────────────────────────

  var ID_STRINGS = {
    'page.title.home': 'Yahya Drive · Drive Telegram Portable untuk Windows',
    'page.title.privacy': 'Privasi · Yahya Drive',
    'page.title.404': 'Halaman tidak ditemukan · Yahya Drive',

    'skip': 'Lanjut ke konten',
    'nav.windows': 'Fitur Windows',
    'nav.install': 'Mulai Cepat',
    'nav.security': 'Keamanan',
    'nav.faq': 'FAQ',
    'nav.privacy': 'Privasi',
    'nav.download': 'Unduh',

    'hero.eyebrow': 'Portable Windows x64 · Fork dari Telegrive',
    'hero.title': 'Akun Telegram Anda, jadi drive Windows portable.',
    'hero.lead': 'Satu file <code>YahyaDrive.exe</code> mandiri tanpa installer dan tanpa mengotori <code>%APPDATA%</code>. Simpan file ukuran berapa pun di channel Telegram pribadi Anda, mount ke File Explorer lewat WebDAV, dan tetap 100% kompatibel dengan Telegrive di HP dan Mac.',
    'hero.cta.download': 'Unduh YahyaDrive.exe',
    'hero.cta.github': 'Lihat di GitHub',
    'hero.version': 'Versi',
    'hero.changelog': 'Changelog',

    'preview.webdav.title': 'WebDAV Siap',
    'preview.webdav.sub': 'Tersambung di Explorer',
    'preview.synced': 'Tersinkron',
    'preview.status.left': 'Channel pribadi · tgdrive2',
    'preview.status.right': 'Mode portable',

    'trust.1': '<strong>Satu .exe portable</strong> — tanpa installer',
    'trust.2': '<strong>Tanpa server pihak ketiga</strong> — langsung TDLib',
    'trust.3': '<strong>Tanpa batas 2 GB</strong> — pecah file otomatis',
    'trust.4': '<strong>Open source</strong> — GNU GPL v3',

    'win.title': 'Dirancang khusus untuk pemakaian harian di Windows',
    'win.sub': 'Proyek asli <a href="https://github.com/daveragos/telegrive">Telegrive</a> berfokus pada Android, iOS, dan macOS. Yahya Drive menyesuaikannya untuk kenyamanan desktop Windows tanpa merusak kompatibilitas lintas perangkat.',

    'win.f1.kicker': 'Launcher C++ self-extracting',
    'win.f1.title': 'Satu file, taruh di mana saja',
    'win.f1.body': 'Taruh <code>YahyaDrive.exe</code> di folder mana pun di PC atau SSD eksternal Anda. Saat pertama kali dibuka per versi, launcher Win32 ringan ini mengekstrak runtime-nya di samping exe dan menyimpan <code>data\\</code>, <code>cache\\</code>, serta <code>downloads\\</code> tepat di sebelahnya — tanpa menyebar file ke <code>%APPDATA%</code>.',

    'tree.exe': '├── <span class="hl">YahyaDrive.exe</span>   (launcher + paket app)',
    'tree.data': '├── data\\            (DB TDLib, indeks, setelan)',
    'tree.cache': '├── cache\\           (thumbnail &amp; cache sementara)',
    'tree.dl': '├── downloads\\       (file hasil unduhan)',
    'tree.rt': '└── runtime\\         <span class="ok">(ekstrak otomatis 1x)</span>',

    'win.f2.kicker': 'Perbaikan WebDAV Windows',
    'win.f2.title': 'Mount mulus di File Explorer',
    'win.f2.body': 'Memformat timestamp WebDAV <code>D:creationdate</code> dalam ISO-8601 UTC tanpa pecahan detik agar <code>Microsoft-WebDAV-MiniRedir</code> (<code>net use</code>) di Windows tersambung stabil tanpa memicu <code>System error 67</code>.',

    'win.f3.kicker': 'Startup senyap saat login',
    'win.f3.title': 'Benar-benar langsung ke system tray',
    'win.f3.body': 'Menjalankan <code>Open at login</code> dengan argumen <code>--hidden</code> sehingga Yahya Drive langsung aktif di system tray tanpa kedipan jendela. Membuka <code>YahyaDrive.exe</code> kedua kalinya langsung memunculkan jendela yang sedang berjalan.',

    'win.f4.kicker': 'Native Win32 Shell FFI',
    'win.f4.title': 'Integrasi File Explorer tanpa kedip',
    'win.f4.body': 'Memakai Win32 <code>ShellExecuteW</code> dan <code>SHOpenFolderAndSelectItems</code> langsung lewat FFI untuk membuka dan menyorot file hasil unduhan di File Explorer tanpa memunculkan jendela konsol atau error karena spasi pada nama file.',

    'win.f5.kicker': 'Format lintas perangkat',
    'win.f5.title': '100% kompatibel dengan Telegrive',
    'win.f5.body': 'Mempertahankan skema manifest Telegram yang persis sama (<code>tgdrive2</code>, <code>tgfile2</code>, pecahan file, dan folder). Upload dari Windows lewat Yahya Drive dan buka langsung file yang sama di aplikasi resmi Telegrive di Android, iOS, atau macOS.',

    'install.title': 'Siap pakai dalam tiga langkah',
    'install.sub': 'Tanpa hak administrator, tanpa installer registry, dan tanpa perlu setup server sendiri.',
    'install.s1.title': 'Taruh .exe di foldernya sendiri',
    'install.s1.body': 'Unduh <a data-dl="exe" href="https://github.com/binolus/yahya-drive/releases/download/v1.0.0/YahyaDrive.exe">YahyaDrive.exe</a> lalu pindahkan ke folder khusus (misalnya <code>D:\\Apps\\Yahya Drive\\</code>) supaya folder portable-nya tetap rapi.',
    'install.s2.title': 'Masuk dengan akun Telegram',
    'install.s2.body': 'Jalankan <code>YahyaDrive.exe</code> lalu login menggunakan nomor telepon atau QR code. Yahya Drive terhubung langsung ke Telegram lewat TDLib dan membuat channel pribadi yang hanya bisa dilihat oleh Anda.',
    'install.s3.title': 'Upload atau mount sebagai drive',
    'install.s3.body': 'Tarik dan lepas (drag &amp; drop) file langsung ke jendela aplikasi, atau aktifkan <strong>Settings › Mount drive</strong> untuk membuka dan menyalin file langsung dari Windows File Explorer.',
    'install.smartscreen.q': 'Windows SmartScreen menampilkan "Windows protected your PC" — kenapa?',
    'install.smartscreen.a': 'Karena Yahya Drive adalah aplikasi open-source gratis independen tanpa sertifikat code-signing EV berbayar, Microsoft Defender SmartScreen kadang menampilkan peringatan pada versi yang baru dirilis. Klik <strong>More info</strong> → <strong>Run anyway</strong>, atau periksa dan kompilasi sendiri seluruh kodenya dari <a href="https://github.com/binolus/yahya-drive">kode sumber terbuka di GitHub</a>.',

    'sec.title': 'Transparansi data portable & keamanan',
    'sec.sub': 'Karena mode portable menyimpan semua file di samping <code>YahyaDrive.exe</code>, berikut rincian bagian mana yang terenkripsi di disk dan mana yang tidak.',
    'sec.enc.badge': 'Terenkripsi · Windows DPAPI',
    'sec.enc.title': 'Sesi Telegram & database TDLib',
    'sec.enc.body': 'Sesi Telegram aktif dan database lokal TDLib dienkripsi dengan kunci 256-bit yang dilindungi <strong>Windows DPAPI</strong> (terikat pada akun user Windows di PC tersebut).',
    'sec.enc.l1': '<code>data\\tdlib\\db\\</code> — cache &amp; sesi Telegram lokal terenkripsi',
    'sec.enc.l2': '<code>data\\flutter_secure_storage.dat</code> — kunci enkripsi yang dibungkus DPAPI',
    'sec.enc.l3': 'Jika folder disalin ke PC lain, sesi tidak bisa didekripsi di PC lain — Anda cukup login ulang di perangkat baru.',
    'sec.plain.badge': 'Tersimpan tanpa enkripsi lokal',
    'sec.plain.title': 'Indeks file, setelan & unduhan',
    'sec.plain.body': 'Metadata lokal dan file yang Anda unduh tersimpan di samping exe sebagai file biasa agar mode portable tetap cepat dan mudah di-backup.',
    'sec.plain.l1': '<code>data\\telegrive.sqlite</code> — indeks lokal daftar folder &amp; nama file',
    'sec.plain.l2': '<code>data\\shared_preferences.json</code> — preferensi aplikasi',
    'sec.plain.l3': '<code>cache\\</code> &amp; <code>downloads\\</code> — thumbnail cache dan file hasil unduhan',
    'sec.plain.l4': 'Jika membawa Yahya Drive di flashdisk USB, gunakan BitLocker atau partisi terenkripsi.',
    'sec.more': 'Ingin rincian lengkapnya? Baca <a href="privacy.html">Kebijakan Privasi &amp; Data Lokal</a>.',

    'faq.title': 'Pertanyaan yang sering diajukan',
    'faq.q1': 'Bagaimana cara update Yahya Drive tanpa kehilangan file atau login?',
    'faq.a1': 'Klik kanan ikon Yahya Drive di system tray Windows lalu pilih <strong>Quit</strong>. Timpa <code>YahyaDrive.exe</code> lama dengan rilis baru, lalu jalankan lagi. Folder <code>data\\</code>, <code>downloads\\</code>, dan sesi Telegram Anda tetap utuh sementara runtime baru otomatis diekstrak.',
    'faq.q2': 'Apakah drive yang sama bisa diakses di Android, iPhone, atau macOS?',
    'faq.a2': 'Bisa. Yahya Drive mempertahankan format manifest upstream <code>tgdrive2</code> dan <code>tgfile2</code> tanpa perubahan. Cukup login dengan akun Telegram yang sama di aplikasi resmi <a href="https://daveragos.github.io/telegrive/">Telegrive</a> di Android, iPhone, atau Mac dan semua folder serta file tetap sinkron.',
    'faq.q3': 'Bagaimana jika saya mengunggah file lebih besar dari 2 GB?',
    'faq.a3': 'Yahya Drive otomatis memecah file besar menjadi beberapa bagian di bawah batas per pesan Telegram, mengunggahnya ke channel pribadi Anda, lalu menggabungkannya kembali secara transparan saat diunduh atau diputar.',
    'faq.q4': 'Apakah Yahya Drive memakai server sendiri atau mengumpulkan telemetri?',
    'faq.a4': 'Tidak. Tidak ada server Yahya Drive, tidak ada analitik, dan tidak ada iklan. Aplikasi berbicara langsung ke server Telegram melalui TDLib. Website ini hanya memanggil API publik GitHub Releases agar tautan unduhan selalu terbaru.',
    'faq.q5': 'Kenapa transfer WebDAV Windows terbatas 50 MB untuk satu file?',
    'faq.a5': 'Layanan WebClient bawaan Windows secara default membatasi transfer WebDAV di angka 50 MB (<code>FileSizeLimitInBytes</code> di registry Windows). Untuk file besar, tarik dan lepas langsung ke jendela Yahya Drive, atau naikkan batas WebClient Windows menjadi 4 GB.',

    'fb.title': 'Menemukan bug Windows atau punya ide fitur?',
    'fb.sub': 'Yahya Drive dikembangkan secara terbuka di GitHub. Laporan bug, kendala khusus Windows, saran fitur, dan pull request sangat diterima.',
    'fb.bug': 'Laporkan bug',
    'fb.feat': 'Usulkan fitur',

    'foot.home': 'Beranda',
    'foot.download': 'Unduh',
    'foot.releases': 'Rilis',
    'foot.changelog': 'Changelog',
    'foot.source': 'Kode sumber',
    'foot.issues': 'Issues',
    'foot.privacy': 'Privasi',
    'foot.upstream': 'Telegrive Asli',
    'foot.fine': 'Yahya Drive adalah fork Windows portable independen dari <a href="https://github.com/daveragos/telegrive">Telegrive</a> yang dikelola oleh Binolus, berbasis Telegrive © <span data-year>2026</span> Dawit Beyene. Tidak dibuat oleh, berafiliasi dengan, atau didukung oleh Telegram. Berlisensi <a href="https://github.com/binolus/yahya-drive/blob/main/LICENSE">GNU General Public License v3.0</a>.',

    'priv.back': 'Kembali ke Yahya Drive',
    'priv.title': 'Privasi & Data Lokal',
    'priv.summary': 'Yahya Drive tidak memiliki server backend, tidak ada analitik, dan tanpa iklan. File Anda berpindah langsung antara PC Windows Anda dan akun Telegram Anda sendiri.',
    'priv.h1': 'Di mana file Anda disimpan',
    'priv.p1': 'Setiap file yang Anda unggah disimpan di dalam channel Telegram pribadi pada akun Telegram Anda sendiri. Yahya Drive terhubung langsung ke infrastruktur Telegram menggunakan library resmi TDLib. Baik Binolus maupun Telegrive asli tidak menjalankan server relay, proxy, maupun server penyimpanan.',
    'priv.h2': 'Apa saja yang disimpan di PC Windows Anda',
    'priv.p2': 'Karena Yahya Drive berjalan dalam mode portable, semua file lokal dibuat di samping <code>YahyaDrive.exe</code>, bukan di dalam <code>%APPDATA%</code>:',
    'priv.l1': '<strong>Terenkripsi dengan Windows DPAPI:</strong> <code>data\\tdlib\\db\\</code> menyimpan sesi dan cache TDLib yang dienkripsi dengan kunci 256-bit. Kunci tersebut disimpan di <code>data\\flutter_secure_storage.dat</code> dan diamankan oleh Windows DPAPI (terikat akun Windows lokal Anda). Menyalin folder ini ke PC lain tidak membocorkan sesi Telegram aktif Anda.',
    'priv.l2': '<strong>Tersimpan tanpa enkripsi di disk:</strong> <code>data\\telegrive.sqlite</code> (indeks lokal daftar folder/nama file), <code>data\\shared_preferences.json</code>, <code>cache\\</code> (thumbnail dan pecahan sementara), serta <code>downloads\\</code> (file yang Anda unduh). Jika dibawa di flashdisk USB, lindungi drive dengan BitLocker atau alat enkripsi disk lainnya.',
    'priv.h3': 'Koneksi jaringan',
    'priv.n1': '<strong>Aplikasi desktop:</strong> hanya berkomunikasi dengan server MTProto Telegram melalui TDLib, dan hanya mendengarkan lokal di <code>127.0.0.1</code> saat Anda mengaktifkan mount drive WebDAV.',
    'priv.n2': '<strong>Website ini:</strong> tidak memakai cookie maupun skrip pelacakan. Halaman ini hanya mengirim satu permintaan ke API publik GitHub (<code>api.github.com/repos/binolus/yahya-drive/releases/latest</code>) agar tombol unduh selalu mengarah ke rilis terbaru.',
    'priv.h4': 'Menghapus data Anda',
    'priv.p4': 'Untuk menghapus data lokal di PC, tutup Yahya Drive dari system tray lalu hapus folder tempat <code>YahyaDrive.exe</code> berada. Untuk mencabut sesi dari sisi Telegram, buka Telegram Settings → Devices lalu hentikan sesi Yahya Drive.',

    'err.title': 'Halaman tidak ditemukan',
    'err.summary': 'Tautan mungkin sudah lama atau salah ketik. Kembali ke beranda Yahya Drive untuk mengunduh rilis Windows portable terbaru.',
    'err.home': 'Kembali ke beranda Yahya Drive'
  };

  // Capture English defaults directly from the initial DOM so switching back is exact.
  var EN_STRINGS = {
    'page.title.home': 'Yahya Drive · Portable Telegram Drive for Windows',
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

  // ── Theme toggle ───────────────────────────────────────────────────────

  function setTheme(theme) {
    root.setAttribute('data-theme', theme);
    store('localStorage', 'yahya-drive-theme', theme);
    var meta = $('meta[name="theme-color"]');
    if (meta) meta.setAttribute('content', theme === 'light' ? '#f6f7fa' : '#111317');
  }

  var toggle = $('[data-theme-toggle]');
  if (toggle) {
    toggle.addEventListener('click', function () {
      var current = root.getAttribute('data-theme') || 'dark';
      setTheme(current === 'dark' ? 'light' : 'dark');
    });
  }

  // ── Sticky header border ───────────────────────────────────────────────

  var nav = $('[data-nav]');
  if (nav) {
    var onScroll = function () {
      nav.classList.toggle('scrolled', window.scrollY > 8);
    };
    onScroll();
    window.addEventListener('scroll', onScroll, { passive: true });
  }

  // ── Latest release lookup ──────────────────────────────────────────────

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
