(() => {
  'use strict';

  const byId = (id) => document.getElementById(id);

  const els = {
    gateView: byId('gateView'),
    dashboardView: byId('dashboardView'),
    gateNodeVersion: byId('gateNodeVersion'),
    gateNodeRegion: byId('gateNodeRegion'),
    gateNodeUptime: byId('gateNodeUptime'),
    gateOAuthReady: byId('gateOAuthReady'),
    gateConfigWarn: byId('gateConfigWarn'),
    gateError: byId('gateError'),
    loginForm: byId('loginForm'),
    passcodeInput: byId('passcodeInput'),
    togglePassBtn: byId('togglePassBtn'),
    capsHint: byId('capsHint'),
    loginSubmitBtn: byId('loginSubmitBtn'),

    globalQuickSearch: byId('globalQuickSearch'),
    mobileNavMenuBtn: byId('mobileNavMenuBtn'),
    mobileNavDrawer: byId('mobileNavDrawer'),
    mobileQuickSearch: byId('mobileQuickSearch'),
    mobileLogoutAction: byId('mobileLogoutAction'),
    topSyncBtn: byId('topSyncBtn'),
    breadcrumbPage: byId('breadcrumbPage'),
    serverMetaLine: byId('serverMetaLine'),
    lastSyncText: byId('lastSyncText'),
    refreshIntervalSelect: byId('refreshIntervalSelect'),
    logoutBtn: byId('logoutBtn'),
    dashBanner: byId('dashBanner'),

    sseOverviewMeta: byId('sseOverviewMeta'),
    runtimeArchLabel: byId('runtimeArchLabel'),
    kpiOAuthChip: byId('kpiOAuthChip'),
    memGaugeCircle: byId('memGaugeCircle'),
    memGaugePct: byId('memGaugePct'),
    memHeapLabel: byId('memHeapLabel'),
    memHeapBar: byId('memHeapBar'),
    memRssLabel: byId('memRssLabel'),
    memRssBar: byId('memRssBar'),
    cacheBarLabel: byId('cacheBarLabel'),
    cacheBarFill: byId('cacheBarFill'),
    sparkMeta: byId('sparkMeta'),
    sparkAreaPath: byId('sparkAreaPath'),
    sparkLinePath: byId('sparkLinePath'),
    activityFeedWrap: byId('activityFeedWrap'),
    quickFlushCacheBtn: byId('quickFlushCacheBtn'),
    quickSyncDiskBtn: byId('quickSyncDiskBtn'),
    quickExportDbBtn: byId('quickExportDbBtn'),

    kpiUptime: byId('kpiUptime'),
    kpiUptimeSub: byId('kpiUptimeSub'),
    kpiClients: byId('kpiClients'),
    kpiClientsSub: byId('kpiClientsSub'),
    kpiUsers: byId('kpiUsers'),
    kpiOAuthState: byId('kpiOAuthState'),
    kpiRooms: byId('kpiRooms'),
    kpiRoomsSub: byId('kpiRoomsSub'),
    versionBarsWrap: byId('versionBarsWrap'),
    iconBarsWrap: byId('iconBarsWrap'),

    updateSavedMeta: byId('updateSavedMeta'),
    relPanelApk: byId('relPanel-apk'),
    relPanelPush: byId('relPanel-push'),
    updateForm: byId('updateForm'),
    latestVersionInput: byId('latestVersionInput'),
    latestBuildInput: byId('latestBuildInput'),
    apkUrlInput: byId('apkUrlInput'),
    updateTitleInput: byId('updateTitleInput'),
    updateMessageInput: byId('updateMessageInput'),
    forceUpdateInput: byId('forceUpdateInput'),
    announcementEnabledInput: byId('announcementEnabledInput'),
    announcementTitleInput: byId('announcementTitleInput'),
    announcementMsgInput: byId('announcementMsgInput'),
    saveUpdateBtn: byId('saveUpdateBtn'),
    resetUpdateBtn: byId('resetUpdateBtn'),

    sseClientsBadge: byId('sseClientsBadge'),
    pushNotifForm: byId('pushNotifForm'),
    notifTypeSelect: byId('notifTypeSelect'),
    notifVersionInput: byId('notifVersionInput'),
    notifTitleInput: byId('notifTitleInput'),
    notifBodyInput: byId('notifBodyInput'),
    notifApkUrlInput: byId('notifApkUrlInput'),
    sendNotifBtn: byId('sendNotifBtn'),
    previewOsNotifTitle: byId('previewOsNotifTitle'),
    previewOsNotifBody: byId('previewOsNotifBody'),
    previewBannerBox: byId('previewBannerBox'),
    previewAnnouncementTitle: byId('previewAnnouncementTitle'),
    previewAnnouncementMsg: byId('previewAnnouncementMsg'),
    previewVerBadge: byId('previewVerBadge'),
    previewTitleText: byId('previewTitleText'),
    previewBodyText: byId('previewBodyText'),
    previewUrlText: byId('previewUrlText'),
    previewCtaBtn: byId('previewCtaBtn'),
    previewForceTag: byId('previewForceTag'),
    notifFilterSelect: byId('notifFilterSelect'),
    notifCountBadge: byId('notifCountBadge'),
    notifTableWrap: byId('notifTableWrap'),

    cleanupRoomsBtn: byId('cleanupRoomsBtn'),
    pinStatusBadge: byId('pinStatusBadge'),
    pinNoteForm: byId('pinNoteForm'),
    pinTitleInput: byId('pinTitleInput'),
    pinTextInput: byId('pinTextInput'),
    savePinBtn: byId('savePinBtn'),
    clearPinBtn: byId('clearPinBtn'),
    pinLiveTitle: byId('pinLiveTitle'),
    pinLiveText: byId('pinLiveText'),
    commActiveRoomsNum: byId('commActiveRoomsNum'),
    commTotalChatNum: byId('commTotalChatNum'),
    commReportsNum: byId('commReportsNum'),
    commPanelRooms: byId('commPanel-rooms'),
    commPanelChat: byId('commPanel-chat'),
    commPanelReports: byId('commPanel-reports'),
    roomsCountBadge: byId('roomsCountBadge'),
    globalChatCountBadge: byId('globalChatCountBadge'),
    reportsCountBadge: byId('reportsCountBadge'),
    commSearchInput: byId('commSearchInput'),
    roomsTableWrap: byId('roomsTableWrap'),
    globalChatTableWrap: byId('globalChatTableWrap'),
    reportsTableWrap: byId('reportsTableWrap'),

    dbFlushCacheBtn: byId('dbFlushCacheBtn'),
    dbSyncDiskBtn: byId('dbSyncDiskBtn'),
    dbExportBtn: byId('dbExportBtn'),
    dbDataDirLine: byId('dbDataDirLine'),
    dbStorageTotalBadge: byId('dbStorageTotalBadge'),
    dbHealthTableWrap: byId('dbHealthTableWrap'),
    usersCountBadge: byId('usersCountBadge'),
    userSearchInput: byId('userSearchInput'),
    userSortSelect: byId('userSortSelect'),
    usersTableWrap: byId('usersTableWrap'),

    diagTestLatencyBtn: byId('diagTestLatencyBtn'),
    diagLatencyValue: byId('diagLatencyValue'),
    diagApiAuthState: byId('diagApiAuthState'),
    diagOAuthDocsState: byId('diagOAuthDocsState'),
    diagCopyCallbackBtn: byId('diagCopyCallbackBtn'),
    diagCallbackUrl: byId('diagCallbackUrl'),
    routesCountBadge: byId('routesCountBadge'),
    routeSearchInput: byId('routeSearchInput'),
    routeMethodFilter: byId('routeMethodFilter'),
    routesTableWrap: byId('routesTableWrap')
  };

  const PAGE_TITLES = {
    overview: 'Ikhtisar Sistem',
    releases: 'Rilis APK & Push OS',
    community: 'Komunitas & Moderasi',
    data: 'Database & Pengguna',
    diagnostics: 'Diagnostik & Endpoint REST'
  };

  const subNavBtns = Array.from(document.querySelectorAll('.sl-subnav-btn[data-page]'));
  const pageViews = Array.from(document.querySelectorAll('.page-view'));
  const releaseTabBtns = Array.from(document.querySelectorAll('.seg-btn[data-reltab]'));
  const communityTabBtns = Array.from(document.querySelectorAll('.seg-btn[data-commtab]'));

  // Ephemeral credential kept strictly in runtime memory (no Web Storage / Cookies).
  let adminPasscode = '';
  let pollTimer = null;
  let formHydrated = false;
  let pinHydrated = false;
  let activePage = 'overview';
  let activeReleaseTab = 'apk';
  let activeCommunityTab = 'rooms';

  let latestOverview = null;
  let cachedNotifications = [];
  let cachedUsers = [];
  let cachedRoutes = [];
  let routesLoaded = false;
  let nodeInfoSnapshot = null;
  const telemetryHistory = [];

  function safeHttpUrl(raw) {
    const val = String(raw || '').trim();
    if (!val) return '';
    try {
      const parsed = new URL(val);
      return (parsed.protocol === 'https:' || parsed.protocol === 'http:') ? parsed.toString() : '';
    } catch {
      return '';
    }
  }

  function formatUptime(sec) {
    const s = Math.max(0, Number(sec) || 0);
    const d = Math.floor(s / 86400);
    const h = Math.floor((s % 86400) / 3600);
    const m = Math.floor((s % 3600) / 60);
    if (d > 0) return `${d}h ${h}j ${m}m`;
    if (h > 0) return `${h}j ${m}m`;
    return `${m}m ${s % 60}d`;
  }

  function formatBytes(bytes) {
    const n = Math.max(0, Number(bytes) || 0);
    if (n < 1024) return `${n} B`;
    if (n < 1048576) return `${(n / 1024).toFixed(1)} KB`;
    return `${(n / 1048576).toFixed(2)} MB`;
  }

  function formatTime(value) {
    if (!value) return '-';
    const d = new Date(value);
    if (Number.isNaN(d.getTime())) return '-';
    return d.toLocaleString('id-ID', {
      day: '2-digit',
      month: 'short',
      hour: '2-digit',
      minute: '2-digit'
    });
  }

  function showNotice(el, message, kind) {
    if (!el) return;
    if (!message) {
      el.classList.add('hidden');
      el.textContent = '';
      return;
    }
    el.className = `notice ${kind || ''}`.trim();
    el.textContent = message;
  }

  function showAuthNotice(el, message, kind) {
    if (!el) return;
    if (!message) {
      el.classList.add('hidden');
      el.textContent = '';
      return;
    }
    el.className = `auth-notice ${kind || 'error'}`.trim();
    el.textContent = message;
  }

  function clearNode(node) {
    if (!node) return;
    while (node.firstChild) node.removeChild(node.firstChild);
  }

  function appendCell(row, text, className) {
    const td = document.createElement('td');
    if (className) td.className = className;
    td.textContent = String(text ?? '');
    row.appendChild(td);
    return td;
  }

  function buildEmptyState(text, actionLabel, onAction) {
    const box = document.createElement('div');
    box.className = 'empty-state';
    const ns = 'http://www.w3.org/2000/svg';
    const icon = document.createElementNS(ns, 'svg');
    icon.setAttribute('viewBox', '0 0 24 24');
    icon.setAttribute('fill', 'none');
    icon.setAttribute('stroke', 'currentColor');
    icon.setAttribute('stroke-width', '1.75');
    icon.setAttribute('stroke-linecap', 'round');
    icon.setAttribute('stroke-linejoin', 'round');
    icon.setAttribute('aria-hidden', 'true');
    const c = document.createElementNS(ns, 'circle');
    c.setAttribute('cx', '12');
    c.setAttribute('cy', '12');
    c.setAttribute('r', '9');
    const l1 = document.createElementNS(ns, 'line');
    l1.setAttribute('x1', '12');
    l1.setAttribute('y1', '8');
    l1.setAttribute('x2', '12');
    l1.setAttribute('y2', '12');
    const l2 = document.createElementNS(ns, 'line');
    l2.setAttribute('x1', '12');
    l2.setAttribute('y1', '16');
    l2.setAttribute('x2', '12.01');
    l2.setAttribute('y2', '16');
    icon.appendChild(c);
    icon.appendChild(l1);
    icon.appendChild(l2);
    box.appendChild(icon);

    const msg = document.createElement('div');
    msg.textContent = text;
    box.appendChild(msg);
    if (actionLabel && typeof onAction === 'function') {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'btn btn-sm';
      btn.style.marginTop = '8px';
      btn.textContent = actionLabel;
      btn.addEventListener('click', onAction);
      box.appendChild(btn);
    }
    return box;
  }

  function buildTableShell(headers, numericIndices = []) {
    const table = document.createElement('table');
    const thead = document.createElement('thead');
    const headRow = document.createElement('tr');
    headers.forEach((h, idx) => {
      const th = document.createElement('th');
      th.textContent = h;
      if (numericIndices.includes(idx)) th.style.textAlign = 'right';
      headRow.appendChild(th);
    });
    thead.appendChild(headRow);
    table.appendChild(thead);
    const tbody = document.createElement('tbody');
    table.appendChild(tbody);
    return { table, tbody };
  }

  function createTag(text, tone) {
    const span = document.createElement('span');
    span.className = tone ? `sl-tag ${tone}` : 'sl-tag';
    span.textContent = String(text || '');
    return span;
  }

  function closeMobileDrawer() {
    if (els.mobileNavDrawer) els.mobileNavDrawer.classList.add('hidden');
    if (els.mobileNavMenuBtn) els.mobileNavMenuBtn.setAttribute('aria-expanded', 'false');
  }

  function switchPage(nextPage, syncHash = true) {
    if (!PAGE_TITLES[nextPage]) nextPage = 'overview';
    activePage = nextPage;
    closeMobileDrawer();
    if (syncHash && window.location.hash !== `#${nextPage}`) {
      try {
        window.history.replaceState(null, '', `#${nextPage}`);
      } catch {
        // ignore hash restriction
      }
    }
    els.breadcrumbPage.textContent = PAGE_TITLES[nextPage];

    subNavBtns.forEach((btn) => {
      btn.classList.toggle('active', btn.dataset.page === nextPage);
    });
    pageViews.forEach((sec) => {
      sec.classList.toggle('hidden', sec.id !== `page-${nextPage}`);
    });

    if (nextPage === 'diagnostics' && adminPasscode && !routesLoaded) {
      loadRoutesInspector();
    }
  }

  function switchReleaseTab(nextTab) {
    activeReleaseTab = nextTab === 'push' ? 'push' : 'apk';
    releaseTabBtns.forEach((btn) => {
      btn.classList.toggle('active', btn.dataset.reltab === activeReleaseTab);
    });
    els.relPanelApk.classList.toggle('hidden', activeReleaseTab !== 'apk');
    els.relPanelPush.classList.toggle('hidden', activeReleaseTab !== 'push');
  }

  function switchCommunityTab(nextTab) {
    activeCommunityTab = ['rooms', 'chat', 'reports'].includes(nextTab) ? nextTab : 'rooms';
    communityTabBtns.forEach((btn) => {
      btn.classList.toggle('active', btn.dataset.commtab === activeCommunityTab);
    });
    els.commPanelRooms.classList.toggle('hidden', activeCommunityTab !== 'rooms');
    els.commPanelChat.classList.toggle('hidden', activeCommunityTab !== 'chat');
    els.commPanelReports.classList.toggle('hidden', activeCommunityTab !== 'reports');
  }

  subNavBtns.forEach((btn) => {
    btn.addEventListener('click', () => switchPage(btn.dataset.page));
  });
  document.querySelectorAll('[data-page-link]').forEach((a) => {
    a.addEventListener('click', (ev) => {
      ev.preventDefault();
      switchPage(a.dataset.pageLink);
    });
  });
  releaseTabBtns.forEach((btn) => {
    btn.addEventListener('click', () => switchReleaseTab(btn.dataset.reltab));
  });
  communityTabBtns.forEach((btn) => {
    btn.addEventListener('click', () => switchCommunityTab(btn.dataset.commtab));
  });

  if (els.mobileNavMenuBtn && els.mobileNavDrawer) {
    els.mobileNavMenuBtn.addEventListener('click', () => {
      const opening = els.mobileNavDrawer.classList.contains('hidden');
      els.mobileNavDrawer.classList.toggle('hidden', !opening);
      els.mobileNavMenuBtn.setAttribute('aria-expanded', opening ? 'true' : 'false');
      if (opening && els.mobileQuickSearch) {
        setTimeout(() => els.mobileQuickSearch.focus(), 40);
      }
    });
  }

  window.addEventListener('hashchange', () => {
    const hash = window.location.hash.replace(/^#/, '');
    if (PAGE_TITLES[hash]) switchPage(hash, false);
  });

  // Solare "/" shortcut for quick search jump & cross-page filter sync
  document.addEventListener('keydown', (ev) => {
    if (ev.key === 'Escape') closeMobileDrawer();
    if (ev.key !== '/' || !adminPasscode) return;
    const tag = (document.activeElement?.tagName || '').toLowerCase();
    if (tag === 'input' || tag === 'textarea' || tag === 'select') return;
    ev.preventDefault();
    if (els.globalQuickSearch) {
      els.globalQuickSearch.focus();
      els.globalQuickSearch.select();
    }
  });

  function runQuickSearch(rawQuery) {
    const q = String(rawQuery || '').trim().toLowerCase();
    if (!q) return;
    closeMobileDrawer();
    if (q.startsWith('/api') || q.includes('route') || q.includes('diag') || q.includes('oauth')) {
      els.routeSearchInput.value = q;
      switchPage('diagnostics');
      renderRoutesTable();
    } else if (q.includes('user') || q.includes('@') || q.includes('pengguna') || q.includes('db') || q.includes('json')) {
      els.userSearchInput.value = q;
      switchPage('data');
      renderUsersTable(cachedUsers);
    } else if (q.includes('apk') || q.includes('push') || q.includes('rilis') || q.includes('notif')) {
      switchPage('releases');
    } else if (q.includes('ruang') || q.includes('chat') || q.includes('obrolan') || q.includes('lapor')) {
      els.commSearchInput.value = q;
      switchPage('community');
      if (latestOverview) {
        renderRoomsTable(latestOverview.listenTogether?.rooms);
        renderGlobalChatTable(latestOverview.globalChat?.recentMessages);
        renderReportsTable(latestOverview.reports);
      }
    } else {
      els.commSearchInput.value = q;
      els.userSearchInput.value = q;
      els.routeSearchInput.value = q;
      if (activePage === 'community' && latestOverview) {
        renderRoomsTable(latestOverview.listenTogether?.rooms);
        renderGlobalChatTable(latestOverview.globalChat?.recentMessages);
        renderReportsTable(latestOverview.reports);
      } else if (activePage === 'data') {
        renderUsersTable(cachedUsers);
      } else if (activePage === 'diagnostics') {
        renderRoutesTable();
      } else {
        switchPage('data');
        renderUsersTable(cachedUsers);
      }
    }
  }

  [els.globalQuickSearch, els.mobileQuickSearch].forEach((input) => {
    if (!input) return;
    input.addEventListener('keydown', (ev) => {
      if (ev.key !== 'Enter') return;
      runQuickSearch(input.value);
    });
  });

  /* =========================================================
     OVERVIEW TELEMETRY METERS, GAUGE, SPARKLINE & FEED
     ========================================================= */
  function renderMemoryAndCache(server) {
    const heapUsed = Math.max(0, Number(server.memoryMb) || 0);
    const heapTotal = Math.max(heapUsed, Number(server.heapTotalMb) || 1);
    const rss = Math.max(heapUsed, Number(server.rssMb) || 0);
    const heapPct = Math.min(100, Math.round((heapUsed / heapTotal) * 100));

    const circumference = 389.56;
    const offset = circumference - (circumference * heapPct) / 100;
    els.memGaugeCircle.setAttribute('stroke-dashoffset', offset.toFixed(2));
    els.memGaugeCircle.setAttribute('stroke', heapPct >= 90 ? '#ef4444' : '#f26419');
    els.memGaugePct.textContent = `${heapPct}%`;

    els.memHeapLabel.textContent = `${heapUsed.toFixed(1)} / ${heapTotal.toFixed(1)} MB`;
    els.memHeapBar.style.width = `${Math.max(2, heapPct)}%`;

    const rssRatio = Math.min(100, Math.round((rss / Math.max(rss, 512)) * 100));
    els.memRssLabel.textContent = `${rss.toFixed(1)} MB`;
    els.memRssBar.style.width = `${Math.max(2, rssRatio)}%`;

    const cache = server.cache || {};
    const cSize = Number(cache.size) || 0;
    const cMax = Math.max(1, Number(cache.maxEntries) || 500);
    const cPct = Math.min(100, Math.round((cSize / cMax) * 100));
    els.cacheBarLabel.textContent = `${cSize} / ${cMax} · Hit ${cache.hitRate || '0%'}`;
    els.cacheBarFill.style.width = `${Math.max(2, cPct)}%`;
  }

  function pushTelemetrySample(server, clients) {
    const heap = Number(server.memoryMb) || 0;
    const active = Number(clients.active15m) || 0;
    telemetryHistory.push({ heap, active, ts: Date.now() });
    if (telemetryHistory.length > 24) telemetryHistory.shift();

    if (telemetryHistory.length === 1) {
      els.sparkMeta.textContent = `Sampel awal: ${heap.toFixed(1)} MB · ${active} klien aktif`;
      els.sparkLinePath.setAttribute('d', 'M 0 28 L 600 28');
      els.sparkAreaPath.setAttribute('d', 'M 0 28 L 600 28 L 600 46 L 0 46 Z');
      return;
    }

    const heaps = telemetryHistory.map((p) => p.heap);
    const minH = Math.max(0, Math.min(...heaps) - 2);
    const maxH = Math.max(minH + 4, Math.max(...heaps) + 2);
    const w = 600;
    const h = 42;
    const coords = telemetryHistory.map((p, idx) => {
      const x = (idx / (telemetryHistory.length - 1)) * w;
      const y = h - ((p.heap - minH) / (maxH - minH)) * 34 - 4;
      return [Number(x.toFixed(1)), Number(y.toFixed(1))];
    });

    const lineD = coords.map((pt, i) => `${i === 0 ? 'M' : 'L'} ${pt[0]} ${pt[1]}`).join(' ');
    const areaD = `${lineD} L ${w} 46 L 0 46 Z`;
    els.sparkLinePath.setAttribute('d', lineD);
    els.sparkAreaPath.setAttribute('d', areaD);
    els.sparkMeta.textContent = `${telemetryHistory.length} sampel · ${minH.toFixed(1)}–${maxH.toFixed(1)} MB`;
  }

  function renderDistributionBars(container, mapObj, emptyMsg, isSoft) {
    clearNode(container);
    const entries = Object.entries(mapObj || {}).sort((a, b) => Number(b[1]) - Number(a[1]));
    if (entries.length === 0) {
      container.appendChild(buildEmptyState(emptyMsg));
      return;
    }
    const total = entries.reduce((sum, [, count]) => sum + Math.max(0, Number(count) || 0), 0) || 1;
    entries.slice(0, 8).forEach(([label, count]) => {
      const num = Math.max(0, Number(count) || 0);
      const pct = Math.round((num / total) * 100);

      const item = document.createElement('div');
      const head = document.createElement('div');
      head.className = 'meter-head';

      const nameSpan = document.createElement('span');
      nameSpan.className = 'mono';
      nameSpan.style.fontSize = '12.5px';
      nameSpan.style.color = 'var(--sl-text)';
      nameSpan.textContent = label;

      const valSpan = document.createElement('span');
      valSpan.className = 'mono';
      valSpan.style.fontSize = '12px';
      valSpan.style.color = 'var(--sl-text-2)';
      valSpan.textContent = `${num} (${pct}%)`;

      head.appendChild(nameSpan);
      head.appendChild(valSpan);

      const track = document.createElement('div');
      track.className = 'meter-track';
      const fill = document.createElement('div');
      fill.className = isSoft ? 'meter-fill soft' : 'meter-fill';
      fill.style.width = `${Math.max(2, pct)}%`;
      track.appendChild(fill);

      item.appendChild(head);
      item.appendChild(track);
      container.appendChild(item);
    });
  }

  function renderActivityFeed(data) {
    clearNode(els.activityFeedWrap);
    const events = [];

    const rooms = Array.isArray(data.listenTogether?.rooms) ? data.listenTogether.rooms : [];
    rooms.slice(0, 3).forEach((r) => {
      events.push({
        ts: Number(r.updatedAt) || 0,
        title: `Ruang ${r.roomCode}: ${r.name || r.hostName}`,
        desc: r.trackTitle ? `Memutar ${r.trackTitle} · ${r.memberCount || 0} pendengar` : `${r.memberCount || 0} anggota terhubung`,
        page: 'community'
      });
    });

    const notifs = Array.isArray(data.notifications) ? data.notifications : [];
    notifs.slice(0, 2).forEach((n) => {
      events.push({
        ts: Number(n.createdAt) || 0,
        title: `Siaran Push (${n.type || 'info'}): ${n.title}`,
        desc: n.body || 'Terkirim ke perangkat Android',
        page: 'releases'
      });
    });

    const reports = Array.isArray(data.reports) ? data.reports : [];
    reports.slice(0, 2).forEach((rep) => {
      events.push({
        ts: Number(rep.createdAt) || 0,
        title: `Laporan Obrolan: ${rep.reason || 'Perlu peninjauan'}`,
        desc: rep.messagePreview || rep.messageId || '-',
        page: 'community'
      });
    });

    events.sort((a, b) => b.ts - a.ts);
    const trimmed = events.slice(0, 5);

    if (trimmed.length === 0) {
      els.activityFeedWrap.appendChild(
        buildEmptyState('Belum ada aktivitas ruang, siaran push, atau laporan baru.', 'Buat Siaran Push', () => {
          switchPage('releases');
          switchReleaseTab('push');
        })
      );
      return;
    }

    trimmed.forEach((ev) => {
      const row = document.createElement('div');
      row.className = 'feed-row';
      row.style.cursor = 'pointer';
      row.addEventListener('click', () => switchPage(ev.page));

      const left = document.createElement('div');
      left.style.minWidth = '0';
      const title = document.createElement('div');
      title.className = 'feed-title';
      title.textContent = ev.title;
      const desc = document.createElement('div');
      desc.className = 'feed-desc';
      desc.textContent = ev.desc;
      left.appendChild(title);
      left.appendChild(desc);

      const time = document.createElement('span');
      time.className = 'feed-time';
      time.textContent = formatTime(ev.ts);

      row.appendChild(left);
      row.appendChild(time);
      els.activityFeedWrap.appendChild(row);
    });
  }

  /* =========================================================
     RELEASES & PUSH NOTIFICATIONS
     ========================================================= */
  function updatePreview() {
    const ver = (els.latestVersionInput.value || '5.0.0').trim();
    const build = (els.latestBuildInput.value || '500').trim();
    const title = (els.updateTitleInput.value || `Archys Music ${ver}`).trim();
    const msg = (els.updateMessageInput.value || '').trim();
    const url = safeHttpUrl(els.apkUrlInput.value);
    const forced = els.forceUpdateInput.checked;
    const annOn = els.announcementEnabledInput.checked;
    const annTitle = (els.announcementTitleInput.value || 'Pengumuman Archys').trim();
    const annMsg = (els.announcementMsgInput.value || '').trim();

    els.previewVerBadge.textContent = `v${ver} · Build ${build}`;
    els.previewTitleText.textContent = title;
    els.previewBodyText.textContent = msg || 'Belum ada catatan rilis.';
    els.previewUrlText.textContent = url || 'URL APK belum disetel atau tidak valid';
    els.previewCtaBtn.textContent = url ? 'Unduh APK' : 'OK';
    els.previewForceTag.classList.toggle('hidden', !forced);

    if (activeReleaseTab === 'push') {
      els.previewOsNotifTitle.textContent = (els.notifTitleInput.value || '').trim() || `Pembaruan tersedia v${ver}`;
      els.previewOsNotifBody.textContent = (els.notifBodyInput.value || '').trim() || 'Ketuk untuk melihat pembaruan di aplikasi Archys.';
    } else {
      els.previewOsNotifTitle.textContent = title;
      els.previewOsNotifBody.textContent = msg || `Archys Music v${ver} (Build ${build}) siap diunduh.`;
    }

    if (annOn && (annTitle || annMsg)) {
      els.previewBannerBox.classList.remove('hidden');
      els.previewAnnouncementTitle.textContent = annTitle || 'Pengumuman';
      els.previewAnnouncementMsg.textContent = annMsg;
    } else {
      els.previewBannerBox.classList.add('hidden');
    }
  }

  function hydrateUpdateForm(cfg) {
    if (!cfg) return;
    els.latestVersionInput.value = cfg.latestVersion || '5.0.0';
    els.latestBuildInput.value = String(cfg.latestBuildCode || 500);
    els.apkUrlInput.value = cfg.apkUrl || '';
    els.updateTitleInput.value = cfg.title || `Archys Music ${cfg.latestVersion || '5.0.0'}`;
    els.updateMessageInput.value = cfg.message || '';
    els.forceUpdateInput.checked = Boolean(cfg.forceUpdate);
    els.announcementEnabledInput.checked = Boolean(cfg.announcementEnabled);
    els.announcementTitleInput.value = cfg.announcementTitle || '';
    els.announcementMsgInput.value = cfg.announcementMessage || '';
    els.updateSavedMeta.textContent = cfg.updatedAt ? `Terakhir diubah: ${formatTime(cfg.updatedAt)}` : 'Status: Default';
    updatePreview();
  }

  function renderNotificationsTable(items) {
    clearNode(els.notifTableWrap);
    const filter = els.notifFilterSelect.value || 'all';
    const rawList = Array.isArray(items) ? items : [];
    const list = filter === 'all' ? rawList : rawList.filter((n) => n.type === filter);
    els.notifCountBadge.textContent = `${list.length} dari ${rawList.length} notifikasi`;

    if (list.length === 0) {
      els.notifTableWrap.appendChild(buildEmptyState('Belum ada riwayat notifikasi untuk kategori ini.'));
      return;
    }

    const { table, tbody } = buildTableShell(['Kategori', 'Judul & Pesan', 'Tautan APK', 'Waktu', 'Aksi']);
    list.forEach((n) => {
      const tr = document.createElement('tr');

      const typeTd = document.createElement('td');
      const tone = n.type === 'update' ? 'ok' : (n.type === 'announcement' ? 'accent' : '');
      typeTd.appendChild(createTag(n.type || 'info', tone));
      tr.appendChild(typeTd);

      const contentTd = document.createElement('td');
      const titleEl = document.createElement('div');
      titleEl.style.fontWeight = '600';
      titleEl.textContent = n.title || '-';
      contentTd.appendChild(titleEl);
      if (n.body) {
        const bodyEl = document.createElement('div');
        bodyEl.style.fontSize = '12px';
        bodyEl.style.color = 'var(--sl-text-2)';
        bodyEl.textContent = n.body;
        contentTd.appendChild(bodyEl);
      }
      tr.appendChild(contentTd);

      const safeApk = safeHttpUrl(n.apkUrl);
      const urlTd = appendCell(tr, safeApk || '-', 'mono');
      urlTd.style.overflowWrap = 'anywhere';
      appendCell(tr, formatTime(n.createdAt), 'mono');

      const actionTd = document.createElement('td');
      const delBtn = document.createElement('button');
      delBtn.type = 'button';
      delBtn.className = 'btn btn-danger btn-sm';
      delBtn.textContent = 'Hapus';
      delBtn.addEventListener('click', async () => {
        delBtn.disabled = true;
        try {
          await adminFetch(`/api/admin/notifications/${encodeURIComponent(n.id)}`, { method: 'DELETE' });
          showNotice(els.dashBanner, 'Notifikasi berhasil dihapus.', 'ok');
          fetchOverview(false);
        } catch (err) {
          showNotice(els.dashBanner, `Gagal menghapus notifikasi: ${err.message}`, 'error');
          delBtn.disabled = false;
        }
      });
      actionTd.appendChild(delBtn);
      tr.appendChild(actionTd);

      tbody.appendChild(tr);
    });
    els.notifTableWrap.appendChild(table);
  }

  /* =========================================================
     COMMUNITY & MODERATION
     ========================================================= */
  function hydratePinnedNote(pinnedNote) {
    if (pinnedNote && pinnedNote.text) {
      els.pinStatusBadge.textContent = `Aktif · ${formatTime(pinnedNote.updatedAt)}`;
      els.pinLiveTitle.textContent = pinnedNote.title || 'Sorotan Komunitas';
      els.pinLiveText.textContent = pinnedNote.text;
      if (!pinHydrated) {
        els.pinTitleInput.value = pinnedNote.title || '';
        els.pinTextInput.value = pinnedNote.text || '';
      }
    } else {
      els.pinStatusBadge.textContent = 'Tidak ada sorotan';
      els.pinLiveTitle.textContent = 'Belum ada sorotan aktif';
      els.pinLiveText.textContent = 'Pasang sorotan agar muncul sebagai pengumuman resmi di Obrolan Umum.';
      if (!pinHydrated) {
        els.pinTitleInput.value = '';
        els.pinTextInput.value = '';
      }
    }
    pinHydrated = true;
  }

  function renderRoomsTable(rooms) {
    clearNode(els.roomsTableWrap);
    const q = (els.commSearchInput.value || '').trim().toLowerCase();
    const raw = Array.isArray(rooms) ? rooms : [];
    const list = q
      ? raw.filter((r) => `${r.roomCode} ${r.name} ${r.hostName} ${r.hostUsername} ${r.trackTitle}`.toLowerCase().includes(q))
      : raw;
    els.roomsCountBadge.textContent = String(raw.length);

    if (list.length === 0) {
      els.roomsTableWrap.appendChild(
        buildEmptyState(q ? 'Tidak ada ruang yang cocok dengan pencarian.' : 'Belum ada ruang Dengar Bersama yang aktif.')
      );
      return;
    }

    const { table, tbody } = buildTableShell(['Kode', 'Ruang & Host', 'Pendengar', 'Lagu Sedang Diputar', 'Status', 'Pembaruan', 'Tindakan'], [2]);
    list.forEach((r) => {
      const tr = document.createElement('tr');
      appendCell(tr, r.roomCode || '-', 'mono');

      const hostTd = document.createElement('td');
      const rName = document.createElement('div');
      rName.style.fontWeight = '600';
      rName.textContent = r.name || `Ruang ${r.hostName || 'Host'}`;
      const rHost = document.createElement('div');
      rHost.style.fontSize = '11.5px';
      rHost.style.color = 'var(--sl-text-2)';
      rHost.textContent = r.hostUsername ? `${r.hostName || 'Host'} · @${r.hostUsername}` : (r.hostName || 'Host');
      hostTd.appendChild(rName);
      hostTd.appendChild(rHost);
      tr.appendChild(hostTd);

      const mNames = Array.isArray(r.members) ? r.members.slice(0, 4).join(', ') : '';
      const memTd = appendCell(tr, `${r.memberCount || 0}${mNames ? ` (${mNames})` : ''}`, 'num-cell');
      memTd.style.textAlign = 'right';

      const trackTd = document.createElement('td');
      const tTitle = document.createElement('div');
      tTitle.textContent = r.trackTitle
        ? (r.trackArtist ? `${r.trackTitle} — ${r.trackArtist}` : r.trackTitle)
        : 'Belum ada lagu';
      const tQueue = document.createElement('div');
      tQueue.className = 'mono';
      tQueue.style.fontSize = '11px';
      tQueue.style.color = 'var(--sl-text-3)';
      tQueue.textContent = `${r.queueCount || 0} antrean · ${r.isPublic === false ? 'Privat' : 'Publik'}`;
      trackTd.appendChild(tTitle);
      trackTd.appendChild(tQueue);
      tr.appendChild(trackTd);

      const stTd = document.createElement('td');
      stTd.appendChild(createTag(r.isPlaying ? 'Memutar' : 'Dijeda', r.isPlaying ? 'ok' : ''));
      tr.appendChild(stTd);

      appendCell(tr, formatTime(r.updatedAt), 'mono');

      const actTd = document.createElement('td');
      const endBtn = document.createElement('button');
      endBtn.type = 'button';
      endBtn.className = 'btn btn-danger btn-sm';
      endBtn.textContent = 'Akhiri';
      endBtn.addEventListener('click', async () => {
        endBtn.disabled = true;
        try {
          await adminFetch(`/api/admin/listen-together/${encodeURIComponent(r.roomCode)}/end`, { method: 'POST' });
          showNotice(els.dashBanner, `Ruang ${r.roomCode} berhasil diakhiri.`, 'ok');
          fetchOverview(false);
        } catch (err) {
          showNotice(els.dashBanner, `Gagal mengakhiri ruang: ${err.message}`, 'error');
          endBtn.disabled = false;
        }
      });
      actTd.appendChild(endBtn);
      tr.appendChild(actTd);

      tbody.appendChild(tr);
    });
    els.roomsTableWrap.appendChild(table);
  }

  function renderGlobalChatTable(messages) {
    clearNode(els.globalChatTableWrap);
    const q = (els.commSearchInput.value || '').trim().toLowerCase();
    const raw = Array.isArray(messages) ? messages : [];
    const list = q
      ? raw.filter((m) => `${m.senderName} ${m.senderUsername} ${m.text} ${m.track?.title || ''}`.toLowerCase().includes(q))
      : raw;
    els.globalChatCountBadge.textContent = String(raw.length);

    if (list.length === 0) {
      els.globalChatTableWrap.appendChild(
        buildEmptyState(q ? 'Tidak ada pesan obrolan yang cocok dengan pencarian.' : 'Belum ada pesan di Obrolan Umum.')
      );
      return;
    }

    const { table, tbody } = buildTableShell(['Pengirim', 'Tipe', 'Isi Pesan / Lampiran', 'Reaksi', 'Waktu', 'Aksi']);
    list.forEach((m) => {
      const tr = document.createElement('tr');

      const sTd = document.createElement('td');
      const sName = document.createElement('div');
      sName.style.fontWeight = '600';
      sName.textContent = m.senderName || 'Listener';
      const sHandle = document.createElement('div');
      sHandle.className = 'mono';
      sHandle.style.fontSize = '11px';
      sHandle.style.color = 'var(--sl-text-3)';
      sHandle.textContent = m.senderUsername ? `@${m.senderUsername}` : (m.senderId || '-');
      sTd.appendChild(sName);
      sTd.appendChild(sHandle);
      tr.appendChild(sTd);

      const typeTd = document.createElement('td');
      const tone = m.type === 'room_invite' ? 'ok' : (m.type === 'track_share' ? 'accent' : '');
      const lbl = m.type === 'room_invite' ? 'Undangan' : (m.type === 'track_share' ? 'Lagu' : 'Teks');
      typeTd.appendChild(createTag(lbl, tone));
      tr.appendChild(typeTd);

      const bodyTd = document.createElement('td');
      if (m.text) {
        const msgEl = document.createElement('div');
        msgEl.textContent = m.text;
        bodyTd.appendChild(msgEl);
      }
      if (m.roomInvite?.roomCode) {
        const invEl = document.createElement('div');
        invEl.className = 'mono';
        invEl.style.fontSize = '11px';
        invEl.style.color = 'var(--sl-ok)';
        invEl.textContent = `Ruang ${m.roomInvite.roomCode}: ${m.roomInvite.roomName || ''}`;
        bodyTd.appendChild(invEl);
      }
      if (m.track?.title) {
        const trkEl = document.createElement('div');
        trkEl.className = 'mono';
        trkEl.style.fontSize = '11px';
        trkEl.style.color = 'var(--sl-accent-2)';
        trkEl.textContent = `Lagu: ${m.track.title}${m.track.artist ? ` — ${m.track.artist}` : ''}`;
        bodyTd.appendChild(trkEl);
      }
      tr.appendChild(bodyTd);

      const reactText = Object.entries(m.reactions || {})
        .filter(([, arr]) => Array.isArray(arr) && arr.length > 0)
        .map(([emoji, arr]) => `${emoji} ${arr.length}`)
        .join(' · ');
      appendCell(tr, reactText || '-', 'mono');
      appendCell(tr, formatTime(m.createdAt), 'mono');

      const actTd = document.createElement('td');
      const delBtn = document.createElement('button');
      delBtn.type = 'button';
      delBtn.className = 'btn btn-danger btn-sm';
      delBtn.textContent = 'Hapus';
      delBtn.addEventListener('click', async () => {
        delBtn.disabled = true;
        try {
          await adminFetch(`/api/admin/global-chat/${encodeURIComponent(m.id)}`, { method: 'DELETE' });
          showNotice(els.dashBanner, 'Pesan obrolan berhasil dihapus.', 'ok');
          fetchOverview(false);
        } catch (err) {
          showNotice(els.dashBanner, `Gagal menghapus pesan: ${err.message}`, 'error');
          delBtn.disabled = false;
        }
      });
      actTd.appendChild(delBtn);
      tr.appendChild(actTd);

      tbody.appendChild(tr);
    });
    els.globalChatTableWrap.appendChild(table);
  }

  function renderReportsTable(reports) {
    clearNode(els.reportsTableWrap);
    const q = (els.commSearchInput.value || '').trim().toLowerCase();
    const raw = Array.isArray(reports) ? reports : [];
    const list = q
      ? raw.filter((rep) => `${rep.reason} ${rep.messagePreview} ${rep.reporterName}`.toLowerCase().includes(q))
      : raw;
    els.reportsCountBadge.textContent = String(raw.length);

    if (list.length === 0) {
      els.reportsTableWrap.appendChild(buildEmptyState('Tidak ada laporan pelanggaran masuk saat ini.'));
      return;
    }

    const { table, tbody } = buildTableShell(['Alasan', 'Cuplikan Pesan', 'Pelapor', 'Waktu', 'Tindakan']);
    list.forEach((rep) => {
      const tr = document.createElement('tr');
      appendCell(tr, rep.reason || 'Dilaporkan pengguna');
      appendCell(tr, rep.messagePreview || rep.messageId || '-');
      appendCell(tr, rep.reporterName || '-', 'mono');
      appendCell(tr, formatTime(rep.createdAt), 'mono');

      const actTd = document.createElement('td');
      const wrap = document.createElement('div');
      wrap.style.display = 'flex';
      wrap.style.gap = '6px';

      const ignoreBtn = document.createElement('button');
      ignoreBtn.type = 'button';
      ignoreBtn.className = 'btn btn-sm';
      ignoreBtn.textContent = 'Abaikan';
      ignoreBtn.addEventListener('click', async () => {
        ignoreBtn.disabled = true;
        try {
          await adminFetch(`/api/admin/reports/${encodeURIComponent(rep.id)}/resolve`, {
            method: 'POST',
            body: JSON.stringify({ deleteMessage: false })
          });
          showNotice(els.dashBanner, 'Laporan ditutup tanpa menghapus pesan.', 'ok');
          fetchOverview(false);
        } catch (err) {
          showNotice(els.dashBanner, `Gagal menutup laporan: ${err.message}`, 'error');
          ignoreBtn.disabled = false;
        }
      });

      const delBtn = document.createElement('button');
      delBtn.type = 'button';
      delBtn.className = 'btn btn-danger btn-sm';
      delBtn.textContent = 'Hapus Pesan';
      delBtn.addEventListener('click', async () => {
        delBtn.disabled = true;
        try {
          await adminFetch(`/api/admin/reports/${encodeURIComponent(rep.id)}/resolve`, {
            method: 'POST',
            body: JSON.stringify({ deleteMessage: true })
          });
          showNotice(els.dashBanner, 'Laporan diselesaikan dan pesan dihapus.', 'ok');
          fetchOverview(false);
        } catch (err) {
          showNotice(els.dashBanner, `Gagal menghapus pesan: ${err.message}`, 'error');
          delBtn.disabled = false;
        }
      });

      wrap.appendChild(ignoreBtn);
      wrap.appendChild(delBtn);
      actTd.appendChild(wrap);
      tr.appendChild(actTd);
      tbody.appendChild(tr);
    });
    els.reportsTableWrap.appendChild(table);
  }

  /* =========================================================
     DATABASE & USERS PAGE
     ========================================================= */
  function renderDbHealthTable(database) {
    clearNode(els.dbHealthTableWrap);
    const db = database || {};
    els.dbDataDirLine.textContent = `Direktori penyimpanan: ${db.dataDir || 'data/'}`;
    const stores = Array.isArray(db.stores) ? db.stores : [];
    const totalBytes = stores.reduce((sum, s) => sum + (Number(s.sizeBytes) || 0), 0);
    els.dbStorageTotalBadge.textContent = `${stores.length} store · ${formatBytes(totalBytes)}`;

    if (stores.length === 0) {
      els.dbHealthTableWrap.appendChild(buildEmptyState('Belum ada store JSON terdaftar di server.'));
      return;
    }

    const { table, tbody } = buildTableShell(['Nama Store', 'File JSON', 'Status Disk', 'Cadangan (.bak)', 'Rekaman', 'Ukuran', 'Pembaruan'], [4, 5]);
    stores.forEach((st) => {
      const tr = document.createElement('tr');
      appendCell(tr, st.name || '-', 'mono');
      appendCell(tr, st.filename || '-', 'mono');

      const diskTd = document.createElement('td');
      diskTd.appendChild(createTag(st.exists ? 'Tersimpan di disk' : 'Hanya memori', st.exists ? 'ok' : 'amber'));
      tr.appendChild(diskTd);

      const bakTd = document.createElement('td');
      bakTd.appendChild(createTag(st.backupExists ? 'Siap (.bak)' : 'Belum ada', st.backupExists ? 'accent' : ''));
      tr.appendChild(bakTd);

      appendCell(tr, String(st.recordCount ?? 0), 'num-cell');
      appendCell(tr, formatBytes(st.sizeBytes), 'num-cell');
      appendCell(tr, formatTime(st.updatedAt), 'mono');
      tbody.appendChild(tr);
    });
    els.dbHealthTableWrap.appendChild(table);
  }

  function renderUsersTable(users) {
    clearNode(els.usersTableWrap);
    const query = (els.userSearchInput.value || '').trim().toLowerCase();
    const sortBy = els.userSortSelect.value || 'lastLogin';

    const filtered = (Array.isArray(users) ? users : []).filter((u) => {
      if (!query) return true;
      return `${u.name || ''} ${u.username || ''} ${u.email || ''}`.toLowerCase().includes(query);
    });

    filtered.sort((a, b) => {
      if (sortBy === 'liked') return (Number(b.likedSongsCount) || 0) - (Number(a.likedSongsCount) || 0);
      if (sortBy === 'playlists') return (Number(b.playlistsCount) || 0) - (Number(a.playlistsCount) || 0);
      if (sortBy === 'name') return String(a.name || '').localeCompare(String(b.name || ''), 'id');
      return (Number(b.lastLoginAt) || 0) - (Number(a.lastLoginAt) || 0);
    });

    els.usersCountBadge.textContent = `${filtered.length} pengguna ditampilkan`;

    if (filtered.length === 0) {
      els.usersTableWrap.appendChild(
        buildEmptyState(query ? 'Tidak ada pengguna yang cocok dengan pencarian.' : 'Belum ada pengguna Google Cloud Sync.')
      );
      return;
    }

    const { table, tbody } = buildTableShell(['Nama & Username', 'Email', 'Disukai', 'Playlist', 'Artis', 'Login Terakhir'], [2, 3, 4]);
    filtered.forEach((u) => {
      const tr = document.createElement('tr');
      const displayLabel = u.username ? `${u.name || 'Listener'} (@${u.username})` : (u.name || 'Listener');
      appendCell(tr, displayLabel);
      const emailTd = appendCell(tr, u.email || '-', 'mono');
      emailTd.style.overflowWrap = 'anywhere';
      appendCell(tr, String(u.likedSongsCount ?? 0), 'num-cell');
      appendCell(tr, String(u.playlistsCount ?? 0), 'num-cell');
      appendCell(tr, String(u.followedArtistsCount ?? 0), 'num-cell');
      appendCell(tr, formatTime(u.lastLoginAt), 'mono');
      tbody.appendChild(tr);
    });
    els.usersTableWrap.appendChild(table);
  }

  /* =========================================================
     DIAGNOSTICS & ROUTE INSPECTOR PAGE
     ========================================================= */
  function renderRoutesTable() {
    clearNode(els.routesTableWrap);
    const methodFilter = els.routeMethodFilter.value || 'ALL';
    const q = (els.routeSearchInput.value || '').trim().toLowerCase();

    const list = cachedRoutes.filter((r) => {
      if (methodFilter !== 'ALL' && String(r.method || '').toUpperCase() !== methodFilter) return false;
      if (!q) return true;
      return `${r.method || ''} ${r.path || ''} ${r.description || ''}`.toLowerCase().includes(q);
    });

    els.routesCountBadge.textContent = `${list.length} dari ${cachedRoutes.length} endpoint`;

    if (list.length === 0) {
      els.routesTableWrap.appendChild(
        buildEmptyState(cachedRoutes.length === 0 ? 'Daftar endpoint belum dimuat.' : 'Tidak ada endpoint yang cocok dengan filter.')
      );
      return;
    }

    const { table, tbody } = buildTableShell(['Metode', 'Path Endpoint', 'Deskripsi']);
    list.forEach((r) => {
      const tr = document.createElement('tr');
      const methodTd = document.createElement('td');
      const mUpper = String(r.method || 'GET').toUpperCase();
      const tone = mUpper === 'GET' ? 'ok' : (mUpper === 'DELETE' ? 'red' : 'accent');
      methodTd.appendChild(createTag(mUpper, tone));
      tr.appendChild(methodTd);

      const pathTd = appendCell(tr, r.path || '-', 'mono');
      pathTd.style.overflowWrap = 'anywhere';
      appendCell(tr, r.description || '-');
      tbody.appendChild(tr);
    });
    els.routesTableWrap.appendChild(table);
  }

  async function loadRoutesInspector() {
    if (!adminPasscode) return;
    try {
      const res = await adminFetch('/api/admin/routes');
      cachedRoutes = Array.isArray(res.endpoints) ? res.endpoints : [];
      routesLoaded = true;
      renderRoutesTable();
    } catch (err) {
      clearNode(els.routesTableWrap);
      els.routesTableWrap.appendChild(buildEmptyState(`Gagal memuat daftar route: ${err.message}`));
    }
  }

  async function runHealthLatencyTest() {
    els.diagTestLatencyBtn.disabled = true;
    els.diagLatencyValue.textContent = 'Menguji...';
    const t0 = performance.now();
    try {
      const res = await fetch('/api/health', { headers: { Accept: 'application/json' }, cache: 'no-store' });
      const elapsedMs = Math.round(performance.now() - t0);
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      els.diagLatencyValue.textContent = `${elapsedMs} ms · Status 200 OK`;
    } catch (err) {
      els.diagLatencyValue.textContent = `Gagal (${err.message})`;
    } finally {
      els.diagTestLatencyBtn.disabled = false;
    }
  }

  /* =========================================================
     RENDER ENTIRE OVERVIEW SNAPSHOT
     ========================================================= */
  function renderOverview(data) {
    latestOverview = data;
    const s = data.server || {};
    const c = data.clients || {};
    const u = data.users || {};
    const lt = data.listenTogether || {};
    const gc = data.globalChat || {};
    const reports = Array.isArray(data.reports) ? data.reports : [];

    els.serverMetaLine.textContent = `${s.service || 'Archys'} v${s.version || '5.0.0'} · ${s.region || 'ID'}`;
    els.lastSyncText.textContent = `Sync ${new Date().toLocaleTimeString('id-ID')}`;
    els.sseOverviewMeta.textContent = `${data.sseClients ?? 0} stream SSE terhubung`;
    els.runtimeArchLabel.textContent = `${s.nodeVersion || 'node'} · ${s.platform || 'linux'}`;
    els.kpiOAuthChip.textContent = `OAuth: ${s.googleOAuthConfigured ? 'Siap' : 'Off'}`;

    renderMemoryAndCache(s);
    pushTelemetrySample(s, c);
    renderActivityFeed(data);

    els.kpiUptime.textContent = formatUptime(s.uptimeSeconds);
    els.kpiUptimeSub.textContent = `API Auth: ${s.authRequired ? 'Aktif (API Key)' : 'Terbuka'}`;

    els.kpiClients.textContent = `${c.active15m ?? 0} / ${c.total24h ?? 0}`;
    els.kpiClientsSub.textContent = 'Online 15 menit · Unik 24 jam';

    els.kpiUsers.textContent = String(u.totalUsers ?? 0);
    els.kpiOAuthState.textContent = `Google OAuth: ${s.googleOAuthConfigured ? 'Terpasang' : 'Nonaktif'}`;

    const activeRooms = lt.activeRooms ?? 0;
    const totalMsgs = gc.totalMessages ?? 0;
    els.kpiRooms.textContent = `${activeRooms} ruang · ${totalMsgs} chat`;
    els.kpiRoomsSub.textContent = reports.length > 0 ? `${reports.length} laporan perlu ditinjau` : 'Tidak ada laporan tertunda';

    renderDistributionBars(els.versionBarsWrap, c.byVersion, 'Belum ada perangkat Android yang mengirim heartbeat.', false);
    renderDistributionBars(els.iconBarsWrap, c.byIcon, 'Belum ada data preferensi ikon aplikasi.', true);

    els.sseClientsBadge.textContent = `${data.sseClients ?? 0} stream aktif`;
    cachedNotifications = Array.isArray(data.notifications) ? data.notifications : [];
    renderNotificationsTable(cachedNotifications);

    if (!formHydrated) {
      hydrateUpdateForm(data.appUpdate);
      formHydrated = true;
    } else if (data.appUpdate?.updatedAt) {
      els.updateSavedMeta.textContent = `Terakhir diubah: ${formatTime(data.appUpdate.updatedAt)}`;
    }

    els.commActiveRoomsNum.textContent = String(activeRooms);
    els.commTotalChatNum.textContent = String(totalMsgs);
    els.commReportsNum.textContent = String(reports.length);
    hydratePinnedNote(gc.pinnedNote);
    renderRoomsTable(lt.rooms);
    renderGlobalChatTable(gc.recentMessages);
    renderReportsTable(reports);

    renderDbHealthTable(data.database);
    cachedUsers = Array.isArray(u.recentUsers) ? u.recentUsers : [];
    renderUsersTable(cachedUsers);

    els.diagApiAuthState.textContent = s.authRequired ? 'API Key Diperlukan' : 'Terbuka (Tanpa API Key)';
    els.diagOAuthDocsState.textContent = `OAuth: ${s.googleOAuthConfigured ? 'Siap' : 'Belum'} · Docs: ${nodeInfoSnapshot?.publicDocs ? 'Publik' : 'Admin'}`;
    els.diagCallbackUrl.textContent = nodeInfoSnapshot?.callbackUrl || `${s.publicBaseUrl || window.location.origin}/api/auth/google/callback`;
  }

  /* =========================================================
     POLLING, AUTH & HTTP HELPERS
     ========================================================= */
  function stopPolling() {
    if (pollTimer) {
      clearInterval(pollTimer);
      pollTimer = null;
    }
  }

  function startPolling() {
    stopPolling();
    const ms = Number(els.refreshIntervalSelect.value || 0);
    if (ms > 0 && adminPasscode) {
      pollTimer = setInterval(() => fetchOverview(false), ms);
    }
  }

  function lockDashboard(reason) {
    adminPasscode = '';
    formHydrated = false;
    pinHydrated = false;
    routesLoaded = false;
    latestOverview = null;
    cachedUsers = [];
    cachedNotifications = [];
    cachedRoutes = [];
    telemetryHistory.length = 0;
    stopPolling();

    clearNode(els.roomsTableWrap);
    clearNode(els.globalChatTableWrap);
    clearNode(els.reportsTableWrap);
    clearNode(els.notifTableWrap);
    clearNode(els.dbHealthTableWrap);
    clearNode(els.usersTableWrap);
    clearNode(els.routesTableWrap);
    clearNode(els.activityFeedWrap);

    els.passcodeInput.value = '';
    els.dashboardView.classList.add('hidden');
    els.gateView.classList.remove('hidden');
    showNotice(els.dashBanner, '');
    if (reason) showAuthNotice(els.gateError, reason, 'error');
  }

  async function adminFetch(path, options = {}) {
    const res = await fetch(path, {
      ...options,
      headers: {
        'Accept': 'application/json',
        ...(options.body ? { 'Content-Type': 'application/json' } : {}),
        'X-Admin-Passcode': adminPasscode,
        ...(options.headers || {})
      }
    });
    let payload = {};
    try {
      payload = await res.json();
    } catch {
      payload = {};
    }
    if (!res.ok) {
      const err = new Error(payload.error || `HTTP ${res.status}`);
      err.status = res.status;
      throw err;
    }
    return payload;
  }

  async function fetchOverview(showFeedback) {
    if (!adminPasscode) return;
    els.topSyncBtn.disabled = true;
    try {
      const data = await adminFetch('/api/admin/overview');
      renderOverview(data);
      if (showFeedback) {
        showNotice(els.dashBanner, 'Data konsol berhasil disinkronkan dari server.', 'ok');
      }
    } catch (err) {
      if (err.status === 403) {
        lockDashboard('Sesi admin berakhir atau passcode salah.');
        return;
      }
      showNotice(els.dashBanner, `Gagal memuat data: ${err.message}`, 'error');
    } finally {
      els.topSyncBtn.disabled = false;
    }
  }

  async function handleFlushCache(triggerBtn) {
    if (triggerBtn) triggerBtn.disabled = true;
    try {
      await adminFetch('/api/admin/cache/flush', { method: 'POST' });
      showNotice(els.dashBanner, 'Cache memori server berhasil dikosongkan.', 'ok');
      fetchOverview(false);
    } catch (err) {
      showNotice(els.dashBanner, `Gagal mengosongkan cache: ${err.message}`, 'error');
    } finally {
      if (triggerBtn) triggerBtn.disabled = false;
    }
  }

  async function handleCleanupSync(triggerBtn) {
    if (triggerBtn) triggerBtn.disabled = true;
    try {
      const res = await adminFetch('/api/admin/rooms/cleanup', { method: 'POST' });
      showNotice(els.dashBanner, `Sinkronisasi disk selesai (${res.activeRooms ?? 0} ruang aktif).`, 'ok');
      fetchOverview(false);
    } catch (err) {
      showNotice(els.dashBanner, `Gagal sinkronisasi disk: ${err.message}`, 'error');
    } finally {
      if (triggerBtn) triggerBtn.disabled = false;
    }
  }

  async function handleExportDb(triggerBtn) {
    if (triggerBtn) triggerBtn.disabled = true;
    try {
      const data = await adminFetch('/api/admin/database/export');
      const blob = new Blob([JSON.stringify(data.snapshot || data, null, 2)], { type: 'application/json' });
      const blobUrl = URL.createObjectURL(blob);
      const anchor = document.createElement('a');
      anchor.href = blobUrl;
      anchor.download = `archys-snapshot-${new Date().toISOString().slice(0, 10)}.json`;
      document.body.appendChild(anchor);
      anchor.click();
      document.body.removeChild(anchor);
      setTimeout(() => URL.revokeObjectURL(blobUrl), 2500);
      showNotice(els.dashBanner, 'Snapshot database berhasil diunduh.', 'ok');
    } catch (err) {
      showNotice(els.dashBanner, `Gagal mengunduh snapshot: ${err.message}`, 'error');
    } finally {
      if (triggerBtn) triggerBtn.disabled = false;
    }
  }

  async function checkNodeInfo() {
    try {
      const res = await fetch('/api/node/info', { headers: { Accept: 'application/json' } });
      const info = await res.json();
      nodeInfoSnapshot = info;
      els.gateNodeVersion.textContent = `${info.service || 'Archys'} v${info.version || '5.0.0'}`;
      els.gateNodeRegion.textContent = `${info.region || 'ID'} · ${info.authRequired ? 'API Key ON' : 'Open'}`;
      els.gateNodeUptime.textContent = formatUptime(info.uptime);
      els.gateOAuthReady.textContent = info.googleOAuthConfigured ? 'Siap' : 'Belum disetel';
      if (info.adminConfigured === false) {
        els.gateConfigWarn.classList.remove('hidden');
      }
    } catch {
      els.gateNodeVersion.textContent = 'Node Tidak Terjangkau';
    }
  }

  /* =========================================================
     EVENT WIRING
     ========================================================= */
  els.togglePassBtn.addEventListener('click', () => {
    const nextType = els.passcodeInput.type === 'password' ? 'text' : 'password';
    els.passcodeInput.type = nextType;
    els.togglePassBtn.textContent = nextType === 'password' ? 'Lihat' : 'Tutup';
  });

  ['keydown', 'keyup'].forEach((evt) => {
    els.passcodeInput.addEventListener(evt, (ev) => {
      if (typeof ev.getModifierState === 'function') {
        els.capsHint.classList.toggle('hidden', !ev.getModifierState('CapsLock'));
      }
    });
  });

  els.loginForm.addEventListener('submit', async (ev) => {
    ev.preventDefault();
    const candidate = els.passcodeInput.value.trim();
    if (!candidate) {
      showAuthNotice(els.gateError, 'Masukkan Admin Passcode terlebih dahulu.', 'error');
      return;
    }
    showAuthNotice(els.gateError, '');
    els.loginSubmitBtn.disabled = true;
    els.loginSubmitBtn.textContent = 'Memverifikasi...';
    adminPasscode = candidate;
    try {
      await adminFetch('/api/admin/verify', { method: 'POST' });
      const overview = await adminFetch('/api/admin/overview');
      els.passcodeInput.value = '';
      formHydrated = false;
      pinHydrated = false;
      renderOverview(overview);
      els.gateView.classList.add('hidden');
      els.dashboardView.classList.remove('hidden');
      const initialHash = window.location.hash.replace(/^#/, '');
      switchPage(PAGE_TITLES[initialHash] ? initialHash : activePage);
      startPolling();
    } catch (err) {
      adminPasscode = '';
      const msg = err.status === 403
        ? 'Admin Passcode salah atau belum disetel di server.'
        : (err.status === 429 ? 'Terlalu banyak percobaan. Tunggu beberapa menit.' : err.message);
      showAuthNotice(els.gateError, msg, 'error');
    } finally {
      els.loginSubmitBtn.disabled = false;
      els.loginSubmitBtn.textContent = 'Masuk ke Konsol';
    }
  });

  els.logoutBtn.addEventListener('click', () => lockDashboard(''));
  if (els.mobileLogoutAction) {
    els.mobileLogoutAction.addEventListener('click', () => {
      closeMobileDrawer();
      lockDashboard('');
    });
  }
  els.topSyncBtn.addEventListener('click', () => fetchOverview(true));
  els.refreshIntervalSelect.addEventListener('change', startPolling);

  els.quickFlushCacheBtn.addEventListener('click', () => handleFlushCache(els.quickFlushCacheBtn));
  els.quickSyncDiskBtn.addEventListener('click', () => handleCleanupSync(els.quickSyncDiskBtn));
  els.quickExportDbBtn.addEventListener('click', () => handleExportDb(els.quickExportDbBtn));
  els.cleanupRoomsBtn.addEventListener('click', () => handleCleanupSync(els.cleanupRoomsBtn));
  els.dbFlushCacheBtn.addEventListener('click', () => handleFlushCache(els.dbFlushCacheBtn));
  els.dbSyncDiskBtn.addEventListener('click', () => handleCleanupSync(els.dbSyncDiskBtn));
  els.dbExportBtn.addEventListener('click', () => handleExportDb(els.dbExportBtn));

  els.notifFilterSelect.addEventListener('change', () => renderNotificationsTable(cachedNotifications));
  els.userSearchInput.addEventListener('input', () => renderUsersTable(cachedUsers));
  els.userSortSelect.addEventListener('change', () => renderUsersTable(cachedUsers));
  els.commSearchInput.addEventListener('input', () => {
    if (!latestOverview) return;
    renderRoomsTable(latestOverview.listenTogether?.rooms);
    renderGlobalChatTable(latestOverview.globalChat?.recentMessages);
    renderReportsTable(latestOverview.reports);
  });

  els.routeSearchInput.addEventListener('input', renderRoutesTable);
  els.routeMethodFilter.addEventListener('change', renderRoutesTable);
  els.diagTestLatencyBtn.addEventListener('click', runHealthLatencyTest);
  els.diagCopyCallbackBtn.addEventListener('click', async () => {
    const urlText = els.diagCallbackUrl.textContent || '';
    if (!urlText || urlText === '-') return;
    try {
      await navigator.clipboard.writeText(urlText);
      showNotice(els.dashBanner, 'URL Callback Google OAuth disalin ke clipboard.', 'ok');
    } catch {
      showNotice(els.dashBanner, 'Gagal menyalin otomatis. Silakan salin URL secara manual.', 'warn');
    }
  });

  [
    els.latestVersionInput,
    els.latestBuildInput,
    els.apkUrlInput,
    els.updateTitleInput,
    els.updateMessageInput,
    els.forceUpdateInput,
    els.announcementEnabledInput,
    els.announcementTitleInput,
    els.announcementMsgInput,
    els.notifTitleInput,
    els.notifBodyInput
  ].forEach((input) => {
    input.addEventListener('input', updatePreview);
    input.addEventListener('change', updatePreview);
  });

  els.updateForm.addEventListener('submit', async (ev) => {
    ev.preventDefault();
    const rawApkUrl = els.apkUrlInput.value.trim();
    if (rawApkUrl && !safeHttpUrl(rawApkUrl)) {
      showNotice(els.dashBanner, 'URL APK harus diawali http:// atau https:// yang valid.', 'error');
      return;
    }
    els.saveUpdateBtn.disabled = true;
    try {
      const saved = await adminFetch('/api/admin/app-update', {
        method: 'POST',
        body: JSON.stringify({
          latestVersion: els.latestVersionInput.value.trim(),
          latestBuildCode: Number(els.latestBuildInput.value),
          apkUrl: rawApkUrl,
          title: els.updateTitleInput.value.trim(),
          message: els.updateMessageInput.value.trim(),
          forceUpdate: els.forceUpdateInput.checked,
          announcementEnabled: els.announcementEnabledInput.checked,
          announcementTitle: els.announcementTitleInput.value.trim(),
          announcementMessage: els.announcementMsgInput.value.trim()
        })
      });
      hydrateUpdateForm(saved);
      showNotice(els.dashBanner, `Konfigurasi pembaruan v${saved.latestVersion} berhasil diterbitkan.`, 'ok');
      fetchOverview(false);
    } catch (err) {
      if (err.status === 403) {
        lockDashboard('Sesi admin berakhir.');
        return;
      }
      showNotice(els.dashBanner, `Gagal menyimpan pembaruan: ${err.message}`, 'error');
    } finally {
      els.saveUpdateBtn.disabled = false;
    }
  });

  els.resetUpdateBtn.addEventListener('click', async () => {
    els.resetUpdateBtn.disabled = true;
    try {
      const saved = await adminFetch('/api/admin/app-update', { method: 'DELETE' });
      hydrateUpdateForm(saved);
      showNotice(els.dashBanner, 'Konfigurasi pembaruan APK direset ke pengaturan awal.', 'ok');
    } catch (err) {
      showNotice(els.dashBanner, `Gagal mereset: ${err.message}`, 'error');
    } finally {
      els.resetUpdateBtn.disabled = false;
    }
  });

  els.pushNotifForm.addEventListener('submit', async (ev) => {
    ev.preventDefault();
    const title = els.notifTitleInput.value.trim();
    if (!title) {
      showNotice(els.dashBanner, 'Judul notifikasi wajib diisi.', 'error');
      return;
    }
    const rawApkUrl = els.notifApkUrlInput.value.trim();
    if (rawApkUrl && !safeHttpUrl(rawApkUrl)) {
      showNotice(els.dashBanner, 'Tautan APK notifikasi harus diawali http:// atau https://.', 'error');
      return;
    }
    els.sendNotifBtn.disabled = true;
    try {
      await adminFetch('/api/admin/notifications', {
        method: 'POST',
        body: JSON.stringify({
          type: els.notifTypeSelect.value,
          title,
          body: els.notifBodyInput.value.trim(),
          version: els.notifVersionInput.value.trim(),
          apkUrl: rawApkUrl
        })
      });
      els.notifTitleInput.value = '';
      els.notifBodyInput.value = '';
      els.notifApkUrlInput.value = '';
      updatePreview();
      showNotice(els.dashBanner, 'Notifikasi push berhasil disiarkan ke perangkat Android.', 'ok');
      fetchOverview(false);
    } catch (err) {
      if (err.status === 403) {
        lockDashboard('Sesi admin berakhir.');
        return;
      }
      showNotice(els.dashBanner, `Gagal mengirim notifikasi: ${err.message}`, 'error');
    } finally {
      els.sendNotifBtn.disabled = false;
    }
  });

  els.pinNoteForm.addEventListener('submit', async (ev) => {
    ev.preventDefault();
    const text = els.pinTextInput.value.trim();
    if (!text) {
      showNotice(els.dashBanner, 'Isi pesan sorotan tidak boleh kosong.', 'error');
      return;
    }
    els.savePinBtn.disabled = true;
    try {
      const res = await adminFetch('/api/admin/global-chat/pin', {
        method: 'POST',
        body: JSON.stringify({
          title: els.pinTitleInput.value.trim() || 'Sorotan Komunitas',
          text
        })
      });
      pinHydrated = false;
      hydratePinnedNote(res.pinnedNote);
      showNotice(els.dashBanner, 'Sorotan Obrolan Umum berhasil dipasang.', 'ok');
      fetchOverview(false);
    } catch (err) {
      showNotice(els.dashBanner, `Gagal memasang sorotan: ${err.message}`, 'error');
    } finally {
      els.savePinBtn.disabled = false;
    }
  });

  els.clearPinBtn.addEventListener('click', async () => {
    els.clearPinBtn.disabled = true;
    try {
      await adminFetch('/api/admin/global-chat/pin', {
        method: 'POST',
        body: JSON.stringify({ title: '', text: '' })
      });
      pinHydrated = false;
      hydratePinnedNote(null);
      showNotice(els.dashBanner, 'Sorotan Obrolan Umum dilepas.', 'ok');
      fetchOverview(false);
    } catch (err) {
      showNotice(els.dashBanner, `Gagal melepas sorotan: ${err.message}`, 'error');
    } finally {
      els.clearPinBtn.disabled = false;
    }
  });

  checkNodeInfo();
})();
