(() => {
  'use strict';
  document.documentElement.classList.add('js-ready');
  const reduced = window.matchMedia('(prefers-reduced-motion: reduce)');
  const header = document.getElementById('site-header');
  const toggle = header?.querySelector('.menu-toggle');
  const nav = document.getElementById('site-navigation');
  if (header && toggle && nav) {
    const closeMenu = () => {
      header.classList.remove('menu-open');
      toggle.setAttribute('aria-expanded', 'false');
      toggle.setAttribute('aria-label', 'Ouvrir le menu');
    };
    toggle.addEventListener('click', () => {
      const open = !header.classList.contains('menu-open');
      header.classList.toggle('menu-open', open);
      toggle.setAttribute('aria-expanded', String(open));
      toggle.setAttribute('aria-label', open ? 'Fermer le menu' : 'Ouvrir le menu');
      if (open) nav.querySelector('a')?.focus();
    });
    nav.querySelectorAll('a').forEach(link => link.addEventListener('click', closeMenu));
    document.addEventListener('keydown', event => {
      if (event.key === 'Escape' && header.classList.contains('menu-open')) {
        closeMenu();
        toggle.focus();
      }
    });
    document.addEventListener('click', event => {
      if (!header.contains(event.target)) closeMenu();
    });
    const updateHeader = () => header.classList.toggle('scrolled', window.scrollY > 48);
    updateHeader();
    window.addEventListener('scroll', updateHeader, {passive: true});
  }

  if ('IntersectionObserver' in window) {
    const reveal = new IntersectionObserver(entries => {
      for (const entry of entries) {
        if (entry.isIntersecting) {
          entry.target.classList.add('visible');
          reveal.unobserve(entry.target);
        }
      }
    }, {threshold: .08, rootMargin: '0px 0px 50px 0px'});
    document.querySelectorAll('[data-reveal]').forEach(element => reveal.observe(element));
    const sections = [...document.querySelectorAll('main section[id]')];
    const sectionSpy = new IntersectionObserver(entries => {
      for (const entry of entries) {
        if (!entry.isIntersecting) continue;
        nav?.querySelectorAll('a[href^="#"]').forEach(link => {
          if (link.getAttribute('href') === `#${entry.target.id}`)
            link.setAttribute('aria-current', 'location');
          else link.removeAttribute('aria-current');
        });
      }
    }, {rootMargin: '-25% 0px -60% 0px'});
    sections.forEach(section => sectionSpy.observe(section));
  } else {
    document.documentElement.classList.add('no-motion');
  }

  const scene = document.querySelector('[data-tilt]');
  if (scene && !reduced.matches && window.matchMedia('(pointer: fine)').matches) {
    let frame = 0;
    scene.addEventListener('pointermove', event => {
      const bounds = scene.getBoundingClientRect();
      const x = (event.clientX - bounds.left) / bounds.width - .5;
      const y = (event.clientY - bounds.top) / bounds.height - .5;
      cancelAnimationFrame(frame);
      frame = requestAnimationFrame(() => {
        scene.style.setProperty('--tilt-x', `${(-y * 8).toFixed(2)}deg`);
        scene.style.setProperty('--tilt-y', `${(x * 8).toFixed(2)}deg`);
      });
    });
    scene.addEventListener('pointerleave', () => {
      scene.style.setProperty('--tilt-x', '0deg');
      scene.style.setProperty('--tilt-y', '0deg');
    });
  }

  const carousel = document.querySelector('[data-carousel]');
  if (!carousel) return;
  const slides = [...carousel.querySelectorAll('[data-slide]')];
  const current = carousel.querySelector('[data-current]');
  const progress = carousel.querySelector('[data-progress]');
  const prev = carousel.querySelector('[data-prev]');
  const next = carousel.querySelector('[data-next]');
  if (!slides.length) return;
  let index = 0, inView = true, pauseUntil = 0, touchStart = null;
  const show = value => {
    index = (value + slides.length) % slides.length;
    slides.forEach((slide, position) => {
      slide.classList.toggle('is-active', position === index);
      slide.classList.toggle('is-prev', slides.length > 2 && position === (index - 1 + slides.length) % slides.length);
      slide.classList.toggle('is-next', slides.length > 1 && position === (index + 1) % slides.length);
      slide.setAttribute('aria-hidden', String(position !== index));
      slide.querySelectorAll('a').forEach(link => { link.tabIndex = position === index ? 0 : -1; });
    });
    if (current) current.textContent = String(index + 1).padStart(2, '0');
    if (progress) progress.style.width = `${((index + 1) / slides.length) * 100}%`;
  };
  const manual = direction => { pauseUntil = Date.now() + 12000; show(index + direction); };
  prev?.addEventListener('click', () => manual(-1));
  next?.addEventListener('click', () => manual(1));
  carousel.addEventListener('keydown', event => {
    if (event.key === 'ArrowLeft' || event.key === 'ArrowRight') {
      event.preventDefault();
      manual(event.key === 'ArrowRight' ? 1 : -1);
    }
  });
  carousel.addEventListener('pointerdown', event => {
    if (event.pointerType === 'touch') touchStart = event.clientX;
  });
  carousel.addEventListener('pointerup', event => {
    if (touchStart === null) return;
    const distance = event.clientX - touchStart;
    touchStart = null;
    if (Math.abs(distance) > 45) manual(distance < 0 ? 1 : -1);
  });
  carousel.addEventListener('mouseenter', () => { pauseUntil = Date.now() + 7000; });
  carousel.addEventListener('focusin', () => { pauseUntil = Date.now() + 12000; });
  if ('IntersectionObserver' in window) {
    new IntersectionObserver(entries => { inView = entries[0]?.isIntersecting ?? false; },
      {threshold: .25}).observe(carousel);
  }
  show(0);
  if (slides.length < 2) {
    carousel.querySelector('.carousel-controls')?.remove();
  } else {
    window.setInterval(() => {
      if (!document.hidden && inView && !reduced.matches && Date.now() > pauseUntil) show(index + 1);
    }, 6500);
  }
})();
