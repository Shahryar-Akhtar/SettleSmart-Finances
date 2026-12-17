// SettleSmart Luxury Landing Page Scripts

const THEME_STORAGE_KEY = 'settlesmart-theme';

function getSystemTheme() {
  return (window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches) ? 'dark' : 'light';
}

function getStoredTheme() {
  try {
    const saved = localStorage.getItem(THEME_STORAGE_KEY);
    if (saved === 'dark' || saved === 'light') return saved;
  } catch (e) {}
  return null;
}

function updateThemeIcons(theme) {
  const sun = document.getElementById('theme-icon-sun');
  const moon = document.getElementById('theme-icon-moon');
  if (sun) {
    sun.style.setProperty('display', theme === 'dark' ? 'flex' : 'none', 'important');
  }
  if (moon) {
    moon.style.setProperty('display', theme === 'light' ? 'flex' : 'none', 'important');
  }
}

function applyTheme(theme) {
  const t = (theme === 'light') ? 'light' : 'dark';
  document.documentElement.setAttribute('data-theme', t);
  if (document.body) {
    document.body.setAttribute('data-theme', t);
  }
  updateThemeIcons(t);
}

function initTheme() {
  const theme = getStoredTheme() || getSystemTheme();
  applyTheme(theme);
}

// Robust debounced toggle function
let _toggleCooldown = false;
function toggleTheme(e) {
  if (e) {
    if (typeof e.preventDefault === 'function') e.preventDefault();
    if (typeof e.stopPropagation === 'function') e.stopPropagation();
  }
  if (_toggleCooldown) return;
  _toggleCooldown = true;
  setTimeout(() => { _toggleCooldown = false; }, 200);

  const active = document.documentElement.getAttribute('data-theme') || getSystemTheme();
  const next = (active === 'dark') ? 'light' : 'dark';
  applyTheme(next);
  try {
    localStorage.setItem(THEME_STORAGE_KEY, next);
  } catch (err) {}
}

window.toggleTheme = toggleTheme;

// Smoothly scrolls so that the Google Play and iOS App Store buttons are centered on screen
function scrollToDownload(smooth = true) {
  const downloadEl = document.getElementById('download');
  if (downloadEl) {
    downloadEl.scrollIntoView({
      behavior: smooth ? 'smooth' : 'auto',
      block: 'center',
      inline: 'nearest'
    });
  }
}
window.scrollToDownload = scrollToDownload;

// Initialize theme immediately
initTheme();

// Listen for dynamic OS theme changes
if (window.matchMedia) {
  window.matchMedia('(prefers-color-scheme: dark)').addEventListener('change', (e) => {
    if (!getStoredTheme()) {
      applyTheme(e.matches ? 'dark' : 'light');
    }
  });
}

