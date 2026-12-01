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
