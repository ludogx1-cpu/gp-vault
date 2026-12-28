// Gives Cloudflare Zaraz's cookie banner the Golden Paw look on every page.
// It only changes how the banner looks; choices are handled in /consent.js.
// The banner is a <dialog> that scrolls as a whole, so keep it that way: hiding
// its overflow makes some of the choices impossible to reach on small screens.
(function (d) {
  var CSS = [
    ':host { color-scheme: dark; }',
    '.cf_modal { background-color: #1A1A1A !important; color: #E8E4D8 !important; border: 1px solid #3A3A3A !important; border-radius: 18px !important; font-family: Inter, system-ui, sans-serif !important; max-height: calc(100vh - 24px) !important; overflow-y: auto !important; overscroll-behavior: contain; }',
    '.cf_modal h2, .cf_modal h3, .cf_modal strong { color: #FFFFFF !important; }',
    '.cf_modal a { color: #E2BE48 !important; }',
    '.cf_modal hr { background-color: #3A3A3A !important; }',
    '.cf_modal li, .cf_modal p, .cf_modal summary { font-size: 14px !important; line-height: 1.48 !important; color: #D4D0C4 !important; text-align: left !important; }',
    '.cf_modal .cf_label { font-size: 13px !important; color: #F2EFE6 !important; }',
    '.cf_modal input[type="checkbox"] { accent-color: #C9A227; }',
    '.cf_modal .cf_consent-vendorlist-button { color: #E2BE48 !important; font-size: 14px !important; }',
    '.cf_modal .cf_consent-buttons { position: sticky !important; bottom: calc(-1 * var(--padding)) !important; z-index: 2; background-color: #1A1A1A !important; border-top: 1px solid #3A3A3A !important; }',
    // Accept and Reject look the same on purpose: UK rules expect saying no to be as easy as saying yes.
    '.cf_modal .cf_button { height: auto !important; line-height: 1.2 !important; padding: 10px 16px !important; font-size: 14px !important; font-weight: 700 !important; border-radius: 999px !important; background-color: #C9A227 !important; color: #121212 !important; }',
    '.cf_modal .cf_button--save { background-color: #2A2A2A !important; color: #FFFFFF !important; border: 1px solid #5A5A5A !important; }',
    '.cf_modal .cf_button:hover { filter: brightness(1.1); }',
    '.cf_modal :focus-visible { outline: 2px solid #E2BE48 !important; outline-offset: 2px !important; }'
  ].join('\n');

  function style() {
    var host = d.querySelector('.cf_modal_container');
    var root = host && host.shadowRoot;
    if (!root || root.getElementById('gp-cookie-banner')) return;
    var el = d.createElement('style');
    el.id = 'gp-cookie-banner';
    el.textContent = CSS;
    root.appendChild(el);
  }

  function start() {
    style();
    if (typeof MutationObserver === 'function') new MutationObserver(style).observe(d.body, { childList: true });
  }
  if (d.body) start();
  else d.addEventListener('DOMContentLoaded', start);
})(document);
