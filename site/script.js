// Screenshot lightbox
(function () {
  var box = document.getElementById('lightbox');
  if (!box) return;

  var img = box.querySelector('img');
  var closeBtn = box.querySelector('.lightbox-close');

  function open(src, alt) {
    img.src = src;
    img.alt = alt || '';
    box.hidden = false;
    document.body.style.overflow = 'hidden';
    closeBtn.focus();
  }

  function close() {
    box.hidden = true;
    img.removeAttribute('src');
    document.body.style.overflow = '';
  }

  document.querySelectorAll('.shot-btn').forEach(function (btn) {
    btn.addEventListener('click', function () {
      open(btn.getAttribute('data-src'), btn.getAttribute('data-alt'));
    });
  });

  box.addEventListener('click', function (e) {
    if (e.target !== img) close();
  });

  document.addEventListener('keydown', function (e) {
    if (!box.hidden && (e.key === 'Escape' || e.key === 'Enter')) close();
  });
})();
