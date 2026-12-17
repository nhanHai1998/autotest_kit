const $ = (id) => document.getElementById(id);

let allSuites = [];
let selectedSuites = new Set();
let activeRecordingId = null;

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

async function loadFlows() {
  const data = await api('/api/flows');
  allSuites = data.suites || [];
  $('failed-count').textContent = (data.failed_cases || []).length;
  renderSuites();
}

function renderSuites() {
  const q = ($('suite-search').value || '').trim().toLowerCase();
  const list = allSuites.filter((s) => !q || s.name.toLowerCase().includes(q));
  $('suites-list').innerHTML = list
    .map(
      (s) => `
      <label class="list-item clickable">
        <span>
          <input type="checkbox" ${selectedSuites.has(s.path) ? 'checked' : ''} data-path="${escapeHtml(s.path)}" />
          <strong>${escapeHtml(s.name)}</strong>
        </span>
        <span class="pill">${s.count} flows</span>
      </label>`
    )
    .join('');

  $('suites-list')
    .querySelectorAll('input[type=checkbox]')
    .forEach((cb) => {
      cb.addEventListener('change', () => {
        if (cb.checked) selectedSuites.add(cb.dataset.path);
        else selectedSuites.delete(cb.dataset.path);
      });
    });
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
    } catch (_) {}
  };
}

async function startRun(retryFailed) {
  const targets = Array.from(selectedSuites);
  if (!retryFailed && !targets.length) {
    alert('Hãy tích chọn ít nhất 1 suite bên phải!');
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
  const slug = (s.sessionName || 'recorded').toLowerCase().replace(/[^a-z0-9]+/g, '_');
  $('convert-output-path').value = `flows/recorded/${slug}.yaml`;
  $('yaml-preview').textContent = data.preview_yaml || '';
  $('convert-msg').innerHTML = '';
}

async function handleJsonFile(file) {
  const txt = await file.text();
  const parsed = JSON.parse(txt);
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
};

const dz = $('dropzone');
dz.onclick = () => $('file-upload').click();
dz.ondragover = (e) => { e.preventDefault(); dz.classList.add('dragover'); };
dz.ondragleave = () => dz.classList.remove('dragover');
dz.ondrop = (e) => {
  e.preventDefault();
  dz.classList.remove('dragover');
  if (e.dataTransfer.files[0]) handleJsonFile(e.dataTransfer.files[0]);
};
$('file-upload').onchange = (e) => {
  if (e.target.files[0]) handleJsonFile(e.target.files[0]);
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
loadOverview();
loadDevices();
loadFlows();
loadRecordings();
loadReports();
loadSettings();
connectSSE();
