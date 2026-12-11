(() => {
  'use strict';

  const els = {
    gateView: document.getElementById('gateView'),
    dashboardView: document.getElementById('dashboardView'),
    nodeSubtitle: document.getElementById('nodeSubtitle'),
    gateConfigWarn: document.getElementById('gateConfigWarn'),
    gateError: document.getElementById('gateError'),
    loginForm: document.getElementById('loginForm'),
    passcodeInput: document.getElementById('passcodeInput'),
    togglePassBtn: document.getElementById('togglePassBtn'),
    loginSubmitBtn: document.getElementById('loginSubmitBtn'),
    serverMetaLine: document.getElementById('serverMetaLine'),
    lastSyncText: document.getElementById('lastSyncText'),
    refreshIntervalSelect: document.getElementById('refreshIntervalSelect'),
    refreshBtn: document.getElementById('refreshBtn'),
    logoutBtn: document.getElementById('logoutBtn'),
    dashBanner: document.getElementById('dashBanner'),
    kpiUptime: document.getElementById('kpiUptime'),
    kpiNodeRuntime: document.getElementById('kpiNodeRuntime'),
    kpiMemory: document.getElementById('kpiMemory'),
    kpiRegionAuth: document.getElementById('kpiRegionAuth'),
    kpiCache: document.getElementById('kpiCache'),
    kpiCacheSub: document.getElementById('kpiCacheSub'),
    kpiClients: document.getElementById('kpiClients'),
    kpiClientsSub: document.getElementById('kpiClientsSub'),
    kpiUsers: document.getElementById('kpiUsers'),
    kpiOAuthState: document.getElementById('kpiOAuthState'),
    kpiRooms: document.getElementById('kpiRooms'),
    kpiRoomsSub: document.getElementById('kpiRoomsSub'),
    updateSavedBadge: document.getElementById('updateSavedBadge'),
    updateForm: document.getElementById('updateForm'),
    latestVersionInput: document.getElementById('latestVersionInput'),
    latestBuildInput: document.getElementById('latestBuildInput'),
    apkUrlInput: document.getElementById('apkUrlInput'),
    updateTitleInput: document.getElementById('updateTitleInput'),
    updateMessageInput: document.getElementById('updateMessageInput'),
    forceUpdateInput: document.getElementById('forceUpdateInput'),
    announcementEnabledInput: document.getElementById('announcementEnabledInput'),
    announcementTitleInput: document.getElementById('announcementTitleInput'),
    announcementMsgInput: document.getElementById('announcementMsgInput'),
    saveUpdateBtn: document.getElementById('saveUpdateBtn'),
    resetUpdateBtn: document.getElementById('resetUpdateBtn'),
    previewBannerBox: document.getElementById('previewBannerBox'),
    previewAnnouncementTitle: document.getElementById('previewAnnouncementTitle'),
    previewAnnouncementMsg: document.getElementById('previewAnnouncementMsg'),
    previewVerBadge: document.getElementById('previewVerBadge'),
    previewTitleText: document.getElementById('previewTitleText'),
    previewBodyText: document.getElementById('previewBodyText'),
    previewUrlText: document.getElementById('previewUrlText'),
    previewCtaBtn: document.getElementById('previewCtaBtn'),
    previewForceTag: document.getElementById('previewForceTag'),
    versionChips: document.getElementById('versionChips'),
    iconChips: document.getElementById('iconChips'),
    sseClientsBadge: document.getElementById('sseClientsBadge'),
    pushNotifForm: document.getElementById('pushNotifForm'),
    notifTypeSelect: document.getElementById('notifTypeSelect'),
    notifVersionInput: document.getElementById('notifVersionInput'),
    notifTitleInput: document.getElementById('notifTitleInput'),
    notifBodyInput: document.getElementById('notifBodyInput'),
    notifApkUrlInput: document.getElementById('notifApkUrlInput'),
    sendNotifBtn: document.getElementById('sendNotifBtn'),
    notifCountBadge: document.getElementById('notifCountBadge'),
    notifTableWrap: document.getElementById('notifTableWrap'),
    roomsCountBadge: document.getElementById('roomsCountBadge'),
    roomsTableWrap: document.getElementById('roomsTableWrap'),
    usersCountBadge: document.getElementById('usersCountBadge'),
    usersTableWrap: document.getElementById('usersTableWrap')
  };

  let adminPasscode = '';
  let pollTimer = null;
  let formHydrated = false;

  function formatUptime(sec) {
    const s = Math.max(0, Number(sec) || 0);
    const d = Math.floor(s / 86400);
    const h = Math.floor((s % 86400) / 3600);
    const m = Math.floor((s % 3600) / 60);
    if (d > 0) return `${d}h ${h}j ${m}m`;
    if (h > 0) return `${h}j ${m}m`;
    return `${m}m ${s % 60}d`;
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
    if (!message) {
      el.classList.add('hidden');
      el.textContent = '';
      return;
    }
    el.className = `notice ${kind || ''}`.trim();
    el.textContent = message;
  }

  function clearNode(node) {
    while (node.firstChild) node.removeChild(node.firstChild);
  }

  function appendCell(row, text, className) {
    const td = document.createElement('td');
    if (className) td.className = className;
    td.textContent = text;
    row.appendChild(td);
    return td;
  }

  function renderChipGroup(container, mapObj, emptyLabel) {
    clearNode(container);
    const entries = Object.entries(mapObj || {});
    if (entries.length === 0) {
      const span = document.createElement('span');
      span.className = 'stat-chip';
      span.textContent = emptyLabel;
      container.appendChild(span);
      return;
    }
    entries
      .sort((a, b) => Number(b[1]) - Number(a[1]))
      .forEach(([key, count]) => {
        const chip = document.createElement('span');
        chip.className = 'stat-chip';
        chip.textContent = `${key}: ${count}`;
        container.appendChild(chip);
      });
  }

  function renderRoomsTable(rooms) {
    clearNode(els.roomsTableWrap);
    const list = Array.isArray(rooms) ? rooms : [];
    els.roomsCountBadge.textContent = `${list.length} ruang`;

    if (list.length === 0) {
      const empty = document.createElement('div');
      empty.className = 'empty-state';
      empty.textContent = 'Belum ada ruang Dengar Bersama yang aktif saat ini.';
      els.roomsTableWrap.appendChild(empty);
      return;
    }

    const table = document.createElement('table');
    const thead = document.createElement('thead');
    const headRow = document.createElement('tr');
    ['Kode', 'Host', 'Anggota', 'Lagu Diputar', 'Status', 'Update Terakhir'].forEach((h) => {
      const th = document.createElement('th');
      th.textContent = h;
      headRow.appendChild(th);
    });
    thead.appendChild(headRow);
    table.appendChild(thead);

    const tbody = document.createElement('tbody');
    list.forEach((r) => {
      const tr = document.createElement('tr');
      appendCell(tr, r.roomCode || '-', 'mono');
      appendCell(tr, r.hostName || 'Host');
      const membersList = Array.isArray(r.members) ? r.members.join(', ') : '';
      appendCell(tr, `${r.memberCount || 0} (${membersList || '-'})`);
      const trackLabel = r.trackTitle
        ? (r.trackArtist ? `${r.trackTitle} — ${r.trackArtist}` : r.trackTitle)
        : 'Belum memilih lagu';
      appendCell(tr, trackLabel);

      const statusTd = document.createElement('td');
      const tag = document.createElement('span');
      tag.className = r.isPlaying ? 'tag live' : 'tag';
      tag.textContent = r.isPlaying ? 'Memutar' : 'Dijeda';
      statusTd.appendChild(tag);
      tr.appendChild(statusTd);

      appendCell(tr, formatTime(r.updatedAt), 'mono');
      tbody.appendChild(tr);
    });
    table.appendChild(tbody);
    els.roomsTableWrap.appendChild(table);
  }

  function renderUsersTable(users) {
    clearNode(els.usersTableWrap);
    const list = Array.isArray(users) ? users : [];
    els.usersCountBadge.textContent = `${list.length} terbaru`;

    if (list.length === 0) {
      const empty = document.createElement('div');
      empty.className = 'empty-state';
      empty.textContent = 'Belum ada pengguna Google yang tersinkronisasi.';
      els.usersTableWrap.appendChild(empty);
      return;
    }

    const table = document.createElement('table');
    const thead = document.createElement('thead');
    const headRow = document.createElement('tr');
    ['Nama', 'Email', 'Disukai', 'Playlist', 'Artis', 'Login Terakhir'].forEach((h) => {
      const th = document.createElement('th');
      th.textContent = h;
      headRow.appendChild(th);
    });
    thead.appendChild(headRow);
    table.appendChild(thead);

    const tbody = document.createElement('tbody');
    list.forEach((u) => {
      const tr = document.createElement('tr');
      const displayLabel = u.username ? `${u.name || 'Listener'} (@${u.username})` : (u.name || 'Listener');
      appendCell(tr, displayLabel);
      appendCell(tr, u.email || '-', 'mono');
      appendCell(tr, String(u.likedSongsCount ?? 0), 'mono');
      appendCell(tr, String(u.playlistsCount ?? 0), 'mono');
      appendCell(tr, String(u.followedArtistsCount ?? 0), 'mono');
      appendCell(tr, formatTime(u.lastLoginAt), 'mono');
      tbody.appendChild(tr);
    });
    table.appendChild(tbody);
    els.usersTableWrap.appendChild(table);
  }

  function renderNotificationsTable(items) {
    clearNode(els.notifTableWrap);
    const list = Array.isArray(items) ? items : [];
    els.notifCountBadge.textContent = `${list.length} notifikasi`;

    if (list.length === 0) {
      const empty = document.createElement('div');
      empty.className = 'empty-state';
      empty.textContent = 'Belum ada notifikasi push yang dikirim.';
      els.notifTableWrap.appendChild(empty);
      return;
    }

    const table = document.createElement('table');
    const thead = document.createElement('thead');
    const headRow = document.createElement('tr');
    ['Jenis', 'Judul & Pesan', 'Waktu', 'Aksi'].forEach((h) => {
      const th = document.createElement('th');
      th.textContent = h;
      headRow.appendChild(th);
    });
    thead.appendChild(headRow);
    table.appendChild(thead);

    const tbody = document.createElement('tbody');
    list.forEach((n) => {
      const tr = document.createElement('tr');

      const typeTd = document.createElement('td');
      const tag = document.createElement('span');
      tag.className = n.type === 'update' ? 'tag live' : 'tag';
      tag.textContent = n.type || 'info';
      typeTd.appendChild(tag);
      tr.appendChild(typeTd);

      const contentTd = document.createElement('td');
      const titleEl = document.createElement('div');
      titleEl.style.fontWeight = '700';
      titleEl.textContent = n.title || '-';
      contentTd.appendChild(titleEl);
      if (n.body) {
        const bodyEl = document.createElement('div');
        bodyEl.style.fontSize = '12px';
        bodyEl.style.color = '#b8c2d1';
        bodyEl.textContent = n.body;
        contentTd.appendChild(bodyEl);
      }
      tr.appendChild(contentTd);

      appendCell(tr, formatTime(n.createdAt), 'mono');

      const actionTd = document.createElement('td');
      const delBtn = document.createElement('button');
      delBtn.type = 'button';
      delBtn.className = 'btn btn-danger';
      delBtn.style.padding = '5px 10px';
      delBtn.style.fontSize = '12px';
      delBtn.textContent = 'Hapus';
      delBtn.addEventListener('click', async () => {
        delBtn.disabled = true;
        try {
          await adminFetch(`/api/admin/notifications/${encodeURIComponent(n.id)}`, { method: 'DELETE' });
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
    table.appendChild(tbody);
    els.notifTableWrap.appendChild(table);
  }

  function updatePreview() {
    const ver = (els.latestVersionInput.value || '5.0.0').trim();
    const build = (els.latestBuildInput.value || '500').trim();
    const title = (els.updateTitleInput.value || `Archys Music ${ver}`).trim();
    const msg = (els.updateMessageInput.value || '').trim();
    const url = (els.apkUrlInput.value || '').trim();
    const forced = els.forceUpdateInput.checked;
    const annOn = els.announcementEnabledInput.checked;
    const annTitle = (els.announcementTitleInput.value || 'Pengumuman Archys').trim();
    const annMsg = (els.announcementMsgInput.value || '').trim();

    els.previewVerBadge.textContent = `v${ver} · Build ${build}`;
    els.previewTitleText.textContent = title;
    els.previewBodyText.textContent = msg || 'Belum ada catatan rilis.';
    els.previewUrlText.textContent = url || 'URL APK belum disetel';
    els.previewCtaBtn.textContent = url ? 'Unduh APK' : 'OK';
    els.previewForceTag.classList.toggle('hidden', !forced);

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
    els.updateSavedBadge.textContent = cfg.updatedAt ? `Update: ${formatTime(cfg.updatedAt)}` : 'Default';
    updatePreview();
  }

  function renderOverview(data) {
    const s = data.server || {};
    const c = data.clients || {};
    const u = data.users || {};
    const lt = data.listenTogether || {};

    els.serverMetaLine.textContent = `${s.service || 'Archys'} v${s.version || '5.0.0'} · ${s.publicBaseUrl || ''}`;
    els.lastSyncText.textContent = `Sync ${new Date().toLocaleTimeString('id-ID')}`;

    els.kpiUptime.textContent = formatUptime(s.uptimeSeconds);
    els.kpiNodeRuntime.textContent = `${s.nodeVersion || 'node'} · ${s.platform || 'linux'}`;

    els.kpiMemory.textContent = `${s.memoryMb ?? 0} / ${s.rssMb ?? 0} MB`;
    els.kpiRegionAuth.textContent = `Region ${s.region || 'ID'} · API Auth: ${s.authRequired ? 'ON' : 'OPEN'}`;

    const cache = s.cache || {};
    els.kpiCache.textContent = `${cache.size ?? 0} / ${cache.maxEntries ?? 500}`;
    els.kpiCacheSub.textContent = `Hit rate: ${cache.hitRate ?? '0%'}`;

    els.kpiClients.textContent = `${c.active15m ?? 0} / ${c.total24h ?? 0}`;
    els.kpiClientsSub.textContent = 'Online 15m · Unik 24j';

    els.kpiUsers.textContent = String(u.totalUsers ?? 0);
    els.kpiOAuthState.textContent = `Google OAuth: ${s.googleOAuthConfigured ? 'Aktif' : 'Nonaktif'}`;

    els.kpiRooms.textContent = String(lt.activeRooms ?? 0);
    els.kpiRoomsSub.textContent = (lt.activeRooms || 0) > 0 ? 'Sesi aktif real-time' : 'Tidak ada sesi aktif';

    renderChipGroup(els.versionChips, c.byVersion, 'Belum ada data');
    renderChipGroup(els.iconChips, c.byIcon, 'Belum ada data');
    renderRoomsTable(lt.rooms);
    renderUsersTable(u.recentUsers);
    renderNotificationsTable(data.notifications);
    els.sseClientsBadge.textContent = `${data.sseClients ?? 0} stream aktif`;

    if (!formHydrated) {
      hydrateUpdateForm(data.appUpdate);
      formHydrated = true;
    } else if (data.appUpdate?.updatedAt) {
      els.updateSavedBadge.textContent = `Update: ${formatTime(data.appUpdate.updatedAt)}`;
    }
  }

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
      pollTimer = setInterval(() => {
        fetchOverview(false);
      }, ms);
    }
  }

  function lockDashboard(reason) {
    adminPasscode = '';
    formHydrated = false;
    stopPolling();
    clearNode(els.roomsTableWrap);
    clearNode(els.usersTableWrap);
    clearNode(els.notifTableWrap);
    els.passcodeInput.value = '';
    els.dashboardView.classList.add('hidden');
    els.gateView.classList.remove('hidden');
    showNotice(els.dashBanner, '');
    if (reason) showNotice(els.gateError, reason, 'error');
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
    els.refreshBtn.disabled = true;
    try {
      const data = await adminFetch('/api/admin/overview');
      renderOverview(data);
      if (showFeedback) {
        showNotice(els.dashBanner, 'Data monitoring berhasil diperbarui.', 'ok');
      }
    } catch (err) {
      if (err.status === 403) {
        lockDashboard('Sesi admin berakhir atau passcode salah.');
        return;
      }
      showNotice(els.dashBanner, `Gagal memuat data: ${err.message}`, 'error');
    } finally {
      els.refreshBtn.disabled = false;
    }
  }

  async function checkNodeInfo() {
    try {
      const res = await fetch('/api/node/info', { headers: { Accept: 'application/json' } });
      const info = await res.json();
      els.nodeSubtitle.textContent = `v${info.version || '5.0.0'} · Region ${info.region || 'ID'}`;
      if (info.adminConfigured === false) {
        els.gateConfigWarn.classList.remove('hidden');
      }
    } catch {
      els.nodeSubtitle.textContent = 'Node Offline / Tidak Terjangkau';
    }
  }

  els.togglePassBtn.addEventListener('click', () => {
    const nextType = els.passcodeInput.type === 'password' ? 'text' : 'password';
    els.passcodeInput.type = nextType;
    els.togglePassBtn.textContent = nextType === 'password' ? 'Lihat' : 'Sembunyi';
  });

  els.loginForm.addEventListener('submit', async (ev) => {
    ev.preventDefault();
    const candidate = els.passcodeInput.value.trim();
    if (!candidate) {
      showNotice(els.gateError, 'Masukkan Admin Passcode terlebih dahulu.', 'error');
      return;
    }
    showNotice(els.gateError, '');
    els.loginSubmitBtn.disabled = true;
    els.loginSubmitBtn.textContent = 'Memverifikasi...';
    adminPasscode = candidate;
    try {
      await adminFetch('/api/admin/verify', { method: 'POST' });
      const overview = await adminFetch('/api/admin/overview');
      els.passcodeInput.value = '';
      formHydrated = false;
      renderOverview(overview);
      els.gateView.classList.add('hidden');
      els.dashboardView.classList.remove('hidden');
      startPolling();
    } catch (err) {
      adminPasscode = '';
      const msg = err.status === 403
        ? 'Admin Passcode salah atau belum disetel di server.'
        : (err.status === 429 ? 'Terlalu banyak percobaan. Tunggu sebentar.' : err.message);
      showNotice(els.gateError, msg, 'error');
    } finally {
      els.loginSubmitBtn.disabled = false;
      els.loginSubmitBtn.textContent = 'Buka Dashboard';
    }
  });

  els.logoutBtn.addEventListener('click', () => {
    lockDashboard('');
  });

  els.refreshBtn.addEventListener('click', () => fetchOverview(true));
  els.refreshIntervalSelect.addEventListener('change', startPolling);

  [
    els.latestVersionInput,
    els.latestBuildInput,
    els.apkUrlInput,
    els.updateTitleInput,
    els.updateMessageInput,
    els.forceUpdateInput,
    els.announcementEnabledInput,
    els.announcementTitleInput,
    els.announcementMsgInput
  ].forEach((input) => {
    input.addEventListener('input', updatePreview);
    input.addEventListener('change', updatePreview);
  });

  els.updateForm.addEventListener('submit', async (ev) => {
    ev.preventDefault();
    els.saveUpdateBtn.disabled = true;
    try {
      const saved = await adminFetch('/api/admin/app-update', {
        method: 'POST',
        body: JSON.stringify({
          latestVersion: els.latestVersionInput.value.trim(),
          latestBuildCode: Number(els.latestBuildInput.value),
          apkUrl: els.apkUrlInput.value.trim(),
          title: els.updateTitleInput.value.trim(),
          message: els.updateMessageInput.value.trim(),
          forceUpdate: els.forceUpdateInput.checked,
          announcementEnabled: els.announcementEnabledInput.checked,
          announcementTitle: els.announcementTitleInput.value.trim(),
          announcementMessage: els.announcementMsgInput.value.trim()
        })
      });
      hydrateUpdateForm(saved);
      showNotice(els.dashBanner, `Konfigurasi pembaruan v${saved.latestVersion} berhasil diterbitkan & notifikasi OS dikirim.`, 'ok');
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

  els.pushNotifForm.addEventListener('submit', async (ev) => {
    ev.preventDefault();
    const title = els.notifTitleInput.value.trim();
    if (!title) {
      showNotice(els.dashBanner, 'Judul notifikasi wajib diisi.', 'error');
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
          apkUrl: els.notifApkUrlInput.value.trim()
        })
      });
      els.notifTitleInput.value = '';
      els.notifBodyInput.value = '';
      els.notifApkUrlInput.value = '';
      showNotice(els.dashBanner, 'Notifikasi push berhasil disiarkan langsung ke APK.', 'ok');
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

  els.resetUpdateBtn.addEventListener('click', async () => {
    els.resetUpdateBtn.disabled = true;
    try {
      const saved = await adminFetch('/api/admin/app-update', { method: 'DELETE' });
      hydrateUpdateForm(saved);
      showNotice(els.dashBanner, 'Notifikasi pembaruan APK direset ke pengaturan awal.', 'ok');
    } catch (err) {
      showNotice(els.dashBanner, `Gagal mereset: ${err.message}`, 'error');
    } finally {
      els.resetUpdateBtn.disabled = false;
    }
  });

  checkNodeInfo();
})();
