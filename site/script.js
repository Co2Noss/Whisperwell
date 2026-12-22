// Light / dark theme: system default, manual toggle persists.
(function () {
  var KEY = 'whisperwell-theme';
  var root = document.documentElement;
  var btn = document.getElementById('theme-toggle');
  var media = window.matchMedia ? window.matchMedia('(prefers-color-scheme: light)') : null;

  function systemTheme() {
    return media && media.matches ? 'light' : 'dark';
  }

  function storedTheme() {
    try {
      var value = localStorage.getItem(KEY);
      return value === 'light' || value === 'dark' ? value : null;
    } catch (e) {
      return null;
    }
  }

  function apply(theme, persist) {
    var next = theme === 'light' ? 'light' : 'dark';
    root.setAttribute('data-theme', next);
    if (persist) {
      try { localStorage.setItem(KEY, next); } catch (e) {}
    }
    if (btn) {
      var toLight = next === 'dark';
      btn.setAttribute('aria-label', toLight ? 'Switch to light mode' : 'Switch to dark mode');
      btn.setAttribute('title', toLight ? 'Switch to light mode' : 'Switch to dark mode');
    }
  }

  apply(storedTheme() || systemTheme(), false);

  if (btn) {
    btn.addEventListener('click', function () {
      var current = root.getAttribute('data-theme') === 'light' ? 'light' : 'dark';
      apply(current === 'light' ? 'dark' : 'light', true);
    });
  }

  if (media) {
    var onChange = function () {
      if (!storedTheme()) apply(systemTheme(), false);
    };
    if (typeof media.addEventListener === 'function') {
      media.addEventListener('change', onChange);
    } else if (typeof media.addListener === 'function') {
      media.addListener(onChange);
    }
  }
})();

// Phone menu closes after a section jump.
(function () {
  var menu = document.querySelector('.nav-menu');
  if (!menu) return;
  menu.querySelectorAll('a').forEach(function (link) {
    link.addEventListener('click', function () {
      menu.open = false;
    });
  });
})();

// Screenshot lightbox
(function () {
  var box = document.getElementById('lightbox');
  if (!box) return;

  var img = box.querySelector('img');
  var caption = box.querySelector('.lightbox-caption');
  var closeBtn = box.querySelector('.lightbox-close');
  var prevBtn = box.querySelector('.lightbox-prev');
  var nextBtn = box.querySelector('.lightbox-next');
  var group = [];
  var current = 0;

  function render() {
    var btn = group[current];
    if (!btn) return;
    img.src = btn.getAttribute('data-src') || '';
    img.alt = btn.getAttribute('data-alt') || '';
    var fig = btn.closest('figure');
    var cap = fig ? fig.querySelector('figcaption') : null;
    if (caption) {
      caption.textContent = cap ? cap.textContent.trim() : '';
    }
    var canCycle = group.length > 1;
    if (prevBtn) prevBtn.hidden = !canCycle;
    if (nextBtn) nextBtn.hidden = !canCycle;
  }

  function step(delta) {
    if (group.length < 2) return;
    current = (current + delta + group.length) % group.length;
    render();
  }

  function open(btn) {
    var container = btn.closest('.theme-grid, .gallery');
    group = container ? Array.prototype.slice.call(container.querySelectorAll('.shot-btn')) : [btn];
    current = Math.max(0, group.indexOf(btn));
    render();
    box.hidden = false;
    document.body.style.overflow = 'hidden';
    closeBtn.focus();
  }

  function close() {
    box.hidden = true;
    img.removeAttribute('src');
    if (caption) caption.textContent = '';
    group = [];
    document.body.style.overflow = '';
  }

  document.querySelectorAll('.shot-btn').forEach(function (btn) {
    btn.addEventListener('click', function () {
      open(btn);
    });
  });

  if (prevBtn) {
    prevBtn.addEventListener('click', function (e) {
      e.stopPropagation();
      step(-1);
    });
  }
  if (nextBtn) {
    nextBtn.addEventListener('click', function (e) {
      e.stopPropagation();
      step(1);
    });
  }

  box.addEventListener('click', function (e) {
    if (e.target === box || e.target === closeBtn) close();
  });

  document.addEventListener('keydown', function (e) {
    if (box.hidden) return;
    if (e.key === 'Escape') close();
    else if (e.key === 'ArrowLeft') step(-1);
    else if (e.key === 'ArrowRight') step(1);
  });
})();

