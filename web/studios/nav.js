/* Shared responsive mobile menu for Golden Paw static pages. */
(function () {
  function initNav() {
    var nav = document.querySelector('nav');
    if (!nav || nav.dataset.navInit === '1') return;

    var linksWrap = nav.querySelector('.nav-links');
    if (!linksWrap) return;

    var links = Array.prototype.slice.call(linksWrap.querySelectorAll('a'));
    if (!links.length) return;

    nav.dataset.navInit = '1';
    nav.classList.add('nav-enhanced');

    var btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'nav-toggle';
    btn.setAttribute('aria-expanded', 'false');
    btn.setAttribute('aria-label', 'Open navigation menu');
    btn.setAttribute('aria-controls', 'gp-mobile-nav-drawer');
    btn.innerHTML =
      '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" aria-hidden="true">' +
      '<line class="bar-top" x1="3" y1="6" x2="21" y2="6"></line>' +
      '<line class="bar-mid" x1="3" y1="12" x2="21" y2="12"></line>' +
      '<line class="bar-bot" x1="3" y1="18" x2="21" y2="18"></line>' +
      '</svg>';

    var drawer = document.createElement('div');
    drawer.id = 'gp-mobile-nav-drawer';
    drawer.className = 'nav-drawer';
    drawer.hidden = true;

    links.forEach(function (orig) {
      var clone = orig.cloneNode(true);
      clone.addEventListener('click', function () {
        setOpen(false);
      });
      drawer.appendChild(clone);
    });

    function setOpen(open) {
      btn.setAttribute('aria-expanded', open ? 'true' : 'false');
      btn.setAttribute('aria-label', open ? 'Close navigation menu' : 'Open navigation menu');
      nav.classList.toggle('nav-open', open);
      drawer.style.top = nav.offsetHeight + 'px';
      drawer.hidden = !open;
    }

    btn.addEventListener('click', function (e) {
      e.stopPropagation();
      setOpen(drawer.hidden);
    });

    document.addEventListener('click', function (e) {
      if (!drawer.hidden && !nav.contains(e.target) && !drawer.contains(e.target)) {
        setOpen(false);
      }
    });

    document.addEventListener('keydown', function (e) {
      if (e.key === 'Escape' && !drawer.hidden) {
        setOpen(false);
        btn.focus();
      }
    });

    window.addEventListener('resize', function () {
      if (window.innerWidth > 1100 && !drawer.hidden) {
        setOpen(false);
      }
    });

    linksWrap.appendChild(btn);
    nav.insertAdjacentElement('afterend', drawer);
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', initNav);
  } else {
    initNav();
  }
})();
