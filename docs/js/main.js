(() => {
  'use strict';

  const REPO = 'SofianePro208/wird-islamic-app';
  const LATEST_API_URL = `https://api.github.com/repos/${REPO}/releases/latest`;
  const FALLBACK_RELEASE_URL = `https://github.com/${REPO}/releases/latest`;
  const ALL_RELEASES_URL = `https://github.com/${REPO}/releases`;
  const THEME_STORAGE_KEY = 'wird_site_theme';
  const RELEASE_CACHE_KEY = 'wird_latest_release_v1';
  const RELEASE_CACHE_TTL_MS = 10 * 60 * 1000;

  // Enforce Western digits (0123456789) everywhere.
  function formatWesternMB(bytes) {
    if (!Number.isFinite(bytes) || bytes <= 0) return null;
    const mb = bytes / (1024 * 1024);
    return `${mb.toFixed(1)} MB`;
  }

  function formatIsoDate(isoString) {
    if (!isoString) return '';
    const date = new Date(isoString);
    if (Number.isNaN(date.getTime())) return '';
    const y = date.getUTCFullYear();
    const m = String(date.getUTCMonth() + 1).padStart(2, '0');
    const d = String(date.getUTCDate()).padStart(2, '0');
    return `${y}-${m}-${d}`;
  }

  // Toast helper
  let toastTimer = null;
  function showToast(message) {
    const el = document.getElementById('toast');
    if (!el) return;
    el.textContent = message;
    el.classList.add('show');
    window.clearTimeout(toastTimer);
    toastTimer = window.setTimeout(() => el.classList.remove('show'), 2800);
  }

  // Theme toggle (persisted + system preference)
  function initTheme() {
    const root = document.documentElement;
    const stored = (() => {
      try {
        return localStorage.getItem(THEME_STORAGE_KEY);
      } catch {
        return null;
      }
    })();

    const prefersDark = window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches;
    const initial = stored === 'light' || stored === 'dark' ? stored : prefersDark ? 'dark' : 'light';
    root.setAttribute('data-theme', initial);

    const toggleBtn = document.getElementById('theme-toggle');
    if (toggleBtn) {
      updateThemeButtonLabel(toggleBtn, initial);
      toggleBtn.addEventListener('click', () => {
        const current = root.getAttribute('data-theme') === 'dark' ? 'dark' : 'light';
        const next = current === 'dark' ? 'light' : 'dark';
        root.setAttribute('data-theme', next);
        updateThemeButtonLabel(toggleBtn, next);
        try {
          localStorage.setItem(THEME_STORAGE_KEY, next);
        } catch {
          // Ignore storage errors in private browsing.
        }
      });
    }
  }

  function updateThemeButtonLabel(btn, theme) {
    btn.setAttribute('aria-label', theme === 'dark' ? 'التبديل إلى الوضع النهاري' : 'التبديل إلى الوضع الليلي');
    btn.setAttribute('title', theme === 'dark' ? 'الوضع النهاري' : 'الوضع الليلي');
  }

  // Mobile menu drawer
  function initMobileMenu() {
    const toggle = document.getElementById('menu-toggle');
    const menu = document.getElementById('mobile-menu');
    if (!toggle || !menu) return;

    function setOpen(open) {
      menu.classList.toggle('open', open);
      toggle.setAttribute('aria-expanded', String(open));
      toggle.setAttribute('aria-label', open ? 'إغلاق القائمة' : 'فتح القائمة');
    }

    toggle.addEventListener('click', () => {
      setOpen(!menu.classList.contains('open'));
    });

    menu.querySelectorAll('a').forEach((link) => {
      link.addEventListener('click', () => setOpen(false));
    });

    document.addEventListener('keydown', (e) => {
      if (e.key === 'Escape' && menu.classList.contains('open')) {
        setOpen(false);
        toggle.focus();
      }
    });
  }

  // Interactive Feature Tabs with keyboard arrow navigation
  function initTabs() {
    const tabs = Array.from(document.querySelectorAll('[role="tab"]'));
    const panels = Array.from(document.querySelectorAll('[role="tabpanel"]'));
    if (!tabs.length) return;

    function activate(tab) {
      const targetId = tab.getAttribute('aria-controls');
      tabs.forEach((t) => {
        const selected = t === tab;
        t.setAttribute('aria-selected', String(selected));
        t.setAttribute('tabindex', selected ? '0' : '-1');
      });
      panels.forEach((panel) => {
        const isMatch = panel.id === targetId;
        panel.classList.toggle('active', isMatch);
        panel.hidden = !isMatch;
      });
    }

    tabs.forEach((tab, index) => {
      tab.addEventListener('click', () => activate(tab));
      tab.addEventListener('keydown', (e) => {
        let nextIndex = -1;
        if (e.key === 'ArrowLeft') nextIndex = (index + 1) % tabs.length;
        if (e.key === 'ArrowRight') nextIndex = (index - 1 + tabs.length) % tabs.length;
        if (e.key === 'Home') nextIndex = 0;
        if (e.key === 'End') nextIndex = tabs.length - 1;
        if (nextIndex !== -1) {
          e.preventDefault();
          activate(tabs[nextIndex]);
          tabs[nextIndex].focus();
        }
      });
    });
  }

  // Accessible Accordion FAQ
  function initFaq() {
    const items = Array.from(document.querySelectorAll('.faq-item'));
    items.forEach((item) => {
      const trigger = item.querySelector('.faq-trigger');
      if (!trigger) return;
      trigger.addEventListener('click', () => {
        const isOpen = item.classList.contains('open');
        items.forEach((other) => {
          if (other !== item) {
            other.classList.remove('open');
            other.querySelector('.faq-trigger')?.setAttribute('aria-expanded', 'false');
          }
        });
        item.classList.toggle('open', !isOpen);
        trigger.setAttribute('aria-expanded', String(!isOpen));
      });
    });
  }

  // Scroll Reveal with prefers-reduced-motion respect
  function initReveal() {
    const els = document.querySelectorAll('.reveal');
    if (!els.length) return;
    const reduced = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    if (reduced || !('IntersectionObserver' in window)) {
      els.forEach((el) => el.classList.add('visible'));
      return;
    }

    const observer = new IntersectionObserver(
      (entries, obs) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            entry.target.classList.add('visible');
            obs.unobserve(entry.target);
          }
        });
      },
      { threshold: 0.12, rootMargin: '0px 0px -36px 0px' }
    );

    els.forEach((el) => observer.observe(el));
  }

  // Live Prayer Preview Mockup (Dynamic Sky + Ticking Countdown in Western digits)
  function initMockupClock() {
    const card = document.getElementById('mock-prayer-card');
    const nameEl = document.getElementById('mock-next-name');
    const countdownEl = document.getElementById('mock-countdown');
    const clockEl = document.getElementById('mock-statusbar-time');
    if (!card || !nameEl || !countdownEl) return;

    // Representative Algiers schedule for visual preview inside phone mockup.
    const schedule = [
      { key: 'fajr', label: 'الفجر', hour: 6, min: 12 },
      { key: 'dhuhr', label: 'الظهر', hour: 12, min: 52 },
      { key: 'asr', label: 'العصر', hour: 15, min: 28 },
      { key: 'maghrib', label: 'المغرب', hour: 17, min: 48 },
      { key: 'isha', label: 'العشاء', hour: 19, min: 18 },
    ];

    function update() {
      const now = new Date();
      if (clockEl) {
        clockEl.textContent = `${String(now.getHours()).padStart(2, '0')}:${String(now.getMinutes()).padStart(2, '0')}`;
      }

      const h = now.getHours();
      let sky = 'day';
      if (h >= 4 && h < 7) sky = 'dawn';
      else if (h >= 16 && h < 19) sky = 'sunset';
      else if (h >= 19 || h < 4) sky = 'night';
      card.setAttribute('data-sky', sky);

      let next = null;
      for (const slot of schedule) {
        const t = new Date(now);
        t.setHours(slot.hour, slot.min, 0, 0);
        if (t > now) {
          next = { ...slot, time: t };
          break;
        }
      }
      if (!next) {
        const t = new Date(now);
        t.setDate(t.getDate() + 1);
        t.setHours(schedule[0].hour, schedule[0].min, 0, 0);
        next = { ...schedule[0], time: t };
      }

      const diffSec = Math.max(0, Math.floor((next.time - now) / 1000));
      const hh = String(Math.floor(diffSec / 3600)).padStart(2, '0');
      const mm = String(Math.floor((diffSec % 3600) / 60)).padStart(2, '0');
      const ss = String(diffSec % 60).padStart(2, '0');

      nameEl.textContent = next.label;
      countdownEl.textContent = `${hh}:${mm}:${ss}`;

      card.querySelectorAll('.mock-slot').forEach((slotEl) => {
        slotEl.classList.toggle('active', slotEl.getAttribute('data-prayer') === next.key);
      });
    }

    update();
    window.setInterval(update, 1000);
  }

  // Dynamic GitHub Release loader with safe caching & fallback
  function readCachedRelease() {
    try {
      const raw = sessionStorage.getItem(RELEASE_CACHE_KEY);
      if (!raw) return null;
      const parsed = JSON.parse(raw);
      if (!parsed || Date.now() - parsed.ts > RELEASE_CACHE_TTL_MS) return null;
      return parsed.data;
    } catch {
      return null;
    }
  }

  function writeCachedRelease(data) {
    try {
      sessionStorage.setItem(RELEASE_CACHE_KEY, JSON.stringify({ ts: Date.now(), data }));
    } catch {
      // Ignore storage errors.
    }
  }

  function applyReleaseData(release) {
    if (!release || !release.tag_name) return;

    const version = String(release.tag_name);
    const published = formatIsoDate(release.published_at);
    const assets = Array.isArray(release.assets) ? release.assets : [];

    const arm64 = assets.find((a) => a.name === 'app-arm64-v8a-release.apk');
    const universal = assets.find((a) => a.name === 'app-release.apk');
    const iosIpa = assets.find((a) => typeof a.name === 'string' && a.name.toLowerCase().endsWith('.ipa'));
    const checksums = assets.find((a) => a.name === 'SHA256SUMS.txt');

    const versionBadge = document.getElementById('release-version-badge');
    if (versionBadge) versionBadge.textContent = version;

    function appendLtrSpan(parent, text) {
      const span = document.createElement('span');
      span.className = 'ltr-inline';
      span.textContent = text;
      parent.appendChild(span);
    }

    const dateEl = document.getElementById('release-date');
    if (dateEl && published) {
      dateEl.textContent = 'نُشر في ';
      appendLtrSpan(dateEl, published);
    }

    const dlVersion = document.getElementById('dl-version-label');
    if (dlVersion) {
      dlVersion.textContent = 'أحدث إصدار: ';
      appendLtrSpan(dlVersion, version);
      if (published) {
        dlVersion.appendChild(document.createTextNode(' ('));
        appendLtrSpan(dlVersion, published);
        dlVersion.appendChild(document.createTextNode(')'));
      }
    }

    const armSizeText = arm64 ? formatWesternMB(arm64.size) : null;
    const uniSizeText = universal ? formatWesternMB(universal.size) : null;
    const iosSizeText = iosIpa ? formatWesternMB(iosIpa.size) : null;

    if (arm64 && arm64.browser_download_url) {
      document.querySelectorAll('[data-dl="arm64"]').forEach((el) => {
        el.setAttribute('href', arm64.browser_download_url);
      });
    }

    if (armSizeText) {
      document.querySelectorAll('[data-size="arm64"]').forEach((el) => {
        el.textContent = armSizeText;
      });
      const statSize = document.getElementById('stat-apk-size');
      if (statSize) statSize.textContent = `~${Math.round(arm64.size / (1024 * 1024))} MB`;
      const heroSub = document.getElementById('hero-dl-subtext');
      if (heroSub) {
        heroSub.textContent = 'المُوصى به • ';
        appendLtrSpan(heroSub, version);
        heroSub.appendChild(document.createTextNode(' • '));
        appendLtrSpan(heroSub, armSizeText);
      }
    }

    if (universal && universal.browser_download_url) {
      document.querySelectorAll('[data-dl="universal"]').forEach((el) => {
        el.setAttribute('href', universal.browser_download_url);
      });
    }
    if (uniSizeText) {
      document.querySelectorAll('[data-size="universal"]').forEach((el) => {
        el.textContent = uniSizeText;
      });
    }

    if (iosIpa && iosIpa.browser_download_url) {
      document.querySelectorAll('[data-dl="ios"]').forEach((el) => {
        el.setAttribute('href', iosIpa.browser_download_url);
      });
    }
    if (iosSizeText) {
      document.querySelectorAll('[data-size="ios"]').forEach((el) => {
        el.textContent = iosSizeText;
      });
    }

    if (checksums && checksums.browser_download_url) {
      document.querySelectorAll('[data-dl="checksums"]').forEach((el) => {
        el.setAttribute('href', checksums.browser_download_url);
      });
    }

    document.querySelectorAll('[data-dl="latest-page"]').forEach((el) => {
      el.setAttribute('href', release.html_url || FALLBACK_RELEASE_URL);
    });
    document.querySelectorAll('[data-dl="all-releases"]').forEach((el) => {
      el.setAttribute('href', ALL_RELEASES_URL);
    });
  }

  async function initLatestRelease() {
    const cached = readCachedRelease();
    if (cached) {
      applyReleaseData(cached);
      return;
    }

    const controller = new AbortController();
    const timer = window.setTimeout(() => controller.abort(), 7000);

    try {
      const res = await fetch(LATEST_API_URL, {
        headers: { Accept: 'application/vnd.github+json' },
        signal: controller.signal,
      });
      window.clearTimeout(timer);
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      const data = await res.json();
      writeCachedRelease(data);
      applyReleaseData(data);
    } catch {
      window.clearTimeout(timer);
      // Graceful fallback keeps every download link working via releases/latest.
      const note = document.getElementById('release-status-note');
      if (note) {
        note.textContent = 'تتم الإحالة حالياً إلى صفحة أحدث إصدار على GitHub للتحميل المباشر.';
      }
    }
  }

  // Share button (Web Share API with automatic clipboard fallback + Toast)
  async function copyText(text) {
    if (navigator.clipboard && window.isSecureContext) {
      await navigator.clipboard.writeText(text);
      return true;
    }
    const ta = document.createElement('textarea');
    ta.value = text;
    ta.setAttribute('readonly', '');
    ta.style.position = 'fixed';
    ta.style.opacity = '0';
    document.body.appendChild(ta);
    ta.select();
    const ok = document.execCommand('copy');
    document.body.removeChild(ta);
    return ok;
  }

  function initShareAndCopy() {
    const shareBtns = document.querySelectorAll('[data-action="share"]');
    shareBtns.forEach((btn) => {
      btn.addEventListener('click', async () => {
        const shareUrl = window.location.href.split('#')[0];
        const shareData = {
          title: 'تطبيق وِرد — تطبيق إسلامي شامل',
          text: 'وِرد: قرآن كريم، مواقيت صلاة دقيقة، قبلة، وأذكار — 100% بدون إنترنت وبلا إعلانات.',
          url: shareUrl,
        };
        if (navigator.share) {
          try {
            await navigator.share(shareData);
            return;
          } catch (err) {
            if (err && err.name === 'AbortError') return;
          }
        }
        try {
          await copyText(shareUrl);
          showToast('تم نسخ رابط التطبيق بنجاح — يمكنك مشاركته الآن.');
        } catch {
          showToast('تعذّر نسخ الرابط تلقائياً. يرجى نسخه من شريط العنوان.');
        }
      });
    });

    const copyShaBtn = document.getElementById('copy-sha-cmd');
    if (copyShaBtn) {
      copyShaBtn.addEventListener('click', async () => {
        try {
          await copyText('sha256sum -c SHA256SUMS.txt');
          showToast('تم نسخ أمر التحقق من بصمة الملف.');
        } catch {
          showToast('تعذّر نسخ الأمر تلقائياً.');
        }
      });
    }
  }

  function initYear() {
    const yearEl = document.getElementById('current-year');
    if (yearEl) {
      yearEl.textContent = String(new Date().getFullYear());
    }
  }

  document.addEventListener('DOMContentLoaded', () => {
    initTheme();
    initMobileMenu();
    initTabs();
    initFaq();
    initReveal();
    initMockupClock();
    initShareAndCopy();
    initYear();
    initLatestRelease();
  });
})();