// Type sample. Cycles four faces Whisperwell can load, until the slider is moved.
(function () {
  var panel = document.getElementById('type-demo');
  var slider = document.getElementById('type-font');
  var name = document.getElementById('type-font-name');
  if (!panel || !slider || !name) return;

  var fonts = [
    { name: 'Montserrat', family: '"Montserrat", sans-serif' },
    { name: 'Poppins', family: '"Poppins", sans-serif' },
    { name: 'Fira Sans', family: '"Fira Sans", sans-serif' },
    { name: 'Barlow Condensed', family: '"Barlow Condensed", sans-serif' }
  ];

  var front = panel.querySelector('.demo-face');
  var back = front.cloneNode(true);
  front.classList.add('is-front');
  back.classList.add('is-back');
  panel.appendChild(back);

  var index = 0;
  var timer = null;
  var held = false;

  function paint(face, i) {
    face.style.setProperty('--demo-font', fonts[i].family);
  }

  function show(i) {
    index = i;
    var next = (front.classList.contains('is-front')) ? back : front;
    var current = next === back ? front : back;
    paint(next, i);
    next.classList.add('is-front');
    next.classList.remove('is-back');
    current.classList.add('is-back');
    current.classList.remove('is-front');
    front = next;
    back = current;
    name.textContent = fonts[i].name;
    slider.value = String(i);
    slider.setAttribute('aria-valuetext', fonts[i].name);
  }

  paint(front, 0);
  paint(back, 0);

  function tick() {
    if (held) return;
    show((index + 1) % fonts.length);
  }

  var reduce = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  if (!reduce) {
    timer = window.setInterval(tick, 4200);
  }

  slider.addEventListener('input', function () {
    held = true;
    if (timer) {
      window.clearInterval(timer);
      timer = null;
    }
    show(Number(slider.value) || 0);
  });
})();

