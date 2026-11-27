// Yahya Drive website script. No tracking, no cookies.
// Only external request: GitHub Releases API for binolus/yahya-drive.
(function () {
  'use strict';

  var REPO = 'binolus/yahya-drive';
  var FALLBACK_VERSION = '1.0.0';
  var FALLBACK_TAG = 'v' + FALLBACK_VERSION;
  var FALLBACK_RELEASE = {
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

  function formatSize(bytes) {
    if (!bytes) return '';
    return (bytes / (1024 * 1024)).toFixed(1) + '\u00a0MB';
  }

  function applyRelease(rel) {
    $$('[data-dl="exe"]').forEach(function (a) {
      a.href = rel.exe.url;
    });
    $$('[data-version]').forEach(function (el) {
      el.textContent = rel.version;
    });
    $$('[data-size="exe"]').forEach(function (el) {
      var txt = formatSize(rel.exe.size);
      if (txt) el.textContent = txt;
    });
    $$('[data-release-link]').forEach(function (a) {
      a.href = rel.url;
    });
  }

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

  applyRelease(FALLBACK_RELEASE);

  (function fetchLatest() {
    var cached = null;
    try {
      cached = JSON.parse(store('sessionStorage', 'yahya-drive-release') || 'null');
    } catch (e) {}
    if (cached && cached.release && Date.now() - cached.at < 10 * 60 * 1000) {
      applyRelease(cached.release);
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
          store('sessionStorage', 'yahya-drive-release', JSON.stringify({
            at: Date.now(),
            release: found
          }));
          applyRelease(found);
        }
      })
      .catch(function () {})
      .then(function () { clearTimeout(timer); });
  })();

  // ── Footer year ────────────────────────────────────────────────────────

  var year = String(new Date().getFullYear());
  $$('[data-year]').forEach(function (el) { el.textContent = year; });
})();
