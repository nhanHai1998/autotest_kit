const $ = (id) => document.getElementById(id);

let allSuites = [];
let failedCaseNames = new Set();
let selectedCases = new Set();
let expandedSuites = new Set();
let activeRecordingId = null;
let verifyPollTimer = null;
let lastVerifySignature = '';

async function api(path, opts = {}) {
  const res = await fetch(path, {
    headers: { 'Content-Type': 'application/json' },
    ...opts,
  });
  return res.json();
}

function escapeHtml(str) {
  return String(str ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

// Tabs
document.querySelectorAll('.tab').forEach((btn) => {
  btn.addEventListener('click', () => {
    document.querySelectorAll('.tab').forEach((b) => b.classList.remove('active'));
    document.querySelectorAll('.panel').forEach((p) => p.classList.remove('active'));
    btn.classList.add('active');
    $('tab-' + btn.dataset.tab).classList.add('active');
  });
});

async function loadOverview() {
  const data = await api('/api/overview');
  $('project-meta').textContent = `Project: ${data.project_root}` + (data.app_repo ? `  |  App: ${data.app_repo}` : '');
  $('overview-stats').innerHTML = `
    <span class="stat-chip">Flows: <strong>${data.total_flows}</strong> (${data.suite_count} suites)</span>
    <span class="stat-chip">Reports: <strong>${data.total_reports}</strong></span>
    <span class="stat-chip">Recordings: <strong>${data.recordings_count}</strong></span>
    <span class="stat-chip">Discord: <strong>${data.discord_configured ? 'OK' : 'Chưa cấu hình'}</strong></span>
  `;
  $('failed-count').textContent = data.failed_cases_count;
  $('run-status-pill').textContent = data.run_state.status;
}

async function loadDevices() {
  $('devices-list').innerHTML = '<div class="muted">Đang quét thiết bị ADB...</div>';
  const data = await api('/api/devices');
  const sel = $('run-device-serial');
  const prevSerial = sel ? sel.value : '';
  if (sel) {
    sel.innerHTML =
      '<option value="">Tự động chọn thiết bị đang kết nối</option>' +
      (data.devices || [])
        .map(
          (d) =>
            `<option value="${escapeHtml(d.serial)}">${escapeHtml(d.serial)} — ${escapeHtml(d.model)} (${escapeHtml(d.form_factor.toUpperCase())})</option>`
        )
        .join('');
    if (prevSerial) sel.value = prevSerial;
  }
  if (!data.devices.length) {
    $('devices-list').innerHTML = '<div class="list-item muted">Không thấy thiết bị ADB nào đang online (hãy bật Emulator hoặc cắm điện thoại).</div>';
    return;
  }
  $('devices-list').innerHTML = data.devices
    .map(
      (d) => `
      <div class="list-item">
        <div>
          <strong>${escapeHtml(d.serial)}</strong>
          <span class="muted">(${escapeHtml(d.model)})</span>
        </div>
        <div class="badges-row">
          <span class="pill pill-ok">${escapeHtml(d.form_factor.toUpperCase())}</span>
          ${d.resolution ? `<span class="pill">${escapeHtml(d.resolution)}</span>` : ''}
        </div>
      </div>`
    )
    .join('');
}

function updateSelectedCount() {
  const el = $('selected-case-count');
  if (el) el.textContent = String(selectedCases.size);
}

async function loadFlows() {
  const data = await api('/api/flows');
  allSuites = data.suites || [];
  failedCaseNames = new Set(data.failed_cases || []);
  $('failed-count').textContent = failedCaseNames.size;
  renderSuites();
  updateSelectedCount();
}

function renderSuites() {
  const q = ($('suite-search').value || '').trim().toLowerCase();
  const blocks = [];

  for (const s of allSuites) {
    const files = s.files || [];
    const suiteMatches = !q || s.name.toLowerCase().includes(q);
    const matchingFiles = suiteMatches
      ? files
      : files.filter((f) => f.toLowerCase().includes(q));
    if (!suiteMatches && !matchingFiles.length) continue;

    const selectedInSuite = files.filter((f) => selectedCases.has(f)).length;
    const allChecked = files.length > 0 && selectedInSuite === files.length;
    const isExpanded = expandedSuites.has(s.path) || (!!q && !suiteMatches);

    const caseRowsHtml = isExpanded
      ? `<div class="case-sublist">
          ${matchingFiles
            .map((f) => {
              const base = f.split('/').pop();
              const isFail = failedCaseNames.has(base);
              return `
                <label class="case-row">
                  <span>
                    <input type="checkbox" class="cb-case" data-file="${escapeHtml(f)}" ${selectedCases.has(f) ? 'checked' : ''} />
                    <span>${escapeHtml(base)}</span>
                  </span>
                  ${isFail ? '<span class="pill pill-fail">FAIL</span>' : ''}
                </label>`;
            })
            .join('')}
        </div>`
      : '';

    blocks.push(`
      <div class="suite-group">
        <div class="suite-header">
          <span class="row-gap">
            <button type="button" class="suite-toggle" data-suite="${escapeHtml(s.path)}">${isExpanded ? '▾' : '▸'}</button>
            <label class="row-gap" style="cursor:pointer;">
              <input type="checkbox" class="cb-suite" data-suite="${escapeHtml(s.path)}" ${allChecked ? 'checked' : ''} />
              <strong>${escapeHtml(s.name)}</strong>
            </label>
          </span>
          <span class="badges-row">
            ${selectedInSuite > 0 ? `<span class="pill pill-ok">Đã chọn ${selectedInSuite}/${files.length}</span>` : `<span class="pill">${files.length} flows</span>`}
          </span>
        </div>
        ${caseRowsHtml}
      </div>
    `);
  }

  $('suites-list').innerHTML =
    blocks.join('') || '<div class="list-item muted">Không tìm thấy suite / file .yaml phù hợp.</div>';

  $('suites-list').querySelectorAll('.suite-toggle').forEach((btn) => {
    btn.addEventListener('click', () => {
      const p = btn.dataset.suite;
      if (expandedSuites.has(p)) expandedSuites.delete(p);
      else expandedSuites.add(p);
      renderSuites();
    });
  });

  $('suites-list').querySelectorAll('.cb-suite').forEach((cb) => {
    cb.addEventListener('change', () => {
      const suite = allSuites.find((s) => s.path === cb.dataset.suite);
      if (!suite) return;
      for (const f of suite.files || []) {
        if (cb.checked) selectedCases.add(f);
        else selectedCases.delete(f);
      }
      updateSelectedCount();
      renderSuites();
    });
  });

  $('suites-list').querySelectorAll('.cb-case').forEach((cb) => {
    cb.addEventListener('change', () => {
      if (cb.checked) selectedCases.add(cb.dataset.file);
      else selectedCases.delete(cb.dataset.file);
      updateSelectedCount();
      renderSuites();
    });
  });
}

function selectFailedCasesOnly() {
  selectedCases.clear();
  for (const s of allSuites) {
    let matched = false;
    for (const f of s.files || []) {
      const base = f.split('/').pop();
      if (failedCaseNames.has(base)) {
        selectedCases.add(f);
        matched = true;
      }
    }
    if (matched) expandedSuites.add(s.path);
  }
  updateSelectedCount();
  renderSuites();
  if (!selectedCases.size) {
    alert('Hiện không có case nào trong danh sách FAIL.');
  }
}

function connectSSE() {
  const es = new EventSource('/api/run/stream');
  const box = $('live-console');
  es.onmessage = (ev) => {
    try {
      const { line } = JSON.parse(ev.data);
      if (box.textContent === 'Chưa có phiên chạy nào.') box.textContent = '';
      box.textContent += line + '\n';
      box.scrollTop = box.scrollHeight;
      if (line.includes('FINISHED') || line.includes('STOPPED')) {
        loadOverview();
        loadReports();
      }
      if (line.includes('[WAITING TESTER]') || line.includes('[VERIFY STOPPED')) {
        refreshVerifyState();
      }
    } catch (_) {}
  };
}

async function startRun(retryFailed) {
  const targets = Array.from(selectedCases);
  if (!retryFailed && !targets.length) {
    alert('Hãy tích chọn ít nhất 1 suite hoặc test case bên phải!');
    return;
  }
  const res = await api('/api/run', {
    method: 'POST',
    body: JSON.stringify({
      targets,
      engine: $('run-engine').value,
      mode: $('run-mode').value,
      device_type: $('run-device-type').value,
      retry_failed: retryFailed,
    }),
  });
  if (!res.ok) alert(res.error || 'Không chạy được');
  else $('run-status-pill').textContent = 'running';
}

// GUIDED VERIFY (Run selected cases & ask Tester PASS/FAIL)
async function startGuidedVerify(customTargets = null) {
  const targets = customTargets || Array.from(selectedCases);
  if (!targets.length) {
    alert('Hãy tích chọn ít nhất 1 test case (hoặc bấm "Chọn case FAIL") trước khi chạy kiểm tra!');
    return;
  }
  const res = await api('/api/verify/start', {
    method: 'POST',
    body: JSON.stringify({
      targets,
      engine: $('run-engine').value,
      device_serial: $('run-device-serial') ? $('run-device-serial').value : '',
      ask_mode: $('verify-ask-mode') ? $('verify-ask-mode').value : 'always',
    }),
  });
  if (!res.ok) {
    alert(res.error || 'Không khởi chạy được phiên kiểm tra');
    return;
  }
  lastVerifySignature = '';
  renderVerifyPanel(res.state);
  startVerifyPolling();
}

function startVerifyPolling() {
  if (verifyPollTimer) clearInterval(verifyPollTimer);
  verifyPollTimer = setInterval(refreshVerifyState, 1200);
}

function stopVerifyPolling() {
  if (verifyPollTimer) {
    clearInterval(verifyPollTimer);
    verifyPollTimer = null;
  }
}

async function refreshVerifyState() {
  const st = await api('/api/verify/state');
  renderVerifyPanel(st);
  if (st.status === 'idle' || st.status === 'completed' || st.status === 'stopped') {
    stopVerifyPolling();
    if (st.status === 'completed' || st.status === 'stopped') {
      loadFlows();
      loadOverview();
    }
  }
}

function renderVerifyPanel(st) {
  const panel = $('verify-panel');
  if (!panel || !st || st.status === 'idle') {
    if (panel) panel.style.display = 'none';
    return;
  }
  const sig = JSON.stringify([
    st.status,
    st.current_index,
    st.current_screenshot_url,
    st.results.length,
    st.current_auto_status,
  ]);
  if (sig === lastVerifySignature) return;
  lastVerifySignature = sig;

  panel.style.display = 'block';
  const s = st.summary || { passed: 0, failed: 0, skipped: 0 };
  const curNum = Math.min(st.current_index + 1, st.total);
  $('verify-progress-pill').textContent = `${curNum} / ${st.total} · ✅ ${s.passed} · ❌ ${s.failed}`;

  if (st.status === 'running_case') {
    $('verify-title').textContent = `⏳ Đang tự động chạy Case ${curNum}/${st.total}...`;
    $('verify-subtitle').textContent = st.current_case || '';
    $('verify-body').innerHTML = `
      <div class="verify-question-box">
        <strong>Máy đang tự thao tác các bước của case: <code>${escapeHtml(st.current_case)}</code></strong>
        <p class="muted mt-8">Chạy xong máy sẽ tự chụp ảnh màn hình thiết bị và dừng lại hỏi bạn kiểm tra "Đúng hay chưa".</p>
        ${st.current_expected ? `<div class="verify-expected"><strong>🎯 Kết quả mong đợi:</strong> ${escapeHtml(st.current_expected)}</div>` : ''}
      </div>
    `;
    return;
  }

  if (st.status === 'waiting_tester') {
    const autoBadge =
      st.current_auto_status === 'passed'
        ? '<span class="pill pill-ok">🤖 Máy chạy: PASS</span>'
        : `<span class="pill pill-fail">🤖 Máy chạy: FAIL (exit=${st.current_exit_code})</span>`;
    $('verify-title').textContent = `👀 Kiểm tra Case ${curNum}/${st.total}: Dev đã làm ĐÚNG chưa?`;
    $('verify-subtitle').textContent = `${st.current_case} · ${st.current_elapsed_sec}s`;

    const shotHtml = st.current_screenshot_url
      ? `<img src="${escapeHtml(st.current_screenshot_url)}?t=${Date.now()}" alt="Device screenshot" />`
      : '<div class="muted" style="padding:36px 12px;color:#94a3b8;">Không chụp được ảnh từ ADB (kiểm tra thiết bị đang mở màn hình).</div>';

    const tail = (st.current_logs || []).slice(-10).join('\n');
    $('verify-body').innerHTML = `
      <div class="verify-grid">
        <div class="verify-shot-box">
          ${shotHtml}
          <div class="mt-8">
            <button class="btn btn-sm" id="btn-verify-recapture">📷 Chụp lại ảnh màn hình</button>
          </div>
        </div>
        <div class="verify-question-box">
          <div class="badges-row">
            ${autoBadge}
            <span class="pill">${escapeHtml(st.current_case)}</span>
          </div>
          ${st.current_expected ? `<div class="verify-expected"><strong>🎯 Kết quả mong đợi:</strong> ${escapeHtml(st.current_expected)}</div>` : '<div class="verify-expected">Hãy nhìn màn hình thiết bị (hoặc ảnh bên trái) và xác nhận Dev đã sửa đúng yêu cầu chưa.</div>'}
          <label style="display:block;font-size:12px;font-weight:600;color:var(--muted);margin-top:8px;">
            Ghi chú cho Dev (nếu chưa đúng / cần sửa thêm)
            <textarea id="verify-note-input" class="verify-note mt-8" placeholder="VD: Đã sửa nút nhưng tổng tiền vẫn lệch 1000đ..."></textarea>
          </label>
          <div class="row-gap mt-8" style="flex-wrap:wrap;">
            <label class="row-gap" style="font-size:12.5px;cursor:pointer;">
              <input type="checkbox" id="verify-notify-discord" checked />
              Gửi luôn ảnh + lỗi về Discord khi bấm "Chưa đúng"
            </label>
          </div>
          <div class="verify-actions">
            <button class="btn btn-success" id="btn-verdict-pass">✅ Đúng rồi (PASS → Case tiếp)</button>
            <button class="btn btn-danger" id="btn-verdict-fail">❌ Chưa đúng (FAIL → Báo Dev)</button>
            <button class="btn btn-primary" id="btn-verdict-rerun">🔄 Chạy lại case này</button>
            <button class="btn" id="btn-verdict-skip">⏭ Bỏ qua</button>
          </div>
          <div id="verify-feedback" class="mt-8"></div>
          ${tail ? `<pre class="console small mt-12" style="height:120px;">${escapeHtml(tail)}</pre>` : ''}
        </div>
      </div>
    `;

    $('btn-verdict-pass').onclick = () => submitVerifyDecision('pass');
    $('btn-verdict-fail').onclick = () => submitVerifyDecision('fail');
    $('btn-verdict-skip').onclick = () => submitVerifyDecision('skip');
    $('btn-verdict-rerun').onclick = async () => {
      const r = await api('/api/verify/rerun', { method: 'POST', body: '{}' });
      if (r.ok) {
        lastVerifySignature = '';
        renderVerifyPanel(r.state);
        startVerifyPolling();
      }
    };
    $('btn-verify-recapture').onclick = async () => {
      const r = await api('/api/verify/recapture', { method: 'POST', body: '{}' });
      if (r.ok) {
        lastVerifySignature = '';
        renderVerifyPanel(r.state);
      } else {
        alert(r.error || 'Chụp ảnh thất bại');
      }
    };
    return;
  }

  // Completed or Stopped summary
  $('verify-title').textContent =
    st.status === 'completed'
      ? `🎉 Hoàn tất kiểm tra ${st.results.length}/${st.total} test case`
      : `⏹ Đã dừng phiên kiểm tra (${st.results.length}/${st.total} case)`;
  $('verify-subtitle').textContent = `✅ ${s.passed} Đạt · ❌ ${s.failed} Chưa đúng · ⏭ ${s.skipped} Bỏ qua (các case Chưa đúng đã tự lưu vào mục Case FAIL)`;

  const failedPaths = st.results.filter((r) => r.verdict === 'fail').map((r) => r.case);
  const rows = st.results
    .map((r) => {
      const badge =
        r.verdict === 'pass'
          ? '<span class="pill pill-ok">✅ Đạt</span>'
          : r.verdict === 'fail'
          ? '<span class="pill pill-fail">❌ Chưa đúng</span>'
          : '<span class="pill">⏭ Bỏ qua</span>';
      return `
        <div class="list-item">
          <div>
            <strong>${r.index}. ${escapeHtml(r.case)}</strong>
            ${r.note ? `<div class="muted">${escapeHtml(r.note)}</div>` : ''}
          </div>
          <div class="badges-row">
            <span class="pill">${r.elapsed_sec}s</span>
            ${badge}
          </div>
        </div>`;
    })
    .join('');

  $('verify-body').innerHTML = `
    <div class="scroll-list">${rows || '<div class="list-item muted">Chưa có case nào được chấm.</div>'}</div>
    <div class="actions-bar mt-12">
      ${failedPaths.length ? `<button class="btn btn-warn" id="btn-verify-rerun-failed">🔄 Chạy lại ${failedPaths.length} case Chưa đúng</button>` : ''}
      <button class="btn btn-primary" id="btn-verify-send-summary">📤 Gửi tổng kết lên Discord</button>
      <button class="btn" id="btn-verify-close">Đóng bảng</button>
    </div>
    <div id="verify-summary-msg" class="mt-8"></div>
  `;

  if ($('btn-verify-rerun-failed')) {
    $('btn-verify-rerun-failed').onclick = () => startGuidedVerify(failedPaths);
  }
  $('btn-verify-send-summary').onclick = async () => {
    $('verify-summary-msg').textContent = 'Đang gửi tổng kết lên Discord...';
    const r = await api('/api/verify/send-summary', { method: 'POST', body: '{}' });
    $('verify-summary-msg').innerHTML = r.ok
      ? '<span class="pill pill-ok">✅ Đã gửi báo cáo tổng kết lên Discord!</span>'
      : `<span class="pill pill-fail">❌ ${escapeHtml(r.error || r.message)}</span>`;
  };
  $('btn-verify-close').onclick = () => {
    $('verify-panel').style.display = 'none';
  };
}

async function submitVerifyDecision(verdict) {
  const noteEl = $('verify-note-input');
  const notifyEl = $('verify-notify-discord');
  const res = await api('/api/verify/decide', {
    method: 'POST',
    body: JSON.stringify({
      verdict,
      note: noteEl ? noteEl.value.trim() : '',
      notify_discord: notifyEl ? notifyEl.checked : false,
    }),
  });
  if (!res.ok) {
    alert(res.error || 'Không lưu được kết quả');
    return;
  }
  lastVerifySignature = '';
  renderVerifyPanel(res.state);
  if (res.state.status === 'running_case') {
    startVerifyPolling();
  }
}

// TAB 2: RECORDER INBOX
async function loadRecordings() {
  const data = await api('/api/recordings');
  const list = data.recordings || [];
  if (!list.length) {
    $('recordings-list').innerHTML = '<div class="list-item muted">Chưa có phiên ghi nào. Hãy kéo từ điện thoại (ADB Pull) hoặc thả file session.json vào ô trên.</div>';
    return;
  }
  $('recordings-list').innerHTML = list
    .map(
      (r) => `
      <div class="list-item clickable" data-id="${escapeHtml(r.id)}">
        <div>
          <strong>${escapeHtml(r.sessionName)}</strong>
          <div class="muted">${escapeHtml(r.testerName || 'QA')} · ${escapeHtml(r.environment)} · ${r.stepCount} bước</div>
        </div>
        <div class="badges-row">
          ${r.payloadViolationCount ? `<span class="pill pill-purple">DATA! ${r.payloadViolationCount}</span>` : ''}
          ${r.apiErrorCount ? `<span class="pill pill-fail">API! ${r.apiErrorCount}</span>` : ''}
          ${r.missingTestIdCount ? `<span class="pill pill-warn">Thiếu ID: ${r.missingTestIdCount}</span>` : ''}
        </div>
      </div>`
    )
    .join('');

  $('recordings-list')
    .querySelectorAll('.list-item')
    .forEach((el) => {
      el.addEventListener('click', () => openRecording(el.dataset.id));
    });
}

async function openRecording(id) {
  activeRecordingId = id;
  const data = await api('/api/recordings/detail?id=' + encodeURIComponent(id));
  $('recording-detail-empty').style.display = 'none';
  $('recording-detail').style.display = 'block';
  const s = data.session;
  const sum = s.summary || {};
  $('recording-badges').innerHTML = `
    <span class="pill">${s.steps?.length || 0} bước</span>
    <span class="pill ${sum.missingTestIdCount ? 'pill-warn' : 'pill-ok'}">Thiếu ID: ${sum.missingTestIdCount || 0}</span>
    <span class="pill ${sum.payloadViolationCount ? 'pill-purple' : 'pill-ok'}">Lỗi Payload: ${sum.payloadViolationCount || 0}</span>
    <span class="pill ${sum.apiErrorCount ? 'pill-fail' : 'pill-ok'}">Lỗi API: ${sum.apiErrorCount || 0}</span>
  `;
  const slug = (s.sessionName || 'recorded').toLowerCase().replace(/[^a-z0-9]+/g, '_').replace(/^_+|_+$/g, '') || 'recorded';
  const hasBug = (sum.bugCount || 0) > 0 || (sum.apiErrorCount || 0) > 0 || (sum.payloadViolationCount || 0) > 0;
  $('convert-output-path').value = `flows/${hasBug ? 'bug_repro' : 'recorded'}/${slug}.yaml`;
  $('yaml-preview').textContent = data.preview_yaml || '';
  $('convert-msg').innerHTML = '';
}

function switchTab(tabName) {
  document.querySelectorAll('.tab').forEach((b) => b.classList.toggle('active', b.dataset.tab === tabName));
  document.querySelectorAll('.panel').forEach((p) => p.classList.toggle('active', p.id === 'tab-' + tabName));
}

async function handleUploadedFile(file) {
  const txt = await file.text();
  const lower = (file.name || '').toLowerCase();
  if (lower.endsWith('.yaml') || lower.endsWith('.yml')) {
    const runNow = confirm(
      `Đã nhận file "${file.name}".\n\nLưu vào flows/bug_repro/ và CHẠY XÁC THỰC BUG NGAY trên thiết bị?`
    );
    const res = await api('/api/flows/upload-yaml', {
      method: 'POST',
      body: JSON.stringify({
        filename: file.name,
        content: txt,
        suite: 'bug_repro',
        mark_failed: true,
        run_verify: runNow,
        engine: $('run-engine') ? $('run-engine').value : 'fast',
        device_serial: $('run-device-serial') ? $('run-device-serial').value : '',
      }),
    });
    if (!res.ok) {
      alert(res.error || 'Lưu YAML thất bại');
      return;
    }
    await loadFlows();
    await loadOverview();
    if (runNow && res.verify && res.verify.ok) {
      switchTab('run');
      lastVerifySignature = '';
      renderVerifyPanel(res.verify.state);
      startVerifyPolling();
    } else {
      alert(`✅ Đã lưu vào ${res.output} và thêm vào danh sách Case FAIL!`);
    }
    return;
  }

  let parsed;
  try {
    parsed = JSON.parse(txt);
  } catch (err) {
    alert('File không phải JSON hoặc YAML hợp lệ: ' + err);
    return;
  }
  const res = await api('/api/recordings/upload', {
    method: 'POST',
    body: JSON.stringify({ session: parsed }),
  });
  if (res.ok) {
    await loadRecordings();
    await openRecording(res.id);
  } else {
    alert(res.error || 'Upload thất bại');
  }
}

// TAB 3: REPORTS
async function loadReports() {
  const data = await api('/api/reports');
  $('runs-list').innerHTML = (data.runs || [])
    .map(
      (r) => `
      <div class="list-item clickable" data-run="${escapeHtml(r.run_id)}">
        <div>
          <strong>${escapeHtml(r.run_id)}</strong>
          <div class="muted">${escapeHtml(r.generated_at)} · ${r.elapsed_sec}s · ${(r.devices || []).length} máy</div>
        </div>
        <div class="badges-row">
          <span class="pill pill-ok">✓ ${r.passed}</span>
          <span class="pill ${r.failed ? 'pill-fail' : ''}">✗ ${r.failed}</span>
          <span class="pill">${r.pass_rate}%</span>
        </div>
      </div>`
    )
    .join('');

  $('runs-list')
    .querySelectorAll('.list-item')
    .forEach((el) => el.addEventListener('click', () => openRunDetail(el.dataset.run)));

  const flaky = data.flaky_cases || [];
  $('flaky-list').innerHTML = flaky.length
    ? flaky
        .map(
          (f) => `
        <div class="list-item">
          <div><strong>${escapeHtml(f.name)}</strong></div>
          <div class="badges-row">
            <span class="pill pill-warn">Fail ${f.fail}/${f.total} (${f.fail_rate}%)</span>
          </div>
        </div>`
        )
        .join('')
    : '<div class="list-item muted">Chưa phát hiện case flaky nào trong các báo cáo gần đây.</div>';
}

async function openRunDetail(runId) {
  const data = await api('/api/reports/' + encodeURIComponent(runId));
  $('run-detail-card').style.display = 'block';
  $('case-log-viewer').style.display = 'none';
  $('run-detail-title').textContent = `Chi tiết đợt chạy: ${runId}`;
  const cases = data.cases || [];
  if (!cases.length) {
    $('run-cases-table').innerHTML = `<pre class="console small">${escapeHtml(JSON.stringify(data.summary, null, 2))}</pre>`;
    return;
  }
  $('run-cases-table').innerHTML = cases
    .map(
      (c) => `
      <div class="list-item clickable" data-log="${escapeHtml(c.log_name)}">
        <div>
          <strong>${escapeHtml(c.name)}</strong>
          <div class="muted">${escapeHtml(c.device)} · ${c.elapsed_sec}s ${c.tail_error ? '· ' + escapeHtml(c.tail_error) : ''}</div>
          ${c.api_errors.length ? `<div style="color:#dc2626;font-size:12px;">API Errors: ${c.api_errors.length}</div>` : ''}
          ${c.ui_errors.length ? `<div style="color:#d97706;font-size:12px;">UI Errors: ${c.ui_errors.length}</div>` : ''}
        </div>
        <span class="pill ${c.status === 'PASS' ? 'pill-ok' : 'pill-fail'}">${escapeHtml(c.status)}</span>
      </div>`
    )
    .join('');

  $('run-cases-table')
    .querySelectorAll('.list-item')
    .forEach((el) => {
      el.addEventListener('click', async () => {
        const logName = el.dataset.log;
        if (!logName) return;
        const logRes = await api(
          `/api/reports/${encodeURIComponent(runId)}/log/${encodeURIComponent(logName)}`
        );
        $('case-log-viewer').style.display = 'block';
        $('case-log-title').textContent = `Log: ${logName}`;
        $('case-log-content').textContent = logRes.content || '(trống)';
      });
    });
}

// TAB 4: LINT & KEY CONTRACT
async function runLint() {
  $('lint-summary').textContent = 'Đang quét toàn bộ flows/ và đối chiếu AutoTestIds...';
  const res = await api('/api/lint', {
    method: 'POST',
    body: JSON.stringify({ suite: $('lint-suite').value.trim() }),
  });
  $('lint-summary').innerHTML = `
    Đã quét <strong>${res.total_flows}</strong> file YAML ·
    Đối chiếu với <strong>${res.known_keys_count}</strong> Key ID đã biết ·
    <span class="pill ${res.error_count ? 'pill-fail' : 'pill-ok'}">${res.error_count} lỗi</span>
    <span class="pill pill-warn">${res.warning_count} cảnh báo</span>
  `;
  $('lint-appids').innerHTML = Object.entries(res.app_id_counts || {})
    .map(([k, v]) => `<span class="pill">${escapeHtml(k)}: ${v} flows</span>`)
    .join('');

  $('lint-issues').innerHTML = (res.issues || []).length
    ? res.issues
        .map(
          (i) => `
        <div class="list-item">
          <div>
            <span class="pill ${i.severity === 'error' ? 'pill-fail' : 'pill-warn'}">${escapeHtml(i.rule)}</span>
            <strong>${escapeHtml(i.file)}:${i.line}</strong>
            <div class="muted">${escapeHtml(i.message)}</div>
          </div>
        </div>`
        )
        .join('')
    : '<div class="list-item" style="color:#16a34a;">✅ Không phát hiện lỗi hay cảnh báo nào!</div>';
}

// TAB 5: SETTINGS
async function loadSettings() {
  const data = await api('/api/settings');
  const env = data.env || {};
  $('set-tester-name').value = env.TESTER_NAME || '';
  $('set-discord-channel').value = env.DISCORD_CHANNEL_NAME || '';
  $('set-discord-url').value = env.DISCORD_WEBHOOK_URL || '';
  $('set-discord-thread').value = env.DISCORD_THREAD_ID || '';
  $('set-discord-mode').value = env.DISCORD_NOTIFY_ON || 'fail';
  $('set-jira-webhook').value = env.JIRA_AUTOMATION_WEBHOOK || '';
  const savedPkg = localStorage.getItem('autotest_kit_pull_pkg');
  if (savedPkg) $('pull-package').value = savedPkg;
}

// Bindings
$('btn-refresh-devices').onclick = loadDevices;
$('suite-search').oninput = renderSuites;
$('btn-start-run').onclick = () => startRun(false);
$('btn-retry-failed').onclick = () => startRun(true);
$('btn-stop-run').onclick = async () => {
  const res = await api('/api/stop', { method: 'POST' });
  alert(res.message);
  loadOverview();
};
$('btn-clear-console').onclick = () => ($('live-console').textContent = '');
$('btn-refresh-recordings').onclick = loadRecordings;
$('btn-adb-pull').onclick = async () => {
  const pkg = $('pull-package').value.trim();
  if (pkg) localStorage.setItem('autotest_kit_pull_pkg', pkg);
  const res = await api('/api/recordings/pull', {
    method: 'POST',
    body: JSON.stringify({ package: pkg }),
  });
  if (res.ok) {
    alert('Đã kéo thành công: ' + res.path);
    loadRecordings();
  } else {
    alert(res.error);
  }
};
$('btn-convert-save').onclick = async () => {
  if (!activeRecordingId) return;
  const res = await api('/api/recordings/convert', {
    method: 'POST',
    body: JSON.stringify({
      id: activeRecordingId,
      output_rel: $('convert-output-path').value.trim(),
    }),
  });
  $('convert-msg').innerHTML = res.ok
    ? `<span class="pill pill-ok">✅ Đã lưu vào ${escapeHtml(res.output)}</span>`
    : `<span class="pill pill-fail">❌ ${escapeHtml(res.error)}</span>`;
  if (res.ok) {
    loadFlows();
    loadOverview();
  }
};
if ($('btn-convert-save-verify')) {
  $('btn-convert-save-verify').onclick = async () => {
    if (!activeRecordingId) return;
    const outPath = $('convert-output-path').value.trim();
    const res = await api('/api/recordings/convert', {
      method: 'POST',
      body: JSON.stringify({
        id: activeRecordingId,
        output_rel: outPath,
        mark_failed: true,
        run_verify: true,
        engine: $('run-engine') ? $('run-engine').value : 'fast',
        device_serial: $('run-device-serial') ? $('run-device-serial').value : '',
      }),
    });
    if (!res.ok) {
      $('convert-msg').innerHTML = `<span class="pill pill-fail">❌ ${escapeHtml(res.error)}</span>`;
      return;
    }
    $('convert-msg').innerHTML = `<span class="pill pill-ok">✅ Đã lưu ${escapeHtml(res.output)} &amp; đang chạy xác thực lại...</span>`;
    await loadFlows();
    await loadOverview();
    if (res.verify && res.verify.ok) {
      switchTab('run');
      lastVerifySignature = '';
      renderVerifyPanel(res.verify.state);
      startVerifyPolling();
    } else if (res.verify && res.verify.error) {
      alert('Đã lưu YAML nhưng chưa chạy được: ' + res.verify.error);
    }
  };
}

const dz = $('dropzone');
dz.onclick = () => $('file-upload').click();
dz.ondragover = (e) => { e.preventDefault(); dz.classList.add('dragover'); };
dz.ondragleave = () => dz.classList.remove('dragover');
dz.ondrop = (e) => {
  e.preventDefault();
  dz.classList.remove('dragover');
  if (e.dataTransfer.files[0]) handleUploadedFile(e.dataTransfer.files[0]);
};
$('file-upload').onchange = (e) => {
  if (e.target.files[0]) handleUploadedFile(e.target.files[0]);
};

$('btn-refresh-reports').onclick = loadReports;
$('btn-run-lint').onclick = runLint;
$('btn-save-settings').onclick = async () => {
  const res = await api('/api/settings', {
    method: 'POST',
    body: JSON.stringify({
      env: {
        TESTER_NAME: $('set-tester-name').value.trim(),
        DISCORD_CHANNEL_NAME: $('set-discord-channel').value.trim(),
        DISCORD_WEBHOOK_URL: $('set-discord-url').value.trim(),
        DISCORD_THREAD_ID: $('set-discord-thread').value.trim(),
        DISCORD_NOTIFY_ON: $('set-discord-mode').value,
        JIRA_AUTOMATION_WEBHOOK: $('set-jira-webhook').value.trim(),
      },
    }),
  });
  $('settings-msg').innerHTML = res.ok
    ? '<span class="pill pill-ok">✅ Đã gán và lưu vào .env máy này</span>'
    : '<span class="pill pill-fail">❌ Lưu thất bại</span>';
  loadOverview();
};
$('btn-clear-webhook').onclick = async () => {
  $('set-discord-channel').value = '';
  $('set-discord-url').value = '';
  const res = await api('/api/settings', {
    method: 'POST',
    body: JSON.stringify({
      env: {
        DISCORD_CHANNEL_NAME: '',
        DISCORD_WEBHOOK_URL: '',
      },
    }),
  });
  $('settings-msg').innerHTML = res.ok
    ? '<span class="pill pill-warn">Đã gỡ Webhook khỏi máy này.</span>'
    : '<span class="pill pill-fail">❌ Lỗi gỡ Webhook</span>';
  loadOverview();
};
$('btn-ping-discord').onclick = async () => {
  $('settings-msg').textContent = 'Đang gửi ping thử...';
  const res = await api('/api/settings/ping-discord', {
    method: 'POST',
    body: JSON.stringify({
      webhook_url: $('set-discord-url').value.trim(),
      tester_name: $('set-tester-name').value.trim(),
    }),
  });
  $('settings-msg').innerHTML = res.ok
    ? '<span class="pill pill-ok">✅ Đã gửi ping Discord thành công!</span>'
    : `<span class="pill pill-fail">❌ ${escapeHtml(res.error)}</span>`;
};

// Boot
if ($('btn-start-verify')) {
  $('btn-start-verify').onclick = () => startGuidedVerify();
}
if ($('btn-select-failed')) {
  $('btn-select-failed').onclick = selectFailedCasesOnly;
}
if ($('btn-clear-selection')) {
  $('btn-clear-selection').onclick = () => {
    selectedCases.clear();
    updateSelectedCount();
    renderSuites();
  };
}
if ($('btn-verify-stop')) {
  $('btn-verify-stop').onclick = async () => {
    const r = await api('/api/verify/stop', { method: 'POST', body: '{}' });
    if (r.ok) {
      lastVerifySignature = '';
      renderVerifyPanel(r.state);
      stopVerifyPolling();
    }
  };
}

loadOverview();
loadDevices();
loadFlows();
loadRecordings();
loadReports();
loadSettings();
connectSSE();
refreshVerifyState();