// Debug log analyzer & GitHub issue prefill
(function () {
  var input = document.getElementById('debug-input');
  var note = document.getElementById('debug-note');
  var out = document.getElementById('debug-analysis');
  var issueBtn = document.getElementById('debug-issue-btn');
  var sampleBtn = document.getElementById('debug-sample-btn');
  if (!input || !out || !issueBtn) return;

  var SAMPLE = [
    'Whisperwell 1.4.0 | WoW 12.1.7 (120107) | Forever=false',
    'AddOns: EllesmereUI=true EllesmereUIChat=true EUIStandaloneChat=false',
    'Host=EllesmereUI ChatReady=true ChatFrame1=true',
    'Init: skin=true options=true unlock=true',
    'Look: theme=ELLESMERE look=AUTO mode=one fade=false',
    'Convos=4 Errors=1',
    'Chat queue: waiting=0 dropped=0 locked=false',
    'Peer Link: on=true linked=2 known=3 groups=1 prefix=true typing=true nudge=true applyFont=true font=off',
    'Trusted contacts: 4 | History: ready',
    'Notice: strip=default preview=saved',
    "  RegisterSkin: attempt to call field 'OnLooksChanged' (a nil value)"
  ].join('\n');

  var DISCORD_URL = 'https://discord.gg/wyGwzUSb6k';
  var ISSUE_URL = 'https://github.com/Co2Noss/Whisperwell/issues/new';

  // Known Whisperwell error patterns with plain-English explanations and fixes.
  var KNOWN_ERRORS = [
    {
      match: /ADDON_ACTION_FORBIDDEN|protected function/i,
      title: 'Blocked by WoW',
      why: 'WoW blocked Whisperwell from calling a protected game action (for example, Invite on Retail 12.1.7). Nothing is broken on your side.',
      fix: 'Whisperwell opens the /ginvite copy box instead. Update to the latest version if this still appears.'
    },
    {
      match: /attempt to (index|call|concatenate|compare|perform arithmetic on) .*nil/i,
      title: 'Missing value at load time',
      why: 'A Whisperwell part expected a frame or setting that was not ready yet, usually right after login or a UI reload.',
      fix: 'Run /reload once. If it comes back after a reload, send this report.'
    },
    {
      match: /SelectPage|EllesmereUI_Panel/i,
      title: 'Settings tab jump',
      why: 'Opening a Settings tab from a changelog link hit an EllesmereUI settings call that did not match.',
      fix: 'Update to Whisperwell 1.3.0 or newer, then /reload.'
    },
    {
      match: /RegisterSkin|OnLooksChanged/i,
      title: 'EllesmereUI skin not ready',
      why: 'Whisperwell could not attach its window skin to EllesmereUI, so windows may look plain.',
      fix: 'Make sure EllesmereUI and EllesmereUI Chat are up to date, then /reload.'
    }
  ];

  function explainError(line) {
    for (var i = 0; i < KNOWN_ERRORS.length; i++) {
      if (KNOWN_ERRORS[i].match.test(line)) {
        return KNOWN_ERRORS[i];
      }
    }
    return null;
  }

  // Finding with inline Discord and GitHub links, used when an error is not recognized.
  function addHelpFinding(cls, text) {
    var div = document.createElement('div');
    div.className = 'finding ' + cls;
    div.appendChild(document.createTextNode(text + ' Send the full /ww debug report on '));
    var discord = document.createElement('a');
    discord.href = DISCORD_URL;
    discord.target = '_blank';
    discord.rel = 'noopener';
    discord.textContent = 'Discord';
    div.appendChild(discord);
    div.appendChild(document.createTextNode(' or open a '));
    var issue = document.createElement('a');
    issue.href = ISSUE_URL;
    issue.target = '_blank';
    issue.rel = 'noopener';
    issue.textContent = 'GitHub issue';
    div.appendChild(issue);
    div.appendChild(document.createTextNode('.'));
    out.appendChild(div);
  }

  function kv(text, key) {
    var m = text.match(new RegExp('\\b' + key + '=([^\\s|]+)'));
    return m ? m[1] : null;
  }

  function addFinding(cls, text) {
    var div = document.createElement('div');
    div.className = 'finding ' + cls;
    div.textContent = text;
    out.appendChild(div);
  }

  function update() {
    var raw = (input.value || '').trim();
    var summary = (note && note.value ? note.value.trim() : '');
    out.innerHTML = '';

    if (!raw) {
      issueBtn.href = 'https://github.com/Co2Noss/Whisperwell/issues/new';
      return;
    }

    var host = kv(raw, 'Host');
    var ready = kv(raw, 'ChatReady');
    var chat1 = kv(raw, 'ChatFrame1');
    var skin = kv(raw, 'skin');
    var opts = kv(raw, 'options');
    var unlock = kv(raw, 'unlock');
    var errs = Number(kv(raw, 'Errors') || 0);
    var errLines = raw.split(/\r?\n/).filter(function (l) {
      return /^\s{2,}\S/.test(l);
    });

    if (ready === 'false' || host === 'none') {
      addFinding('finding-err', 'EllesmereUI Chat was not detected (Host=' + (host || 'none') + ', ChatReady=' + (ready || 'false') + '). Enable EllesmereUI with its Chat module, or install standalone EllesmereUI Chat, then /reload.');
    } else if (ready === 'true') {
      addFinding('finding-ok', 'EllesmereUI host detected (' + (host || 'ok') + ') and ChatReady is true.');
    }

    if (chat1 === 'false') {
      addFinding('finding-warn', 'ChatFrame1 was not found. The side strip anchors to ChatFrame1.');
    }

    if (ready === 'true' && (skin === 'false' || opts === 'false' || unlock === 'false')) {
      addFinding('finding-warn', 'Some init hooks did not run (skin=' + skin + ', options=' + opts + ', unlock=' + unlock + '). Try /reload; if it persists, open an issue below.');
    }

    var luaErrLines = errLines.filter(function (l) {
      return /^lua:\s*/i.test(l.trim());
    });
    var otherErrLines = errLines.filter(function (l) {
      return !/^lua:\s*/i.test(l.trim());
    });

    luaErrLines.concat(otherErrLines).forEach(function (raw) {
      var text = raw.trim().replace(/^lua:\s*/i, '');
      var known = explainError(text);
      if (known) {
        addFinding('finding-err', known.title + ': ' + known.why + ' Fix: ' + known.fix);
      } else {
        addHelpFinding('finding-err', 'Whisperwell did not recognize this error: ' + text.slice(0, 160) + '.');
      }
    });
    if (errs > 0 && errLines.length === 0) {
      addFinding(
        'finding-err',
        'Debug log reports ' + errs + ' error(s), but the error lines were not included. Copy the full /ww debug output and paste it into Discord or GitHub Issues so we can fix it.'
      );
    } else if (errs === 0 && errLines.length === 0 && ready === 'true') {
      addFinding('finding-ok', 'No host or Lua errors were recorded in this session.');
    }

    var peerOn = kv(raw, 'on');
    var peerPrefix = kv(raw, 'prefix');
    var peerLinked = kv(raw, 'linked');
    var peerGroups = kv(raw, 'groups');
    if (peerOn === 'true' && peerPrefix && peerPrefix !== 'true') {
      addFinding('finding-warn', 'Peer Link is enabled, but the WHISPERWELL addon prefix did not register (prefix=' + peerPrefix + ').');
    } else if (peerOn === 'true' && peerPrefix === 'true') {
      var groupText = peerGroups ? (', ' + peerGroups + ' group(s)') : '';
      addFinding('finding-ok', 'Peer Link is active (' + (peerLinked || '0') + ' linked conversation(s)' + groupText + ').');
    }

    var historyState = raw.match(/History:\s*(\S+)/);
    if (historyState && historyState[1] !== 'ready') {
      addFinding('finding-warn', 'History module status: ' + historyState[1] + '.');
    }

    var title = summary
      ? '[Bug] ' + summary
      : (errLines.length > 0 ? '[Bug] ' + errLines[0].trim().slice(0, 72) : '[Bug] Whisperwell debug report');
    var body = [
      '### What happened',
      summary || '_Describe what you expected and what happened instead._',
      '',
      '### `/ww debug` output',
      '```text',
      raw,
      '```'
    ].join('\n');

    issueBtn.href = 'https://github.com/Co2Noss/Whisperwell/issues/new?title=' +
      encodeURIComponent(title) + '&body=' + encodeURIComponent(body);
  }

  input.addEventListener('input', update);
  if (note) note.addEventListener('input', update);
  if (sampleBtn) {
    sampleBtn.addEventListener('click', function () {
      input.value = SAMPLE;
      if (note && !note.value) {
        note.value = 'RegisterSkin error after updating EllesmereUI';
      }
      update();
    });
  }
})();

