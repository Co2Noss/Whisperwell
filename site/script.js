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
    'Whisperwell 1.2 | WoW 12.1.7 (120107) | Forever=false',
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

    if (errs > 0 || errLines.length > 0) {
      addFinding('finding-err', 'Captured ' + Math.max(errs, errLines.length) + ' error(s): ' + (errLines.map(function (l) { return l.trim(); }).join(' | ') || 'see log'));
    } else if (ready === 'true') {
      addFinding('finding-ok', 'No host call errors were recorded in this session.');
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
