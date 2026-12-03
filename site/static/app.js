(function () {
  var root = document.documentElement;
  var button = document.getElementById('theme-toggle');
  if (!button) return;

  function label() {
    var dark = root.dataset.theme === 'dark';
    var light = button.dataset.labelLight || 'Switch to light';
    var darkLabel = button.dataset.labelDark || 'Switch to dark';
    button.setAttribute('aria-label', dark ? light : darkLabel);
    button.title = button.getAttribute('aria-label');
    button.dataset.theme = root.dataset.theme;
  }

  button.addEventListener('click', function () {
    var next = root.dataset.theme === 'dark' ? 'light' : 'dark';
    root.dataset.theme = next;
    try {
      localStorage.setItem('fus-theme', next);
    } catch (e) {}
    label();
  });

  // Follow the system when the visitor never chose a theme.
  try {
    var media = window.matchMedia('(prefers-color-scheme: light)');
    media.addEventListener('change', function (event) {
      if (localStorage.getItem('fus-theme')) return;
      root.dataset.theme = event.matches ? 'light' : 'dark';
      label();
    });
  } catch (e) {}

  label();
})();

// Language menu: a native <details> dropdown, closed on outside click and
// Escape so it behaves like the rest of the header's popovers.
(function () {
  var menu = document.querySelector('.lang-menu');
  if (!menu) return;

  document.addEventListener('click', function (event) {
    if (menu.open && !menu.contains(event.target)) menu.open = false;
  });

  document.addEventListener('keydown', function (event) {
    if (event.key !== 'Escape' || !menu.open) return;
    menu.open = false;
    var summary = menu.querySelector('summary');
    if (summary) summary.focus();
  });

  menu.addEventListener('click', function (event) {
    if (event.target.closest('a')) menu.open = false;
  });
})();
