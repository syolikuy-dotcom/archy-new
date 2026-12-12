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

    navClientsCount: document.getElementById('navClientsCount'),
    navVersionTag: document.getElementById('navVersionTag'),
    navNotifCount: document.getElementById('navNotifCount'),
    navCommunityCount: document.getElementById('navCommunityCount'),
    navUsersCount: document.getElementById('navUsersCount'),

    sseClientsOverviewBadge: document.getElementById('sseClientsOverviewBadge'),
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
    versionChips: document.getElementById('versionChips'),
    iconChips: document.getElementById('iconChips'),
    quickFlushCacheBtn: document.getElementById('quickFlushCacheBtn'),
    quickSyncDiskBtn: document.getElementById('quickSyncDiskBtn'),
    quickExportDbBtn: document.getElementById('quickExportDbBtn'),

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

    cleanupRoomsBtn: document.getElementById('cleanupRoomsBtn'),
    roomsCountBadge: document.getElementById('roomsCountBadge'),
    roomsTableWrap: document.getElementById('roomsTableWrap'),
    pinStatusBadge: document.getElementById('pinStatusBadge'),
    pinNoteForm: document.getElementById('pinNoteForm'),
    pinTitleInput: document.getElementById('pinTitleInput'),
    pinTextInput: document.getElementById('pinTextInput'),
    savePinBtn: document.getElementById('savePinBtn'),
    clearPinBtn: document.getElementById('clearPinBtn'),
    reportsCountBadge: document.getElementById('reportsCountBadge'),
    reportsTableWrap: document.getElementById('reportsTableWrap'),
    globalChatCountBadge: document.getElementById('globalChatCountBadge'),
    globalChatTableWrap: document.getElementById('globalChatTableWrap'),

    dbDataDirLine: document.getElementById('dbDataDirLine'),
    dbFlushCacheBtn: document.getElementById('dbFlushCacheBtn'),
    dbSyncDiskBtn: document.getElementById('dbSyncDiskBtn'),
    dbExportBtn: document.getElementById('dbExportBtn'),
    dbHealthTableWrap: document.getElementById('dbHealthTableWrap'),
    usersCountBadge: document.getElementById('usersCountBadge'),
    userSearchInput: document.getElementById('userSearchInput'),
    usersTableWrap: document.getElementById('usersTableWrap')
  };

  const tabButtons = Array.from(document.querySelectorAll('.nav-tab[data-tab]'));
  const tabPanels = Array.from(document.querySelectorAll('.tab-panel'));

  // Security: passcode held exclusively in ephemeral memory, never localStorage/sessionStorage.
  let adminPasscode = '';
  let pollTimer = null;
  let formHydrated = false;
  let pinHydrated = false;
  let cachedUsers = [];
  let activeTab = 'overview';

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
    td.textContent = String(text ?? '');
    row.appendChild(td);
    return td;
  }

  function buildEmptyState(text) {
    const empty = document.createElement('div');
    empty.className = 'empty-state';
    empty.textContent = text;
    return empty;
  }

  function buildTableShell(headers) {
    const table = document.createElement('table');
    const thead = document.createElement('thead');
    const headRow = document.createElement('tr');
    headers.forEach((h) => {
      const th = document.createElement('th');
      th.textContent = h;
      headRow.appendChild(th);
    });
    thead.appendChild(headRow);
    table.appendChild(thead);
    const tbody = document.createElement('tbody');
    table.appendChild(tbody);
    return { table, tbody };
  }

  function switchTab(nextTab) {
    activeTab = nextTab;
    tabButtons.forEach((btn) => {
      btn.classList.toggle('active', btn.dataset.tab === nextTab);
    });
    tabPanels.forEach((panel) => {
      panel.classList.toggle('hidden', panel.id !== `tab-${nextTab}`);
    });
  }

  tabButtons.forEach((btn) => {
    btn.addEventListener('click', () => switchTab(btn.dataset.tab));
  });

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
      els.roomsTableWrap.appendChild(buildEmptyState('Belum ada ruang Dengar Bersama yang aktif saat ini.'));
      return;
    }

    const { table, tbody } = buildTableShell(['Kode', 'Ruang & Host', 'Anggota', 'Lagu & Antrean', 'Status', 'Update', 'Aksi']);
    list.forEach((r) => {
      const tr = document.createElement('tr');
      appendCell(tr, r.roomCode || '-', 'mono');

      const hostTd = document.createElement('td');
      const rName = document.createElement('div');
      rName.style.fontWeight = '700';
      rName.textContent = r.name || `Ruang ${r.hostName || 'Host'}`;
      const rHost = document.createElement('div');
      rHost.style.fontSize = '11.5px';
      rHost.style.color = '#a8b6c4';
      rHost.textContent = r.hostUsername ? `${r.hostName || 'Host'} (@${r.hostUsername})` : (r.hostName || 'Host');
      hostTd.appendChild(rName);
      hostTd.appendChild(rHost);
      tr.appendChild(hostTd);

      const membersList = Array.isArray(r.members) ? r.members.join(', ') : '';
      appendCell(tr, `${r.memberCount || 0} (${membersList || '-'})`);

      const trackTd = document.createElement('td');
      const tTitle = document.createElement('div');
      tTitle.textContent = r.trackTitle
        ? (r.trackArtist ? `${r.trackTitle} — ${r.trackArtist}` : r.trackTitle)
        : 'Belum memilih lagu';
      const tQueue = document.createElement('div');
      tQueue.className = 'mono';
      tQueue.style.fontSize = '11px';
      tQueue.style.color = '#6c7a88';
      tQueue.textContent = `${r.queueCount || 0} lagu di antrean · ${r.isPublic === false ? 'Privat' : 'Publik'}`;
      trackTd.appendChild(tTitle);
      trackTd.appendChild(tQueue);
      tr.appendChild(trackTd);

      const statusTd = document.createElement('td');
      const tag = document.createElement('span');
      tag.className = r.isPlaying ? 'tag live' : 'tag';
      tag.textContent = r.isPlaying ? 'Memutar' : 'Dijeda';
      statusTd.appendChild(tag);
      tr.appendChild(statusTd);

      appendCell(tr, formatTime(r.updatedAt), 'mono');

      const actionTd = document.createElement('td');
      const endBtn = document.createElement('button');
      endBtn.type = 'button';
      endBtn.className = 'btn btn-danger btn-sm';
      endBtn.textContent = 'Akhiri Ruang';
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
      actionTd.appendChild(endBtn);
      tr.appendChild(actionTd);

      tbody.appendChild(tr);
    });
    els.roomsTableWrap.appendChild(table);
  }

  function renderGlobalChatTable(messages) {
    clearNode(els.globalChatTableWrap);
    const list = Array.isArray(messages) ? messages : [];
    els.globalChatCountBadge.textContent = `${list.length} pesan`;

    if (list.length === 0) {
      els.globalChatTableWrap.appendChild(buildEmptyState('Belum ada riwayat pesan di Obrolan Umum.'));
      return;
    }

    const { table, tbody } = buildTableShell(['Pengirim', 'Jenis', 'Pesan / Lampiran', 'Reaksi', 'Waktu', 'Aksi']);
    list.forEach((m) => {
      const tr = document.createElement('tr');

      const senderTd = document.createElement('td');
      const sName = document.createElement('div');
      sName.style.fontWeight = '700';
      sName.textContent = m.senderName || 'Listener';
      const sHandle = document.createElement('div');
      sHandle.className = 'mono';
      sHandle.style.fontSize = '11px';
      sHandle.style.color = '#6c7a88';
      sHandle.textContent = m.senderUsername ? `@${m.senderUsername}` : (m.senderId || '-');
      senderTd.appendChild(sName);
      senderTd.appendChild(sHandle);
      tr.appendChild(senderTd);

      const typeTd = document.createElement('td');
      const tTag = document.createElement('span');
      tTag.className = m.type === 'room_invite' ? 'tag live' : (m.type === 'track_share' ? 'tag cyan' : 'tag');
      tTag.textContent = m.type === 'room_invite' ? 'Undangan' : (m.type === 'track_share' ? 'Lagu' : 'Teks');
      typeTd.appendChild(tTag);
      tr.appendChild(typeTd);

      const bodyTd = document.createElement('td');
      if (m.text) {
        const msgTxt = document.createElement('div');
        msgTxt.textContent = m.text;
        bodyTd.appendChild(msgTxt);
      }
      if (m.roomInvite?.roomCode) {
        const inv = document.createElement('div');
        inv.className = 'mono';
        inv.style.fontSize = '11px';
        inv.style.color = '#34f5a4';
        inv.textContent = `Ruang ${m.roomInvite.roomCode}: ${m.roomInvite.roomName || ''}`;
        bodyTd.appendChild(inv);
      }
      if (m.track?.title) {
        const trk = document.createElement('div');
        trk.className = 'mono';
        trk.style.fontSize = '11px';
        trk.style.color = '#38bdf8';
        trk.textContent = `Lagu: ${m.track.title}${m.track.artist ? ` — ${m.track.artist}` : ''}`;
        bodyTd.appendChild(trk);
      }
      tr.appendChild(bodyTd);

      const reactionEntries = Object.entries(m.reactions || {})
        .filter(([, arr]) => Array.isArray(arr) && arr.length > 0)
        .map(([emoji, arr]) => `${emoji} ${arr.length}`);
      appendCell(tr, reactionEntries.length > 0 ? reactionEntries.join(' · ') : '-', 'mono');
      appendCell(tr, formatTime(m.createdAt), 'mono');

      const actionTd = document.createElement('td');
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
      actionTd.appendChild(delBtn);
      tr.appendChild(actionTd);

      tbody.appendChild(tr);
    });
    els.globalChatTableWrap.appendChild(table);
  }

  function renderReportsTable(reports) {
    clearNode(els.reportsTableWrap);
    const list = Array.isArray(reports) ? reports : [];
    els.reportsCountBadge.textContent = `${list.length} laporan`;

    if (list.length === 0) {
      els.reportsTableWrap.appendChild(buildEmptyState('Tidak ada laporan pelanggaran saat ini.'));
      return;
    }

    const { table, tbody } = buildTableShell(['Alasan', 'Cuplikan Pesan', 'Waktu', 'Tindakan']);
    list.forEach((rep) => {
      const tr = document.createElement('tr');
      appendCell(tr, rep.reason || 'Dilaporkan pengguna');
      appendCell(tr, rep.messagePreview || rep.messageId || '-');
      appendCell(tr, formatTime(rep.createdAt), 'mono');

      const actTd = document.createElement('td');
      const wrap = document.createElement('div');
      wrap.style.display = 'flex';
      wrap.style.gap = '6px';
      wrap.style.flexWrap = 'wrap';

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
          fetchOverview(false);
        } catch (err) {
          showNotice(els.dashBanner, `Gagal menutup laporan: ${err.message}`, 'error');
          ignoreBtn.disabled = false;
        }
      });

      const delMsgBtn = document.createElement('button');
      delMsgBtn.type = 'button';
      delMsgBtn.className = 'btn btn-danger btn-sm';
      delMsgBtn.textContent = 'Hapus Pesan';
      delMsgBtn.addEventListener('click', async () => {
        delMsgBtn.disabled = true;
        try {
          await adminFetch(`/api/admin/reports/${encodeURIComponent(rep.id)}/resolve`, {
            method: 'POST',
            body: JSON.stringify({ deleteMessage: true })
          });
          showNotice(els.dashBanner, 'Laporan diselesaikan dan pesan dihapus.', 'ok');
          fetchOverview(false);
        } catch (err) {
          showNotice(els.dashBanner, `Gagal menghapus pesan: ${err.message}`, 'error');
          delMsgBtn.disabled = false;
        }
      });

      wrap.appendChild(ignoreBtn);
      wrap.appendChild(delMsgBtn);
      actTd.appendChild(wrap);
      tr.appendChild(actTd);
      tbody.appendChild(tr);
    });
    els.reportsTableWrap.appendChild(table);
  }

  function renderDbHealthTable(database) {
    clearNode(els.dbHealthTableWrap);
    const db = database || {};
    els.dbDataDirLine.textContent = `Direktori penyimpanan: ${db.dataDir || 'data/'}`;
    const stores = Array.isArray(db.stores) ? db.stores : [];
    if (stores.length === 0) {
      els.dbHealthTableWrap.appendChild(buildEmptyState('Belum ada store database terdaftar.'));
      return;
    }

    const { table, tbody } = buildTableShell(['Store', 'File JSON', 'Status Disk', 'Cadangan (.bak)', 'Rekaman', 'Ukuran', 'Pembaruan']);
    stores.forEach((st) => {
      const tr = document.createElement('tr');
      appendCell(tr, st.name || '-', 'mono');
      appendCell(tr, st.filename || '-', 'mono');

      const diskTd = document.createElement('td');
      const diskTag = document.createElement('span');
      diskTag.className = st.exists ? 'tag live' : 'tag warn';
      diskTag.textContent = st.exists ? 'Tersimpan' : 'Memori';
      diskTd.appendChild(diskTag);
      tr.appendChild(diskTd);

      const bakTd = document.createElement('td');
      const bakTag = document.createElement('span');
      bakTag.className = st.backupExists ? 'tag cyan' : 'tag';
      bakTag.textContent = st.backupExists ? 'Ada .bak' : 'Belum';
      bakTd.appendChild(bakTag);
      tr.appendChild(bakTd);

      appendCell(tr, String(st.recordCount ?? 0), 'mono');
      appendCell(tr, formatBytes(st.sizeBytes), 'mono');
      appendCell(tr, formatTime(st.updatedAt), 'mono');
      tbody.appendChild(tr);
    });
    els.dbHealthTableWrap.appendChild(table);
  }

  function renderUsersTable(users) {
    clearNode(els.usersTableWrap);
    const query = (els.userSearchInput.value || '').trim().toLowerCase();
    const list = (Array.isArray(users) ? users : []).filter((u) => {
      if (!query) return true;
      return `${u.name || ''} ${u.username || ''} ${u.email || ''}`.toLowerCase().includes(query);
    });
    els.usersCountBadge.textContent = `${list.length} ditampilkan`;

    if (list.length === 0) {
      els.usersTableWrap.appendChild(
        buildEmptyState(query ? 'Tidak ada pengguna yang cocok dengan pencarian.' : 'Belum ada pengguna Google yang tersinkronisasi.')
      );
      return;
    }

    const { table, tbody } = buildTableShell(['Nama & Username', 'Email', 'Disukai', 'Playlist', 'Artis', 'Login Terakhir']);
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
    els.usersTableWrap.appendChild(table);
  }

  function renderNotificationsTable(items) {
    clearNode(els.notifTableWrap);
    const list = Array.isArray(items) ? items : [];
    els.notifCountBadge.textContent = `${list.length} notifikasi`;
    els.navNotifCount.textContent = String(list.length);

    if (list.length === 0) {
      els.notifTableWrap.appendChild(buildEmptyState('Belum ada notifikasi push yang dikirim.'));
      return;
    }

    const { table, tbody } = buildTableShell(['Jenis', 'Judul & Pesan', 'Waktu', 'Aksi']);
    list.forEach((n) => {
      const tr = document.createElement('tr');

      const typeTd = document.createElement('td');
      const tag = document.createElement('span');
      tag.className = n.type === 'update' ? 'tag live' : (n.type === 'announcement' ? 'tag cyan' : 'tag');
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
        bodyEl.style.color = '#a8b6c4';
        bodyEl.textContent = n.body;
        contentTd.appendChild(bodyEl);
      }
      const safeApk = safeHttpUrl(n.apkUrl);
      if (safeApk) {
        const urlEl = document.createElement('div');
        urlEl.className = 'mono';
        urlEl.style.fontSize = '11px';
        urlEl.style.color = '#38bdf8';
        urlEl.textContent = safeApk;
        contentTd.appendChild(urlEl);
      }
      tr.appendChild(contentTd);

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
    els.navVersionTag.textContent = cfg.latestVersion || '5.0';
    updatePreview();
  }

  function hydratePinnedNote(pinnedNote) {
    if (pinnedNote && pinnedNote.text) {
      els.pinStatusBadge.textContent = `Aktif · ${formatTime(pinnedNote.updatedAt)}`;
      if (!pinHydrated) {
        els.pinTitleInput.value = pinnedNote.title || '';
        els.pinTextInput.value = pinnedNote.text || '';
      }
    } else {
      els.pinStatusBadge.textContent = 'Tidak ada pin';
      if (!pinHydrated) {
        els.pinTitleInput.value = '';
        els.pinTextInput.value = '';
      }
    }
    pinHydrated = true;
  }

  function renderOverview(data) {
    const s = data.server || {};
    const c = data.clients || {};
    const u = data.users || {};
    const lt = data.listenTogether || {};
    const gc = data.globalChat || {};
    const reports = Array.isArray(data.reports) ? data.reports : [];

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
    els.navClientsCount.textContent = String(c.active15m ?? 0);

    els.kpiUsers.textContent = String(u.totalUsers ?? 0);
    els.kpiOAuthState.textContent = `Google OAuth: ${s.googleOAuthConfigured ? 'Aktif' : 'Nonaktif'}`;
    els.navUsersCount.textContent = String(u.totalUsers ?? 0);

    const activeRooms = lt.activeRooms ?? 0;
    const totalChatMsgs = gc.totalMessages ?? 0;
    els.kpiRooms.textContent = `${activeRooms} ruang · ${totalChatMsgs} chat`;
    els.kpiRoomsSub.textContent = reports.length > 0 ? `${reports.length} laporan masuk` : 'Komunitas aman terkendali';
    els.navCommunityCount.textContent = String(activeRooms + reports.length);

    const sseLabel = `${data.sseClients ?? 0} stream aktif`;
    els.sseClientsBadge.textContent = sseLabel;
    els.sseClientsOverviewBadge.textContent = sseLabel;

    renderChipGroup(els.versionChips, c.byVersion, 'Belum ada data');
    renderChipGroup(els.iconChips, c.byIcon, 'Belum ada data');
    renderRoomsTable(lt.rooms);
    renderGlobalChatTable(gc.recentMessages);
    renderReportsTable(reports);
    renderDbHealthTable(data.database);

    cachedUsers = Array.isArray(u.recentUsers) ? u.recentUsers : [];
    renderUsersTable(cachedUsers);
    renderNotificationsTable(data.notifications);

    hydratePinnedNote(gc.pinnedNote);

    if (!formHydrated) {
      hydrateUpdateForm(data.appUpdate);
      formHydrated = true;
    } else if (data.appUpdate?.updatedAt) {
      els.updateSavedBadge.textContent = `Update: ${formatTime(data.appUpdate.updatedAt)}`;
      els.navVersionTag.textContent = data.appUpdate.latestVersion || '5.0';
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
    pinHydrated = false;
    cachedUsers = [];
    stopPolling();
    clearNode(els.roomsTableWrap);
    clearNode(els.usersTableWrap);
    clearNode(els.notifTableWrap);
    clearNode(els.globalChatTableWrap);
    clearNode(els.reportsTableWrap);
    clearNode(els.dbHealthTableWrap);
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
        showNotice(els.dashBanner, 'Data operasional berhasil disinkronkan.', 'ok');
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
      pinHydrated = false;
      renderOverview(overview);
      els.gateView.classList.add('hidden');
      els.dashboardView.classList.remove('hidden');
      switchTab(activeTab);
      startPolling();
    } catch (err) {
      adminPasscode = '';
      const msg = err.status === 403
        ? 'Admin Passcode salah atau belum disetel di server.'
        : (err.status === 429 ? 'Terlalu banyak percobaan. Tunggu sebentar.' : err.message);
      showNotice(els.gateError, msg, 'error');
    } finally {
      els.loginSubmitBtn.disabled = false;
      els.loginSubmitBtn.textContent = 'Buka Command Center';
    }
  });

  els.logoutBtn.addEventListener('click', () => lockDashboard(''));
  els.refreshBtn.addEventListener('click', () => fetchOverview(true));
  els.refreshIntervalSelect.addEventListener('change', startPolling);
  els.userSearchInput.addEventListener('input', () => renderUsersTable(cachedUsers));

  els.quickFlushCacheBtn.addEventListener('click', () => handleFlushCache(els.quickFlushCacheBtn));
  els.quickSyncDiskBtn.addEventListener('click', () => handleCleanupSync(els.quickSyncDiskBtn));
  els.quickExportDbBtn.addEventListener('click', () => handleExportDb(els.quickExportDbBtn));
  els.cleanupRoomsBtn.addEventListener('click', () => handleCleanupSync(els.cleanupRoomsBtn));
  els.dbFlushCacheBtn.addEventListener('click', () => handleFlushCache(els.dbFlushCacheBtn));
  els.dbSyncDiskBtn.addEventListener('click', () => handleCleanupSync(els.dbSyncDiskBtn));
  els.dbExportBtn.addEventListener('click', () => handleExportDb(els.dbExportBtn));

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
    const rawApkUrl = els.apkUrlInput.value.trim();
    if (rawApkUrl && !safeHttpUrl(rawApkUrl)) {
      showNotice(els.dashBanner, 'URL APK harus menggunakan skema http:// atau https:// yang valid.', 'error');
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
      showNotice(els.dashBanner, 'Sorotan Obrolan Umum berhasil diperbarui.', 'ok');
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