// Live CurseForge download count + daily history SVG graph.
(function () {
  var pill = document.getElementById('cf-downloads');
  var countEl = document.getElementById('cf-downloads-count');
  var card = document.getElementById('dl-chart-card');
  var totalEl = document.getElementById('dl-total');
  var deltaEl = document.getElementById('dl-delta');
  var wrap = document.getElementById('dl-svg-wrap');
  var noteEl = document.getElementById('dl-note');
  if (typeof fetch !== 'function') return;

  function renderGraph(rows) {
    if (!card || !wrap || !rows || rows.length === 0) return;
    var latest = rows[rows.length - 1];
    if (totalEl) totalEl.textContent = Number(latest.total).toLocaleString();
    if (pill && countEl) {
      countEl.textContent = Number(latest.total).toLocaleString();
      pill.hidden = false;
    }

    if (deltaEl) {
      if (rows.length >= 2) {
        var prev = rows[rows.length - 2];
        var diff = latest.total - prev.total;
        deltaEl.textContent = (diff >= 0 ? '+' : '') + diff.toLocaleString() + ' today';
      } else {
        deltaEl.textContent = 'Tracking daily';
      }
    }

    var W = 680, H = 150, padL = 44, padR = 16, padT = 16, padB = 26;
    var plotW = W - padL - padR;
    var plotH = H - padT - padB;
    var minV = rows[0].total, maxV = rows[0].total;
    for (var i = 1; i < rows.length; i++) {
      if (rows[i].total < minV) minV = rows[i].total;
      if (rows[i].total > maxV) maxV = rows[i].total;
    }
    var lo = Math.max(0, Math.floor(minV * 0.9));
    var hi = Math.max(lo + 10, Math.ceil(maxV * 1.05));

    function xAt(idx) {
      if (rows.length === 1) return padL + plotW / 2;
      return padL + (idx / (rows.length - 1)) * plotW;
    }
    function yAt(val) {
      return padT + plotH - ((val - lo) / (hi - lo)) * plotH;
    }

    var pts = [];
    for (var j = 0; j < rows.length; j++) {
      pts.push({ x: xAt(j), y: yAt(rows[j].total), date: rows[j].date, total: rows[j].total });
    }

    var linePath = '';
    var areaPath = '';
    if (pts.length >= 2) {
      linePath = pts.map(function (p, idx) { return (idx === 0 ? 'M' : 'L') + p.x.toFixed(1) + ',' + p.y.toFixed(1); }).join(' ');
      areaPath = linePath + ' L' + pts[pts.length - 1].x.toFixed(1) + ',' + (padT + plotH) + ' L' + pts[0].x.toFixed(1) + ',' + (padT + plotH) + ' Z';
    }

    var midVal = Math.round((lo + hi) / 2);
    var firstLabel = rows[0].date.slice(5);
    var lastLabel = latest.date.slice(5);
    var dots = pts.map(function (p, idx) {
      var isLast = idx === pts.length - 1;
      return '<circle cx="' + p.x.toFixed(1) + '" cy="' + p.y.toFixed(1) + '" r="' + (isLast ? '4.5' : '3') + '" fill="' + (isLast ? '#f0d7a0' : '#3ee0d0') + '"><title>' + p.date + ': ' + p.total.toLocaleString() + ' downloads</title></circle>';
    }).join('');

    wrap.innerHTML =
      '<svg viewBox="0 0 ' + W + ' ' + H + '" xmlns="http://www.w3.org/2000/svg">' +
      '<defs><linearGradient id="dlGrad" x1="0" y1="0" x2="0" y2="1">' +
      '<stop offset="0%" stop-color="#3ee0d0" stop-opacity="0.32"/>' +
      '<stop offset="100%" stop-color="#3ee0d0" stop-opacity="0"/>' +
      '</linearGradient></defs>' +
      '<line x1="' + padL + '" y1="' + padT + '" x2="' + (W - padR) + '" y2="' + padT + '" stroke="#8a7a5c" stroke-opacity="0.45" stroke-dasharray="3 3"/>' +
      '<line x1="' + padL + '" y1="' + (padT + plotH / 2) + '" x2="' + (W - padR) + '" y2="' + (padT + plotH / 2) + '" stroke="#8a7a5c" stroke-opacity="0.45" stroke-dasharray="3 3"/>' +
      '<line x1="' + padL + '" y1="' + (padT + plotH) + '" x2="' + (W - padR) + '" y2="' + (padT + plotH) + '" stroke="#8a7a5c" stroke-opacity="0.7"/>' +
      '<text x="' + (padL - 8) + '" y="' + (padT + 4) + '" fill="#8a7a5c" font-size="11" text-anchor="end">' + hi.toLocaleString() + '</text>' +
      '<text x="' + (padL - 8) + '" y="' + (padT + plotH / 2 + 4) + '" fill="#8a7a5c" font-size="11" text-anchor="end">' + midVal.toLocaleString() + '</text>' +
      '<text x="' + (padL - 8) + '" y="' + (padT + plotH + 4) + '" fill="#8a7a5c" font-size="11" text-anchor="end">' + lo.toLocaleString() + '</text>' +
      (areaPath ? '<path d="' + areaPath + '" fill="url(#dlGrad)"/>' : '') +
      (linePath ? '<path d="' + linePath + '" fill="none" stroke="#3ee0d0" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>' : '') +
      dots +
      '<text x="' + padL + '" y="' + (H - 6) + '" fill="#8a7a5c" font-size="11" text-anchor="start">' + firstLabel + '</text>' +
      (rows.length > 1 ? '<text x="' + (W - padR) + '" y="' + (H - 6) + '" fill="#8a7a5c" font-size="11" text-anchor="end">' + lastLabel + '</text>' : '') +
      '</svg>';

    if (noteEl) {
      noteEl.textContent = rows.length === 1
        ? 'Daily tracking started ' + latest.date + ' — the line will grow automatically each day.'
        : 'Recorded daily via GitHub Actions (' + rows.length + ' days tracked).';
    }
    card.hidden = false;
  }

  var today = new Date().toISOString().slice(0, 10);
  Promise.all([
    fetch('data/downloads.json').then(function (r) { return r.ok ? r.json() : []; }).catch(function () { return []; }),
    fetch('https://api.cfwidget.com/1840958').then(function (r) { return r.ok ? r.json() : null; }).catch(function () { return null; })
  ]).then(function (res) {
    var rows = Array.isArray(res[0]) ? res[0].slice() : [];
    var live = res[1] && res[1].downloads && Number(res[1].downloads.total);
    if (live && live > 0) {
      if (rows.length > 0 && rows[rows.length - 1].date === today) {
        rows[rows.length - 1].total = Math.max(Number(rows[rows.length - 1].total) || 0, live);
      } else {
        rows.push({ date: today, total: live });
      }
    }
    if (rows.length > 0) renderGraph(rows);
  });
})();
