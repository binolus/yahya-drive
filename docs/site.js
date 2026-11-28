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

  // ── Bilingual EN / ID ──────────────────────────────────────────────────

  var ID_STRINGS = {
    'page.title.home': 'Yahya Drive · Cloud Drive Gratis Pakai Telegram untuk Windows',
    'page.title.privacy': 'Privasi · Yahya Drive',
    'page.title.404': 'Halaman tidak ditemukan · Yahya Drive',

    'skip': 'Langsung ke isi',
    'nav.windows': 'Fitur',
    'nav.install': 'Cara Mulai',
    'nav.security': 'Keamanan',
    'nav.faq': 'Tanya Jawab',
    'nav.privacy': 'Privasi',
    'nav.download': 'Download',

    'hero.eyebrow': 'Gratis untuk Windows 10 & 11 · Tanpa Install',
    'hero.title': 'Ubah akun Telegram kamu jadi cloud drive gratis di Windows.',
    'hero.lead': 'Cukup download satu file dan langsung pakai, tanpa perlu install. Simpan foto, video, dan file besar di channel Telegram pribadi kamu, buka langsung dari File Explorer seperti flashdisk biasa, dan tetap bisa diakses dari HP.',
    'hero.cta.download': 'Download untuk Windows',
    'hero.cta.github': 'Lihat di GitHub',
    'hero.version': 'Versi',
    'hero.changelog': 'Yang baru',

    'preview.webdav.title': 'Drive Y: Aktif',
    'preview.webdav.sub': 'Buka di File Explorer',
    'preview.synced': 'Tersinkron',
    'preview.status.left': 'Channel Telegram pribadi kamu',
    'preview.status.right': 'Portable',

    'trust.1': '<strong>Tanpa install</strong> — cukup satu file',
    'trust.2': '<strong>Langsung ke Telegram</strong> — tanpa perantara',
    'trust.3': '<strong>Bebas ukuran file</strong> — di atas 2 GB aman',
    'trust.4': '<strong>Gratis &amp; terbuka</strong> — tanpa iklan',

    'win.title': 'Dibuat supaya nyaman dipakai harian di Windows',
    'win.sub': 'Dikembangkan dari <a href="https://github.com/daveragos/telegrive">Telegrive</a> khusus untuk pengguna Windows — gampang dipakai, rapi di komputer, dan tetap tersambung dengan HP kamu.',

    'win.f1.kicker': 'Praktis & portable',
    'win.f1.title': 'Cukup satu file, taruh di mana saja',
    'win.f1.body': 'Taruh <code>YahyaDrive.exe</code> di folder mana pun di PC atau harddisk eksternal. Semua pengaturan dan file unduhannya tersimpan rapi di folder yang sama, jadi tidak bikin Windows berantakan. Mau hapus aplikasi? Tinggal hapus foldernya.',

    'tree.exe': '├── <span class="hl">YahyaDrive.exe</span>   (aplikasi utama)',
    'tree.data': '├── data\\            (login &amp; pengaturan)',
    'tree.cache': '├── cache\\           (pratinjau foto)',
    'tree.dl': '├── downloads\\       (file yang diunduh)',
    'tree.rt': '└── runtime\\         <span class="ok">(otomatis dibuat 1x)</span>',

    'win.f2.kicker': 'File Explorer',
    'win.f2.title': 'Muncul di This PC seperti flashdisk',
    'win.f2.body': 'Aktifkan mode drive agar <strong>Yahya Drive</strong> muncul langsung di File Explorer. Kamu bisa pilih huruf drive sendiri (misalnya <code>Y:</code>), lalu buka, salin, atau simpan file seperti biasa.',

    'win.f3.kicker': 'Upload cepat',
    'win.f3.title': 'Copy-paste (Ctrl+V) langsung upload',
    'win.f3.body': 'Salin file atau folder di File Explorer, tekan <code>Ctrl+V</code> di Yahya Drive, dan upload langsung jalan. Tarik file ke jendela aplikasi juga bisa — file besar di atas 2 GB langsung beres otomatis.',

    'win.f4.kicker': 'Nyaman dipakai harian',
    'win.f4.title': 'Tenang di pojok layar & update 1 klik',
    'win.f4.body': 'Bisa otomatis jalan diam-diam di pojok taskbar saat Windows menyala. Klik kanan ikonnya untuk buka atau lepas drive, arahkan kursor untuk lihat progres upload, dan update ke versi baru cukup 1 klik.',

    'win.f5.kicker': 'Bisa dibuka di HP',
    'win.f5.title': 'Satu drive untuk Windows, Android, iPhone & Mac',
    'win.f5.body': 'Semua folder dan file yang kamu upload dari Windows langsung muncul di aplikasi resmi Telegrive di Android, iPhone, dan Mac. Cukup masuk pakai akun Telegram yang sama.',

    'install.title': 'Siap pakai dalam tiga langkah mudah',
    'install.sub': 'Tidak perlu install, tidak butuh izin administrator, dan tidak perlu bikin akun baru.',
    'install.s1.title': 'Taruh di folder sendiri',
    'install.s1.body': 'Download <a data-dl="exe" href="https://github.com/binolus/yahya-drive/releases/download/v1.1.0/YahyaDrive.exe">YahyaDrive.exe</a> lalu pindahkan ke folder baru (misalnya <code>D:\\Yahya Drive\\</code>) supaya semua filenya tetap rapi di satu tempat.',
    'install.s2.title': 'Masuk pakai Telegram',
    'install.s2.body': 'Buka <code>YahyaDrive.exe</code> lalu login lewat nomor HP atau scan QR code. Yahya Drive akan membuat channel Telegram pribadi yang cuma bisa dilihat oleh kamu.',
    'install.s3.title': 'Mulai simpan file kamu',
    'install.s3.body': 'Tarik file ke jendela aplikasi, tekan <code>Ctrl+V</code>, atau aktifkan <strong>Settings › Drive in File Explorer</strong> supaya muncul seperti disk biasa di This PC.',
    'install.smartscreen.q': 'Kenapa Windows memunculkan peringatan "Windows protected your PC"?',
    'install.smartscreen.a': 'Yahya Drive dibuat secara mandiri dan gratis tanpa sertifikat berbayar dari Microsoft, jadi Windows biasanya memunculkan peringatan saat versi baru pertama kali dibuka. Cukup klik <strong>More info</strong> → <strong>Run anyway</strong>. Semua kode aplikasinya terbuka dan bisa dicek langsung di <a href="https://github.com/binolus/yahya-drive">GitHub</a>.',

    'sec.title': 'File kamu tetap pribadi — ini penjelasannya',
    'sec.sub': 'Karena semua data tersimpan di dalam folder Yahya Drive, berikut rincian bagian mana yang terkunci ke PC kamu dan mana yang berupa file biasa.',
    'sec.enc.badge': 'Terkunci ke akun Windows kamu',
    'sec.enc.title': 'Sesi login Telegram',
    'sec.enc.body': 'Sesi login Telegram kamu dienkripsi otomatis dan terikat ke akun Windows di komputer ini.',
    'sec.enc.l1': 'Tersimpan aman di dalam folder <code>data\\</code> dengan perlindungan bawaan Windows.',
    'sec.enc.l2': 'Jika folder ini disalin ke komputer lain, orang lain tetap tidak bisa membuka akun Telegram kamu.',
    'sec.enc.l3': 'Kamu bisa keluar dari jarak jauh kapan saja lewat aplikasi Telegram di HP (Settings → Devices).',
    'sec.plain.badge': 'File biasa di folder aplikasi',
    'sec.plain.title': 'Daftar file, pengaturan & unduhan',
    'sec.plain.body': 'Nama folder, pengaturan aplikasi, pratinjau foto, dan file yang kamu unduh disimpan sebagai file biasa supaya aplikasi tetap cepat dan gampang di-backup.',
    'sec.plain.l1': '<code>downloads\\</code> — file yang kamu simpan ke komputer',
    'sec.plain.l2': '<code>cache\\</code> — gambar pratinjau kecil agar cepat dibuka',
    'sec.plain.l3': '<code>data\\</code> — daftar folder dan pengaturan aplikasi',
    'sec.plain.l4': 'Tips: kalau ditaruh di flashdisk, sebaiknya kunci flashdisk dengan BitLocker bawaan Windows.',
    'sec.more': 'Mau baca penjelasan lengkapnya? Lihat halaman <a href="privacy.html">Privasi &amp; Data Kamu</a>.',

    'faq.title': 'Pertanyaan yang sering ditanyakan',
    'faq.q1': 'Gimana cara update tanpa kehilangan file atau login?',
    'faq.a1': 'Buka <strong>Settings › About</strong> di dalam Yahya Drive lalu klik <strong>Check for updates</strong> — kalau ada versi baru, tinggal klik <strong>Update &amp; restart</strong>. Kalau mau cara manual, tutup aplikasi dari ikon tray lalu timpa file <code>YahyaDrive.exe</code> dengan yang baru. File dan login kamu tetap aman.',
    'faq.q2': 'Apakah file di sini bisa dilihat orang lain?',
    'faq.a2': 'Tidak. Semua file disimpan di channel pribadi milik akun Telegram kamu sendiri. Yahya Drive tidak punya server tambahan, tidak ada iklan, dan tidak melacak aktivitas kamu — komputermu langsung terhubung ke Telegram.',
    'faq.q3': 'Bisa dibuka juga di HP Android, iPhone, atau Mac?',
    'faq.a3': 'Bisa banget! Pasang aplikasi resmi <a href="https://daveragos.github.io/telegrive/">Telegrive</a> di HP atau Mac lalu masuk pakai akun Telegram yang sama. Semua folder dan file kamu otomatis tersinkron.',
    'faq.q4': 'Kalau ukuran filenya lebih dari 2 GB gimana?',
    'faq.a4': 'Aman. Yahya Drive otomatis memotong file besar saat upload dan menyatukannya lagi secara otomatis saat kamu buka atau unduh — kamu tidak perlu repot melakukan apa-apa.',
    'faq.q5': 'Kenapa di File Explorer ada file di atas 50 MB yang tidak bisa dibuka?',
    'faq.a5': 'Bawaan Windows memang membatasi file di drive jaringan maksimal 50 MB. Kamu bisa langsung menaikkannya ke 4 GB lewat <strong>Settings › Drive in File Explorer › Allow files up to 4 GB</strong>, atau buka file besar langsung di jendela Yahya Drive.',

    'fb.title': 'Nemu masalah atau punya saran fitur?',
    'fb.sub': 'Punya ide biar Yahya Drive makin enak dipakai, atau ada kendala di PC kamu? Kirim laporan atau saran langsung di GitHub.',
    'fb.bug': 'Laporkan masalah',
    'fb.feat': 'Usulkan fitur',

    'foot.home': 'Beranda',
    'foot.download': 'Download',
    'foot.releases': 'Rilis',
    'foot.changelog': 'Yang baru',
    'foot.source': 'GitHub',
    'foot.issues': 'Masukan',
    'foot.privacy': 'Privasi',
    'foot.upstream': 'Telegrive',
    'foot.fine': 'Yahya Drive adalah edisi Windows gratis dan independen yang dikembangkan dari <a href="https://github.com/daveragos/telegrive">Telegrive</a> (© <span data-year>2026</span> Dawit Beyene), dikelola oleh Binolus. Tidak dibuat oleh atau berafiliasi dengan Telegram. Open source di bawah lisensi <a href="https://github.com/binolus/yahya-drive/blob/main/LICENSE">GNU GPL v3.0</a>.',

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
    'priv.p4': 'Untuk menghapus Yahya Drive dari PC, klik kanan ikonnya di tray, pilih <strong>Quit</strong>, lalu hapus folder tempat <code>YahyaDrive.exe</code> berada. Untuk keluar dari jarak jauh, buka Telegram di HP → Settings → Devices lalu hentikan sesi Yahya Drive.',

    'err.title': 'Halaman tidak ditemukan',
    'err.summary': 'Sepertinya link ini sudah tidak ada atau salah ketik. Kembali ke beranda untuk download Yahya Drive versi terbaru untuk Windows.',
    'err.home': 'Kembali ke beranda'
  };

  // Capture English defaults directly from the initial DOM so switching back is exact.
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
