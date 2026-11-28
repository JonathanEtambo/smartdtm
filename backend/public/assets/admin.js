const body = document.body;
const menuButton = document.querySelector('.menu');
const scrim = document.querySelector('.nav-scrim');

function closeNavigation() {
  body.classList.remove('nav-open');
  menuButton?.setAttribute('aria-expanded', 'false');
}

menuButton?.addEventListener('click', () => {
  const isOpen = body.classList.toggle('nav-open');
  menuButton.setAttribute('aria-expanded', String(isOpen));
});
scrim?.addEventListener('click', closeNavigation);
document.querySelectorAll('aside nav a').forEach(link => link.addEventListener('click', closeNavigation));
document.addEventListener('keydown', event => { if (event.key === 'Escape') closeNavigation(); });
document.addEventListener('click', event => {
  if (event.target.matches('[data-confirm]') && !confirm(event.target.dataset.confirm)) event.preventDefault();
});
document.addEventListener('input', event => {
  if (event.target.name === 'slug') {
    const stream = document.querySelector('[name="stream_url"]');
    if (stream && !stream.dataset.manual) stream.value = `${window.location.origin}/${event.target.value}/index.m3u8`;
  }
  if (event.target.name === 'stream_url') event.target.dataset.manual = '1';
});
document.addEventListener('click', async event => {
  if (event.target.matches('[data-copy-stream]')) {
    const button = event.target;
    const original = button.textContent;
    try {
      await navigator.clipboard.writeText(button.dataset.copyStream);
      button.textContent = 'Lien copié.';
    } catch {
      button.textContent = 'Copie impossible';
    }
    window.setTimeout(() => { button.textContent = original; }, 2200);
  }
});
document.addEventListener('submit', event => {
  const button = event.target.querySelector('button[type="submit"], button:not([type])');
  if (button && event.target.checkValidity()) {
    button.setAttribute('aria-busy', 'true');
    window.setTimeout(() => { button.disabled = true; }, 0);
  }
});