document.addEventListener('DOMContentLoaded', () => {
  // Sync theme and icons on DOM ready
  const current = document.documentElement.getAttribute('data-theme') || getSystemTheme();
  applyTheme(current);

  // 1. Theme Button Listener
  const themeToggle = document.getElementById('theme-toggle');
  if (themeToggle) {
    themeToggle.addEventListener('click', (e) => {
      toggleTheme(e);
    });
  }

  // 2. Smooth Anchor Navigation with Center Viewport for #download
  document.querySelectorAll('a[href^="#"]').forEach(anchor => {
    anchor.addEventListener('click', function(e) {
      const targetId = this.getAttribute('href');
      if (!targetId) return;

      if (targetId === '#' || targetId === '#top') {
        e.preventDefault();
        window.scrollTo({ top: 0, behavior: 'smooth' });
        try {
          history.pushState(null, '', window.location.pathname);
        } catch (err) {}
        return;
      }

      if (targetId === '#download') {
        e.preventDefault();
        scrollToDownload(true);
        try {
          history.pushState(null, '', '#download');
        } catch (err) {}
        return;
      }

      const targetEl = document.querySelector(targetId);
      if (targetEl) {
        e.preventDefault();
        targetEl.scrollIntoView({ behavior: 'smooth', block: 'start' });
        try {
          history.pushState(null, '', targetId);
        } catch (err) {}
      }
    });
  });

  // Handle direct navigation to #download on page load
  if (window.location.hash === '#download') {
    setTimeout(() => {
      scrollToDownload(false);
    }, 150);
  }

  window.addEventListener('hashchange', () => {
    if (window.location.hash === '#download') {
      scrollToDownload(true);
    }
  });

  // 3. Live Interactive Split Calculator
  const billInput = document.getElementById('calc-amount');
  const peopleSlider = document.getElementById('calc-people-slider');
  const peopleCountDisplay = document.getElementById('calc-people-count');
  const resultDisplay = document.getElementById('calc-result');
  const customList = document.getElementById('calc-breakdown-list');

  function updateCalculator() {
    if (!billInput || !peopleSlider || !resultDisplay) return;

    let total = parseFloat(billInput.value) || 0;
    let people = parseInt(peopleSlider.value, 10) || 1;
    peopleCountDisplay.textContent = people;

    let perPerson = total > 0 ? (total / people) : 0;
    
    // Animate the result
    animateValue(resultDisplay, parseFloat(resultDisplay.getAttribute('data-val') || 0), perPerson, 350);
    resultDisplay.setAttribute('data-val', perPerson);

    if (customList) {
      customList.innerHTML = '';
      const sampleNames = ['You (Paid total)', 'Alex M.', 'Sarah K.', 'Jordan L.', 'David R.', 'Elena W.', 'Marcus B.', 'Chloe T.'];
      for (let i = 0; i < Math.min(people, 4); i++) {
        const row = document.createElement('div');
        row.className = 'tx-row-ui';
        row.innerHTML = `
          <div class="tx-row-left">
            <div class="tx-icon-circle" style="background: rgba(16, 185, 129, 0.15); color: #34D399;">
              ${i === 0 ? '👑' : '👤'}
            </div>
            <div>
              <div class="tx-title">${sampleNames[i]}</div>
              <div class="tx-subtitle">${i === 0 ? 'Collects from all' : 'Sends to You'}</div>
            </div>
          </div>
          <div class="tx-amount">$${perPerson.toFixed(2)}</div>
        `;
        customList.appendChild(row);
      }
    }
  }

  function animateValue(elem, start, end, duration) {
    if (isNaN(start)) start = 0;
    const range = end - start;
    let startTime = null;

    function step(timestamp) {
      if (!startTime) startTime = timestamp;
      const progress = Math.min((timestamp - startTime) / duration, 1);
      const current = start + range * progress;
      elem.textContent = `$${current.toFixed(2)}`;
      if (progress < 1) {
        requestAnimationFrame(step);
      }
    }
    requestAnimationFrame(step);
  }

  if (billInput && peopleSlider) {
    billInput.addEventListener('input', updateCalculator);
    peopleSlider.addEventListener('input', updateCalculator);
    updateCalculator();
  }

  // 4. Interactive FAQ Accordion
  const faqItems = document.querySelectorAll('.faq-item');
  faqItems.forEach(item => {
    const question = item.querySelector('.faq-question');
    if (question) {
      question.addEventListener('click', () => {
        const isActive = item.classList.contains('active');
        faqItems.forEach(i => i.classList.remove('active'));
        if (!isActive) {
          item.classList.add('active');
        }
      });
    }
  });

  // 5. 3D Tilt Effect on Device Mockup
  const phoneWrapper = document.querySelector('.mockup-wrapper');
  const phone = document.querySelector('.device-phone');

  if (phoneWrapper && phone) {
    phoneWrapper.addEventListener('mousemove', (e) => {
      const rect = phoneWrapper.getBoundingClientRect();
      const x = e.clientX - rect.left - rect.width / 2;
      const y = e.clientY - rect.top - rect.height / 2;

      const rotateX = (-y / rect.height) * 16;
      const rotateY = (x / rect.width) * 16;

      phone.style.transform = `perspective(1000px) rotateX(${rotateX}deg) rotateY(${rotateY}deg) translateY(-6px)`;
    });

    phoneWrapper.addEventListener('mouseleave', () => {
      phone.style.transform = 'perspective(1000px) rotateX(0deg) rotateY(0deg) translateY(0px)';
    });
  }

  // 6. Copy Email Helper with Visual Feedback
  const emailTriggers = document.querySelectorAll('.copy-email-btn');
  emailTriggers.forEach(btn => {
    btn.addEventListener('click', (e) => {
      e.preventDefault();
      navigator.clipboard.writeText('settlesmart.app@gmail.com').then(() => {
        const originalText = btn.textContent;
        btn.textContent = 'Copied to clipboard! ✓';
        setTimeout(() => {
          btn.textContent = originalText;
        }, 2200);
      });
    });
  });
});
