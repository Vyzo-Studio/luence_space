const siteHeader = document.getElementById('site-header');
const menuToggle = document.getElementById('menu-toggle');
const mainNav = document.getElementById('main-nav');
const navLinks = document.querySelectorAll('[data-nav-section]');
const sections = document.querySelectorAll('[data-section]');
const revealElements = document.querySelectorAll('.reveal');

let portfolioFilters = document.querySelectorAll('.portfolio-filter');
let portfolioItems = document.querySelectorAll('.portfolio-item');
const portfolioCount = document.getElementById('portfolio-count');
const portfolioLightbox = document.getElementById('portfolio-lightbox');
const lightboxImage = document.getElementById('lightbox-image');
const lightboxTitle = document.getElementById('lightbox-title');
const lightboxCounter = document.getElementById('lightbox-counter');
const lightboxClose = document.getElementById('lightbox-close');
const lightboxPrev = document.getElementById('lightbox-prev');
const lightboxNext = document.getElementById('lightbox-next');

const bookingForm = document.getElementById('booking-form');
const bookingName = document.getElementById('booking-name');
const bookingPhone = document.getElementById('booking-phone');
const bookingService = document.getElementById('booking-service');
const bookingDays = document.getElementById('booking-days');
const bookingTimes = document.getElementById('booking-times');
const bookingMessage = document.getElementById('booking-form-message');
const bookingSubmit = document.getElementById('booking-submit');
const bookingServiceMeta = document.getElementById('booking-service-meta');
const summaryService = document.getElementById('summary-service');
const summaryPrice = document.getElementById('summary-price');
const summaryDate = document.getElementById('summary-date');
const summaryTime = document.getElementById('summary-time');
const serviceGrid=document.querySelector('.services-grid'),serviceTemplates=new Map([...document.querySelectorAll('.service-card')].map(card=>[card.dataset.service,card.cloneNode(true)]));

let activeLightboxIndex = 0;
let returnFocus=null, activeLook=null, lookFilter='todos', availabilityEpoch=0, availabilityReady=false, dayOffset=0, reservationLocked=false, reservationTimer=null;

function getBrazilDateValue(date = new Date()) {
  const formatter = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'America/Sao_Paulo',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit'
  });

  const parts = formatter.formatToParts(date);
  const year = parts.find(part => part.type === 'year')?.value;
  const month = parts.find(part => part.type === 'month')?.value;
  const day = parts.find(part => part.type === 'day')?.value;

  return `${year}-${month}-${day}`;
}

function addDaysToBrazilDate(dateValue, days) {
  const [year, month, day] = dateValue.split('-').map(Number);
  const date = new Date(Date.UTC(year, month - 1, day + days, 12, 0, 0));

  const formatter = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'America/Sao_Paulo',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit'
  });

  const parts = formatter.formatToParts(date);
  const formattedYear = parts.find(part => part.type === 'year')?.value;
  const formattedMonth = parts.find(part => part.type === 'month')?.value;
  const formattedDay = parts.find(part => part.type === 'day')?.value;

  return `${formattedYear}-${formattedMonth}-${formattedDay}`;
}

function getSelectedDateWeekday(dateValue) {
  const [year, month, day] = dateValue.split('-').map(Number);
  const date = new Date(Date.UTC(year, month - 1, day, 12, 0, 0));

  return new Intl.DateTimeFormat('pt-BR', {
    timeZone: 'America/Sao_Paulo',
    weekday: 'long'
  }).format(date).toLowerCase();
}

function formatBrazilDate(dateValue) {
  const [year, month, day] = dateValue.split('-').map(Number);
  const date = new Date(Date.UTC(year, month - 1, day, 12, 0, 0));

  return new Intl.DateTimeFormat('pt-BR', {
    timeZone: 'America/Sao_Paulo',
    day: '2-digit',
    month: '2-digit',
    year: 'numeric'
  }).format(date);
}

function openMenu() {
  menuToggle?.classList.add('is-active');
  mainNav?.classList.add('is-open');
  document.body.classList.add('menu-open');
  menuToggle?.setAttribute('aria-expanded', 'true');
  menuToggle?.setAttribute('aria-label', 'Fechar menu');
}

function closeMenu() {
  menuToggle?.classList.remove('is-active');
  mainNav?.classList.remove('is-open');
  document.body.classList.remove('menu-open');
  menuToggle?.setAttribute('aria-expanded', 'false');
  menuToggle?.setAttribute('aria-label', 'Abrir menu');
}

function toggleMenu() {
  if (mainNav?.classList.contains('is-open')) {
    closeMenu();
    return;
  }

  openMenu();
}

menuToggle?.addEventListener('click', toggleMenu);

mainNav?.querySelectorAll('a').forEach(link => {
  link.addEventListener('click', closeMenu);
});

document.addEventListener('click', event => {
  if (
    !document.body.classList.contains('menu-open') ||
    mainNav?.contains(event.target) ||
    menuToggle?.contains(event.target)
  ) {
    return;
  }

  closeMenu();
});

window.addEventListener('resize', () => {
  if (window.innerWidth > 900) {
    closeMenu();
  }
});

function updateHeaderState() {
  siteHeader?.classList.toggle('is-scrolled', window.scrollY > 18);
}

window.addEventListener('scroll', updateHeaderState, { passive: true });
updateHeaderState();

if ('IntersectionObserver' in window) {
  const sectionObserver = new IntersectionObserver(entries => {
    entries.forEach(entry => {
      if (!entry.isIntersecting) {
        return;
      }

      navLinks.forEach(link => {
        const isCurrent = link.dataset.navSection === entry.target.id;
        link.classList.toggle('is-active', isCurrent);

        if (isCurrent) {
          link.setAttribute('aria-current', 'page');
        } else {
          link.removeAttribute('aria-current');
        }
      });
    });
  }, {
    rootMargin: '-30% 0px -58% 0px',
    threshold: 0
  });

  sections.forEach(section => sectionObserver.observe(section));
}

revealElements.forEach(element => {
  const delay = Number(element.dataset.revealDelay || 0);
  element.style.setProperty('--reveal-delay', `${delay}ms`);
});

if ('IntersectionObserver' in window && !window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
  const revealObserver = new IntersectionObserver(entries => {
    entries.forEach(entry => {
      if (!entry.isIntersecting) {
        return;
      }

      entry.target.classList.add('is-visible');
      revealObserver.unobserve(entry.target);
    });
  }, {
    threshold: 0.12,
    rootMargin: '0px 0px -45px 0px'
  });

  revealElements.forEach(element => revealObserver.observe(element));
} else {
  revealElements.forEach(element => element.classList.add('is-visible'));
}

function getVisiblePortfolioItems() {
  return [...portfolioItems].filter(item => !item.classList.contains('is-hidden'));
}

function updatePortfolioCount() {
  if (!portfolioCount) {
    return;
  }

  const total = getVisiblePortfolioItems().length;
  portfolioCount.textContent = String(total).padStart(2, '0');
}

const lookSearch=document.getElementById('look-search'),lookGrid=document.getElementById('portfolio-grid');
const normalizeLook=v=>String(v||'').normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase();
function filterLooks(){const term=normalizeLook(lookSearch.value.trim());for(const item of portfolioItems){const categories=item.dataset.category.split(' ');const text=normalizeLook(item.textContent+' '+item.querySelector('img').alt);item.classList.toggle('is-hidden',!(lookFilter==='todos'||categories.includes(lookFilter))||!text.includes(term))}updatePortfolioCount();document.getElementById('look-empty').hidden=getVisiblePortfolioItems().length!==0;lookGrid.scrollLeft=0}
function wireFilters(){for(const b of portfolioFilters)b.addEventListener('click',()=>{lookFilter=b.dataset.filter;for(const x of portfolioFilters){x.classList.toggle('is-active',x===b);x.setAttribute('aria-pressed',String(x===b))}filterLooks()})}wireFilters();
lookSearch.addEventListener('input',filterLooks);
document.getElementById('look-clear').addEventListener('click',()=>{lookSearch.value='';portfolioFilters[0].click();lookSearch.focus()});
for(const [id,dir] of [['look-prev',-1],['look-next',1]])document.getElementById(id).addEventListener('click',()=>lookGrid.scrollBy({left:dir*Math.max(250,lookGrid.clientWidth*.65),behavior:matchMedia('(prefers-reduced-motion: reduce)').matches?'instant':'smooth'}));
function chooseLook(item){if(!item)return;activeLook={id:item.dataset.look,title:item.querySelector('.portfolio-meta strong').textContent};document.getElementById('selected-look-name').textContent=activeLook.title;document.getElementById('selected-look').hidden=false;if(!portfolioLightbox.hidden)closeLightbox();document.getElementById('agendar').scrollIntoView({block:'start'});if(item.dataset.service&&bookingServices.some(s=>s.id===item.dataset.service)){bookingService.value=item.dataset.service;handleBookingServiceChange()}bookingService.focus({preventScroll:true})}
function wireLooks(){for(const item of portfolioItems){item.querySelector('.look-choose').addEventListener('click',()=>chooseLook(item));item.querySelector('.look-share').addEventListener('click',async e=>{const url=new URL(location.href);url.hash=item.id;try{await navigator.clipboard.writeText(url.href);e.target.textContent='Link copiado'}catch{e.target.textContent='Link: '+url.hash;history.replaceState(null,'',url.hash)}})}}wireLooks();
document.getElementById('remove-look').addEventListener('click',()=>{activeLook=null;document.getElementById('selected-look').hidden=true;bookingService.focus()});
document.getElementById('lightbox-choose').addEventListener('click',()=>chooseLook(getVisiblePortfolioItems()[activeLightboxIndex]));
function renderLightbox(index) {
  const visibleItems = getVisiblePortfolioItems();

  if (!visibleItems.length || !lightboxImage || !lightboxTitle || !lightboxCounter) {
    return;
  }

  activeLightboxIndex = (index + visibleItems.length) % visibleItems.length;
  const item = visibleItems[activeLightboxIndex];
  const image = item.querySelector('img');
  const title = item.querySelector('.portfolio-meta strong')?.textContent?.trim() || '';

  if (!image) {
    return;
  }

  if(image.dataset.asset){const requested=item.dataset.look;lightboxImage.removeAttribute('src');loadPortfolioAsset(image).then(src=>{if(src&&getVisiblePortfolioItems()[activeLightboxIndex]?.dataset.look===requested&&!portfolioLightbox.hidden)lightboxImage.src=src})}else lightboxImage.src = image.currentSrc || image.src;
  lightboxImage.alt = image.alt || '';
  lightboxTitle.textContent = title;
  const related=document.getElementById('lightbox-colors');related.hidden=!colorCatalog.some(c=>c.data.looks.includes(item.dataset.look));related.href='cores.html?look='+encodeURIComponent(item.dataset.look);
  document.getElementById('lightbox-description').textContent=[item.querySelector('.portfolio-meta small')?.textContent,item.dataset.description].filter(Boolean).join(' · ');
  lightboxCounter.textContent = `${String(activeLightboxIndex + 1).padStart(2, '0')} / ${String(visibleItems.length).padStart(2, '0')}`;
}

function openLightbox(item) {
  if (!portfolioLightbox) {
    return;
  }

  const visibleItems = getVisiblePortfolioItems();
  const index = visibleItems.indexOf(item);

  if (index < 0) {
    return;
  }

  returnFocus=document.activeElement;
  renderLightbox(index);
  portfolioLightbox.hidden = false;
  portfolioLightbox.setAttribute('aria-hidden', 'false');
  document.body.classList.add('lightbox-open');
  for(const el of document.querySelectorAll('body > header,body > main,body > footer,body > .mobile-booking-cta,body > .signature-skip'))el.inert=true;
  lightboxClose?.focus();
}

function closeLightbox() {
  if (!portfolioLightbox || !lightboxImage) {
    return;
  }

  portfolioLightbox.hidden = true;
  portfolioLightbox.setAttribute('aria-hidden', 'true');
  lightboxImage.src = '';
  document.body.classList.remove('lightbox-open');
  for(const el of document.querySelectorAll('body > header,body > main,body > footer,body > .mobile-booking-cta,body > .signature-skip'))el.inert=false;
  returnFocus?.focus({preventScroll:true});
}

function wireLightbox(){portfolioItems.forEach(item=>item.querySelector('.portfolio-card')?.addEventListener('click',()=>openLightbox(item)))}wireLightbox();

lightboxClose?.addEventListener('click', closeLightbox);
lightboxPrev?.addEventListener('click', () => renderLightbox(activeLightboxIndex - 1));
lightboxNext?.addEventListener('click', () => renderLightbox(activeLightboxIndex + 1));

portfolioLightbox?.addEventListener('click', event => {
  if (event.target === portfolioLightbox) {
    closeLightbox();
  }
});

document.addEventListener('keydown', event => {
  if (event.key === 'Escape') {
    closeMenu();

    if (portfolioLightbox && !portfolioLightbox.hidden) {
      closeLightbox();
    }
  }

  if (!portfolioLightbox || portfolioLightbox.hidden) {
    return;
  }

  if(event.key==='Tab'){const controls=[...portfolioLightbox.querySelectorAll('button:not(:disabled),a[href]:not([hidden])')];const first=controls[0],last=controls.at(-1);if(event.shiftKey&&document.activeElement===first){event.preventDefault();last.focus()}else if(!event.shiftKey&&document.activeElement===last){event.preventDefault();first.focus()}}
  if (event.key === 'ArrowLeft') {
    renderLightbox(activeLightboxIndex - 1);
  }

  if (event.key === 'ArrowRight') {
    renderLightbox(activeLightboxIndex + 1);
  }
});

let bookingServices = [];
let selectedBookingService = null;
let selectedBookingDate = '';
let selectedBookingTime = '';
let unavailableSlots = new Set();
let bookingRequestInProgress = false;
let pendingServiceId = '';

function digitsOnly(value) {
  return String(value || '').replace(/\D/g, '');
}

function formatPhoneInput(value) {
  const digits = digitsOnly(value).slice(0, 11);

  if (digits.length <= 2) {
    return digits;
  }

  if (digits.length <= 6) {
    return `(${digits.slice(0, 2)}) ${digits.slice(2)}`;
  }

  if (digits.length <= 10) {
    return `(${digits.slice(0, 2)}) ${digits.slice(2, 6)}-${digits.slice(6)}`;
  }

  return `(${digits.slice(0, 2)}) ${digits.slice(2, 7)}-${digits.slice(7)}`;
}

function isValidBookingName(value) {
  const name = String(value || '').trim();
  return name.length >= 2 && name.length <= 80;
}

function isValidBookingPhone(value) {
  const phone = digitsOnly(value);
  return phone.length >= 10 && phone.length <= 13;
}

function formatCurrencyFromCents(cents) {
  return new Intl.NumberFormat('pt-BR', {
    style: 'currency',
    currency: 'BRL'
  }).format((Number(cents) || 0) / 100);
}

function formatDuration(minutes) {
  const total = Number(minutes) || 0;
  const hours = Math.floor(total / 60);
  const mins = total % 60;

  if (hours && mins) {
    return `${hours}h${String(mins).padStart(2, '0')}`;
  }

  if (hours) {
    return `${hours}h`;
  }

  return `${mins}min`;
}

function getBusinessNowParts() {
  const formatter = new Intl.DateTimeFormat('en-CA', {
    timeZone: window.LUENCE_CONFIG?.timezone || 'America/Sao_Paulo',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    hourCycle: 'h23'
  });

  const parts = formatter.formatToParts(new Date());
  const get = type => parts.find(part => part.type === type)?.value || '';

  return {
    date: `${get('year')}-${get('month')}-${get('day')}`,
    minutes: Number(get('hour')) * 60 + Number(get('minute'))
  };
}

function dateKeyToUtcDate(dateKey) {
  const [year, month, day] = dateKey.split('-').map(Number);
  return new Date(Date.UTC(year, month - 1, day, 12, 0, 0));
}

function addDaysToKey(dateKey, amount) {
  const date = dateKeyToUtcDate(dateKey);
  date.setUTCDate(date.getUTCDate() + amount);

  return `${date.getUTCFullYear()}-${String(date.getUTCMonth() + 1).padStart(2, '0')}-${String(date.getUTCDate()).padStart(2, '0')}`;
}

function isOpenScheduleDay(dateKey) {
  const anchor = dateKeyToUtcDate(window.LUENCE_CONFIG?.scheduleAnchor || '2026-10-03');
  const date = dateKeyToUtcDate(dateKey);
  const diff = Math.round((date.getTime() - anchor.getTime()) / 86400000);

  return Math.abs(diff % 2) === 0;
}

function getDayLabel(dateKey) {
  const date = dateKeyToUtcDate(dateKey);

  return {
    weekday: new Intl.DateTimeFormat('pt-BR', {
      weekday: 'short',
      timeZone: 'UTC'
    }).format(date).replace('.', ''),

    day: String(date.getUTCDate()).padStart(2, '0'),

    month: new Intl.DateTimeFormat('pt-BR', {
      month: 'short',
      timeZone: 'UTC'
    }).format(date).replace('.', '')
  };
}

function generateServiceSlots(service) {
  if (!service) {
    return [];
  }

  const start = 8 * 60;
  const end = 18 * 60 - Number(service.duration_minutes || 0);
  const slots = [];

  for (let minutes = start; minutes <= end; minutes += 30) {
    const hour = Math.floor(minutes / 60);
    const minute = minutes % 60;

    slots.push({
      value: `${String(hour).padStart(2, '0')}:${String(minute).padStart(2, '0')}`,
      minutes
    });
  }

  return slots;
}

async function luenceRpc(functionName, payload = {}) {
  const config = window.LUENCE_CONFIG;

  if (!config?.supabaseUrl || !config?.publishableKey) {
    throw new Error('A conexão do agendamento não está configurada.');
  }

  const response = await fetch(`${config.supabaseUrl}/rest/v1/rpc/${functionName}`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      apikey: config.publishableKey,
      Authorization: `Bearer ${config.publishableKey}`
    },
    body: JSON.stringify(payload),
    signal: AbortSignal.timeout(15000)
  });

  const contentType = response.headers.get('content-type') || '';

  const data = contentType.includes('application/json')
    ? await response.json()
    : await response.text();

  if (!response.ok) {
    const message =
      data &&
      typeof data === 'object' &&
      data.message
        ? data.message
        : 'Não foi possível concluir a operação.';

    throw new Error(message);
  }

  return data;
}

function showBookingMessage(text, type = 'success') {
  if (!bookingMessage) {
    return;
  }

  bookingMessage.textContent = text;
  bookingMessage.hidden = false;
  bookingMessage.classList.toggle('is-error', type === 'error');
  bookingMessage.classList.toggle('is-success', type === 'success');
}

function clearBookingMessage() {
  if (!bookingMessage) {
    return;
  }

  bookingMessage.hidden = true;
  bookingMessage.textContent = '';
  bookingMessage.classList.remove('is-error', 'is-success');
}

function updateBookingSummary() {
  if (summaryService) {
    summaryService.textContent =
      selectedBookingService?.name ||
      'Não selecionado';
  }

  if (summaryPrice) {
    summaryPrice.textContent =
      selectedBookingService
        ? formatCurrencyFromCents(selectedBookingService.price_cents)
        : '—';
  }

  if (summaryDate) {
    summaryDate.textContent =
      selectedBookingDate
        ? formatBrazilDate(selectedBookingDate)
        : 'Não selecionado';
  }

  if (summaryTime) {
    summaryTime.textContent =
      selectedBookingTime ||
      'Não selecionado';
  }
}

function updateBookingServiceMeta() {
  if (!bookingServiceMeta) {
    return;
  }

  if (!selectedBookingService) {
    bookingServiceMeta.hidden = true;
    bookingServiceMeta.innerHTML = '';
    return;
  }

  bookingServiceMeta.replaceChildren();const amount=document.createElement('strong');amount.textContent=formatCurrencyFromCents(selectedBookingService.price_cents);bookingServiceMeta.append(amount);if(selectedBookingService.promotional){const promo=document.createElement('span');promo.textContent=selectedBookingService.promotional_label||'VALOR PROMOCIONAL';bookingServiceMeta.append(promo)}const duration=document.createElement('small');duration.textContent='Tempo reservado na agenda: '+formatDuration(selectedBookingService.duration_minutes)+'.';bookingServiceMeta.append(duration);

  bookingServiceMeta.hidden = false;
}

function updateBookingSubmitState() {
  if (!bookingSubmit) {
    return;
  }

  bookingSubmit.disabled =
    bookingRequestInProgress || reservationLocked || colorSelectionPending || !availabilityReady ||
    !selectedBookingService ||
    !selectedBookingDate ||
    !selectedBookingTime ||
    !isValidBookingName(bookingName?.value) ||
    !isValidBookingPhone(bookingPhone?.value);
}

function isSlotUnavailable(dateKey, time) {
  return unavailableSlots.has(`${dateKey}|${time}`);
}

function isPastSlot(dateKey, slotMinutes) {
  const now = getBusinessNowParts();

  return (
    dateKey === now.date &&
    slotMinutes <= now.minutes
  );
}

function hasAvailableSlot(dateKey) {
  return generateServiceSlots(selectedBookingService).some(slot => (
    !isSlotUnavailable(dateKey, slot.value) &&
    !isPastSlot(dateKey, slot.minutes)
  ));
}

function renderBookingDays() {
  if (!bookingDays) {
    return;
  }

  if (!selectedBookingService) {
    bookingDays.innerHTML =
      '<div class="booking-empty-state">Escolha um serviço para ver os dias disponíveis.</div>';

    return;
  }

  const today = getBusinessNowParts().date;
  const buttons = [];
  let offset = dayOffset;

  while (buttons.length < 7 && offset <= 30) {
    const dateKey = addDaysToKey(today, offset);

    if (isOpenScheduleDay(dateKey)) {
      const label = getDayLabel(dateKey);
      const available = hasAvailableSlot(dateKey);
      const selected = selectedBookingDate === dateKey;

      buttons.push(`
        <button
          class="booking-day${selected ? ' is-selected' : ''}"
          type="button"
          data-date="${dateKey}"
          aria-pressed="${selected ? 'true' : 'false'}"
          ${available ? '' : 'disabled'}
        >
          <span class="booking-day-week">${label.weekday}</span>
          <strong class="booking-day-number">${label.day}</strong>
          <span class="booking-day-month">${label.month}</span>
        </button>
      `);
    }

    offset += 1;
  }

  document.getElementById('more-days').disabled=!availabilityReady;
  bookingDays.innerHTML =
    buttons.join('') ||
    '<div class="booking-empty-state">Não há dias disponíveis neste período.</div>';

  bookingDays
    .querySelectorAll('.booking-day:not(:disabled)')
    .forEach(button => {
      button.addEventListener('click', () => {
        selectedBookingDate =
          button.dataset.date || '';

        selectedBookingTime = '';

        clearBookingMessage();
        renderBookingDays();
        renderBookingTimes();
        updateBookingSummary();
        updateBookingSubmitState();
      });
    });
}

function renderBookingTimes() {
  if (!bookingTimes) {
    return;
  }

  if (!selectedBookingService) {
    bookingTimes.innerHTML =
      '<div class="booking-empty-state">Escolha um serviço primeiro.</div>';

    return;
  }

  if (!selectedBookingDate) {
    bookingTimes.innerHTML =
      '<div class="booking-empty-state">Escolha um dia para visualizar os horários.</div>';

    return;
  }

  const slots =
    generateServiceSlots(
      selectedBookingService
    );

  bookingTimes.innerHTML =
    slots
      .map(slot => {
        const unavailable =
          isSlotUnavailable(
            selectedBookingDate,
            slot.value
          ) ||
          isPastSlot(
            selectedBookingDate,
            slot.minutes
          );

        const selected =
          selectedBookingTime ===
          slot.value;

        return `
          <button
            class="booking-time${selected ? ' is-selected' : ''}"
            type="button"
            data-time="${slot.value}"
            aria-pressed="${selected ? 'true' : 'false'}"
            ${unavailable ? 'disabled' : ''}
          >${slot.value}</button>
        `;
      })
      .join('');

  bookingTimes
    .querySelectorAll('.booking-time:not(:disabled)')
    .forEach(button => {
      button.addEventListener('click', () => {
        selectedBookingTime =
          button.dataset.time || '';

        clearBookingMessage();
        renderBookingTimes();
        updateBookingSummary();
        updateBookingSubmitState();
      });
    });
}

async function loadBookingAvailability() {
  const epoch=++availabilityEpoch, service=selectedBookingService;
  availabilityReady=false;updateBookingSubmitState();document.getElementById('earliest-slot').disabled=true;document.getElementById('more-days').disabled=true;
  if (!selectedBookingService) {
    unavailableSlots = new Set();
    renderBookingDays();
    renderBookingTimes();
    return;
  }

  const today =
    getBusinessNowParts().date;

  const end =
    addDaysToKey(
      today,
      30
    );

  if (bookingDays) {
    bookingDays.innerHTML =
      '<div class="booking-loading-state">Carregando disponibilidade...</div>';
  }

  if (bookingTimes) {
    bookingTimes.innerHTML =
      '<div class="booking-loading-state">Carregando horários...</div>';
  }

  try {
    const rows =
      await luenceRpc(
        'luence_get_unavailable_slots',
        {
          p_service_id:
            selectedBookingService.id,

          p_start_date:
            today,

          p_end_date:
            end
        }
      );

    if(epoch!==availabilityEpoch||selectedBookingService!==service)return;
    if(!Array.isArray(rows))throw Error('Resposta de disponibilidade inválida.');
    unavailableSlots =
      new Set(
        Array.isArray(rows)
          ? rows.map(
              row =>
                `${row.booking_date}|${String(row.booking_time || '').slice(0, 5)}`
            )
          : []
      );

    if (
      selectedBookingDate &&
      !hasAvailableSlot(
        selectedBookingDate
      )
    ) {
      selectedBookingDate = '';
      selectedBookingTime = '';
    }

    availabilityReady=true;
    if(selectedBookingDate&&selectedBookingTime&&(isSlotUnavailable(selectedBookingDate,selectedBookingTime)||isPastSlot(selectedBookingDate,Number(selectedBookingTime.slice(0,2))*60+Number(selectedBookingTime.slice(3,5)))))selectedBookingTime='';
    document.getElementById('earliest-slot').disabled=false;
    renderBookingDays();
    renderBookingTimes();
    updateBookingSummary();
    updateBookingSubmitState();
  } catch (error) {
    if(epoch!==availabilityEpoch)return;
    availabilityReady=false;selectedBookingTime='';updateBookingSubmitState();
    console.error(error);

    if (bookingDays) {
      bookingDays.innerHTML =
        '<div class="booking-empty-state">Não foi possível carregar a agenda agora.</div>';
    }

    if (bookingTimes) {
      bookingTimes.innerHTML =
        '<div class="booking-empty-state">Tente novamente em alguns instantes.</div>';
    }

    showBookingMessage(
      error.message ||
        'Não foi possível carregar a disponibilidade.',
      'error'
    );
  }
}

async function loadBookingServices() {
  if (!bookingService) {
    return;
  }

  try {
    const rows =
      await luenceRpc(
        'luence_get_services'
      );

    if(!Array.isArray(rows)||rows.some(x=>typeof x.id!=='string'||typeof x.name!=='string'||!Number.isInteger(x.price_cents)||!Number.isInteger(x.duration_minutes)))throw Error('Catálogo de serviços inválido');
    bookingServices=rows.filter(x=>x.active!==false);
    bookingService.disabled=false;

    bookingService.innerHTML =
      '<option value="">Selecione um serviço</option>';

    bookingServices.forEach(service => {
      const option =
        document.createElement(
          'option'
        );

      option.value =
        service.id;

      option.textContent =
        `${service.name} — ${formatCurrencyFromCents(service.price_cents)}`;

      bookingService.appendChild(
        option
      );
    });

    syncServiceCards();renderGuide();
    const preselect=pendingServiceId||new URLSearchParams(location.search).get('service');pendingServiceId='';
    if(preselect&&bookingServices.some(x=>x.id===preselect)){bookingService.value=preselect;await handleBookingServiceChange()}
    else if(preselect){const url=new URL(location.href);url.searchParams.delete('service');history.replaceState(null,'',url);showBookingMessage('O serviço selecionado não está disponível no catálogo atual. Escolha outro.','error')}

  } catch (error) {
    console.error(error);

    bookingService.innerHTML =
      '<option value="">Serviços indisponíveis no momento</option>';

    bookingService.disabled =
      true;
    bookingServices=[];selectedBookingService=null;selectedBookingDate='';selectedBookingTime='';availabilityReady=false;syncServiceCards(true);updateBookingServiceMeta();updateBookingSummary();updateBookingSubmitState();

    showBookingMessage(
      'Não foi possível carregar os serviços. Tente novamente em alguns instantes.',
      'error'
    );
  }
}

async function handleBookingServiceChange() {
  dayOffset=0;
  const url=new URL(location.href);if(bookingService.value&&bookingServices.some(x=>x.id===bookingService.value))url.searchParams.set('service',bookingService.value);else url.searchParams.delete('service');history.replaceState(null,'',url);
  selectedBookingService =
    bookingServices.find(
      service =>
        service.id ===
        bookingService?.value
    ) ||
    null;

  selectedBookingDate = '';
  selectedBookingTime = '';

  clearBookingMessage();
  updateBookingServiceMeta();
  updateBookingSummary();
  updateBookingSubmitState();

  await loadBookingAvailability();
}

serviceGrid.addEventListener('click',event=>{const link=event.target.closest('a');if(!link)return;const card=link.closest('.service-card');if(!card)return;const id=card.dataset.service;if(link.getAttribute('aria-disabled')==='true'){event.preventDefault();return}pendingServiceId=id;if(!bookingServices.some(x=>x.id===id))return;pendingServiceId='';bookingService.value=id;handleBookingServiceChange()});

bookingService?.addEventListener(
  'change',
  handleBookingServiceChange
);

bookingPhone?.addEventListener(
  'input',
  event => {
    event.target.value =
      formatPhoneInput(
        event.target.value
      );

    clearBookingMessage();
    updateBookingSubmitState();
  }
);

bookingName?.addEventListener(
  'input',
  () => {
    clearBookingMessage();
    updateBookingSubmitState();
  }
);

function buildBookingWhatsappMessage() {
  if (
    !selectedBookingService ||
    !selectedBookingDate ||
    !selectedBookingTime
  ) {
    return '';
  }

  const customerName =
    bookingName?.value.trim() ||
    '';

  const price =
    formatCurrencyFromCents(
      selectedBookingService.price_cents
    );

  const date =
    formatBrazilDate(
      selectedBookingDate
    );

  const professional =
    window.LUENCE_CONFIG?.professionalName ||
    'Larissa Luenda';

  return [
    'Olá, Luence Space! ✨',
    '',
    `Sou *${customerName}* e acabei de solicitar pelo site um agendamento.`,
    '',
    `*Serviço:* ${selectedBookingService.name}`,
    `*Valor:* ${price}${selectedBookingService.promotional ? ' (promocional)' : ''}`,
    `*Profissional:* ${professional}`,
    `*Data:* ${date}`,
    `*Horário:* ${selectedBookingTime}`,
    ...(selectedColor?['*Tonalidade de referência:* '+selectedColor.data.title+(selectedColor.code?' · cód. '+selectedColor.code:'')+(selectedColor.data.brand?' · '+selectedColor.data.brand:'')+' — confirme a disponibilidade. '+new URL('cores.html#cor-'+selectedColor.id,location.href).href]:[]),
    ...(activeLook?['*Inspiração:* '+activeLook.title+' — referência visual, confirmar procedimento e tempo com a Luence. '+new URL('#look-'+activeLook.id,location.origin+location.pathname).href]:[]),
    '',
    'Poderia confirmar meu horário, por favor?'
  ].join('\n');
}

function syncServiceCards(failed=false){const status=document.getElementById('services-status');status.hidden=!failed&&bookingServices.length>0;status.textContent=failed?'Não foi possível consultar os serviços agora. Os valores não estão disponíveis.':bookingServices.length?'':'Nenhum serviço disponível para agendamento neste momento.';if(failed){for(const card of serviceGrid.querySelectorAll('.service-card')){card.querySelector('.service-price-line').textContent='Consulte a Luence';const a=card.querySelector('a');a.setAttribute('aria-disabled','true');a.removeAttribute('href')}return}
const ordered=[...bookingServices].sort((a,b)=>{const order=[...serviceTemplates.keys()];const ai=order.indexOf(a.id),bi=order.indexOf(b.id);return (ai<0?999:ai)-(bi<0?999:bi)});serviceGrid.replaceChildren();for(const [i,service] of ordered.entries()){const original=serviceTemplates.get(service.id),card=original?original.cloneNode(true):document.createElement('article');if(!original){card.className='service-card';card.innerHTML='<div class="service-card-top"><span class="service-number"></span><span class="service-tag">ATENDIMENTO</span></div><div class="service-card-body"><h3></h3><div class="service-price-line"></div><p>Consulte os detalhes do procedimento com a Luence.</p></div><a href="#agendar">Escolher serviço <span aria-hidden="true">→</span></a>'}card.dataset.service=service.id;card.querySelector('.service-number').textContent=String(i+1).padStart(2,'0');card.querySelector('h3').textContent=service.name;card.classList.add('is-visible');const line=card.querySelector('.service-price-line');line.replaceChildren();const price=document.createElement('strong');price.textContent=formatCurrencyFromCents(service.price_cents);const duration=document.createElement('small');duration.textContent=formatDuration(service.duration_minutes)+' reservadas';line.append(price,duration);if(service.promotional){const label=document.createElement('span');label.textContent=service.promotional_label||'VALOR PROMOCIONAL';line.append(label)}serviceGrid.append(card)}}

function renderGuide(){const max=Number(document.getElementById('guide-time').value)||Infinity,box=document.getElementById('guide-results');box.replaceChildren();for(const service of bookingServices.filter(s=>s.duration_minutes<=max)){const b=document.createElement('button');b.type='button';b.className='signature-button';b.textContent=service.name+' · '+formatDuration(service.duration_minutes)+' · '+formatCurrencyFromCents(service.price_cents);b.addEventListener('click',()=>{bookingService.value=service.id;handleBookingServiceChange()});box.append(b)}if(!box.children.length)box.textContent='Nenhum serviço corresponde ao tempo selecionado.'}
document.getElementById('guide-time').addEventListener('change',renderGuide);
document.getElementById('more-days').addEventListener('click',()=>{if(!availabilityReady)return;dayOffset=dayOffset>=28?0:Math.min(28,dayOffset+14);selectedBookingDate='';selectedBookingTime='';renderBookingDays();renderBookingTimes();updateBookingSummary();updateBookingSubmitState()});
document.getElementById('refresh-slots').addEventListener('click',()=>{if(selectedBookingService)loadBookingAvailability();else{bookingService.disabled=false;loadBookingServices()}});
document.getElementById('earliest-slot').addEventListener('click',()=>{if(!availabilityReady)return;const today=getBusinessNowParts().date;for(let offset=0;offset<=30;offset++){const d=addDaysToKey(today,offset);if(!isOpenScheduleDay(d))continue;const slot=generateServiceSlots(selectedBookingService).find(s=>!isSlotUnavailable(d,s.value)&&!isPastSlot(d,s.minutes));if(slot){dayOffset=Math.floor(offset/14)*14;selectedBookingDate=d;selectedBookingTime=slot.value;renderBookingDays();renderBookingTimes();updateBookingSummary();updateBookingSubmitState();return}}showBookingMessage('Nenhum horário disponível nos próximos 30 dias. Consulte a Luence pelo WhatsApp.','error')});
document.getElementById('reservation-new').addEventListener('click',()=>{reservationLocked=false;document.getElementById('reservation-result').hidden=true;selectedBookingTime='';loadBookingAvailability();updateBookingSubmitState()});
bookingForm?.addEventListener('submit',async event=>{
 event.preventDefault();if(bookingRequestInProgress||reservationLocked||!availabilityReady||bookingSubmit.disabled)return;
 const payload={p_customer_name:bookingName.value.trim(),p_customer_phone:digitsOnly(bookingPhone.value),p_service_id:selectedBookingService.id,p_booking_date:selectedBookingDate,p_booking_time:selectedBookingTime};
 const wa=buildBookingWhatsappMessage(), detail=selectedBookingService.name+' · '+formatBrazilDate(selectedBookingDate)+' às '+selectedBookingTime, label=bookingSubmit.querySelector('span');
 bookingRequestInProgress=true;bookingService.disabled=true;bookingName.readOnly=true;bookingPhone.readOnly=true;updateBookingSubmitState();label.textContent='RESERVANDO HORÁRIO...';clearBookingMessage();
 try{
  const colorId=selectedColor?.id;
  const result=colorId?await luenceRpc('luence_color9_book_guest',{...payload,p_color_id:colorId}):await luenceRpc('luence_create_booking_request',payload);
  if(typeof result!=='string'||!(/^[0-9a-f-]{36}$/i.test(result)))throw Error('Retorno não reconhecido. A solicitação pode ter sido registrada; confirme com a Luence antes de repetir.');
  reservationLocked=true;const box=document.getElementById('reservation-result');box.hidden=false;
  document.getElementById('reservation-ref').textContent='Solicitação '+result;
  document.getElementById('reservation-detail').textContent=detail;
  document.getElementById('reservation-whatsapp').href='https://wa.me/'+window.LUENCE_CONFIG.whatsappNumber+'?text='+encodeURIComponent(wa+'\nReferência: '+result);
  const next=document.getElementById('reservation-new');next.disabled=true;
  document.getElementById('reservation-time-note').textContent='Reserva temporária de até cinco minutos. O prazo exato é controlado pelo servidor. Aguarde a confirmação da Luence.';
  clearTimeout(reservationTimer);reservationTimer=setTimeout(()=>{next.disabled=false;document.getElementById('reservation-time-note').textContent='Confira com a Luence se o atendimento foi confirmado antes de solicitar outro horário.'},300000);
  showBookingMessage('Solicitação registrada. Agora envie a mensagem de confirmação pelo WhatsApp.','success');
  selectedBookingTime='';updateBookingSummary();await loadBookingAvailability();
 }catch(error){selectedBookingTime='';await loadBookingAvailability();showBookingMessage((error.message||'Não foi possível confirmar o resultado.')+' Se houve falha de conexão após enviar, confira com a Luence antes de repetir.','error')}
 finally{bookingRequestInProgress=false;bookingService.disabled=false;bookingName.readOnly=false;bookingPhone.readOnly=false;label.textContent='SOLICITAR HORÁRIO';updateBookingSubmitState()}
});
const progress=document.querySelector('.reading-progress');let progressFrame=false;
const hero=document.getElementById('inicio'),mobileCta=document.querySelector('.mobile-booking-cta');
function updateMobileCta(){const booking=document.getElementById('agendar'),pastHero=hero.getBoundingClientRect().bottom<=120,inBooking=booking.getBoundingClientRect().top<innerHeight*.6&&booking.getBoundingClientRect().bottom>120;mobileCta.classList.toggle('is-ready',pastHero&&!inBooking)}
function updateReading(){if(progressFrame)return;progressFrame=true;requestAnimationFrame(()=>{const total=document.documentElement.scrollHeight-innerHeight;progress.style.transform='scaleX('+Math.max(0,Math.min(1,total>0?scrollY/total:0))+')';updateMobileCta();progressFrame=false})}
addEventListener('scroll',updateReading,{passive:true});addEventListener('resize',updateReading);updateReading();
async function setupLuenceBooking() {
  if (
    !bookingForm ||
    !bookingService ||
    !bookingDays ||
    !bookingTimes
  ) {
    return;
  }

  updateBookingSummary();
  updateBookingSubmitState();

  await loadBookingServices();
}

const cmsAssets=["luence-portfolio-01-french-gold.webp","luence-portfolio-02-white-glow.webp","luence-portfolio-03-pearl-champagne.webp","luence-portfolio-04-taupe-classic.webp","luence-portfolio-05-lilac-chrome.webp","luence-portfolio-06-soft-pink-glitter.webp","luence-portfolio-07-sea-nail-art.webp","luence-portfolio-08-soft-pink-clean.webp"];
function validCms(x){return x&&Number.isSafeInteger(Number(x.version))&&Number(x.version)>0&&Array.isArray(x.works)&&Array.isArray(x.categories)&&x.content&&x.works.every(w=>typeof w.id==='string'&&/^[a-z0-9-]{1,64}$/.test(w.id)&&(cmsAssets.includes(w.image)||/^asset:[0-9a-f-]{36}$/.test(w.image))&&typeof w.title==='string'&&typeof w.alt==='string'&&Array.isArray(w.categories))&&x.categories.every(c=>typeof c.name==='string'&&/^[a-z0-9-]{1,64}$/.test(c.id))}
function cmsNode(tag,text,cls){const n=document.createElement(tag);if(text!==undefined)n.textContent=String(text);if(cls)n.className=cls;return n}
function cmsHeading(selector,title,em){const n=document.querySelector(selector);if(n&&typeof title==='string'&&typeof em==='string')n.replaceChildren(document.createTextNode(title+' '),cmsNode('em',em))}
const portfolioAssetCache=new Map();async function loadPortfolioAsset(img){const id=img.dataset.asset;if(!id)return;try{if(!portfolioAssetCache.has(id))portfolioAssetCache.set(id,luenceRpc('luence_color7_image',{p_id:id}).then(data=>{if(typeof data!=='string'||data.length>470000||!/^\/9j\/[A-Za-z0-9+/=]+$/.test(data))throw Error('Imagem indisponível');return 'data:image/jpeg;base64,'+data}));const src=await portfolioAssetCache.get(id);if(img.isConnected&&img.dataset.asset===id)img.src=src;return src}catch{portfolioAssetCache.delete(id);return null}}const portfolioAssetObserver='IntersectionObserver'in window?new IntersectionObserver(entries=>{for(const e of entries)if(e.isIntersecting){portfolioAssetObserver.unobserve(e.target);loadPortfolioAsset(e.target)}},{rootMargin:'160px'}):null;
function applyCms(data){portfolioAssetObserver?.disconnect();if(!portfolioLightbox.hidden)closeLightbox();const d=data.content;cmsHeading('.hero-content h1',d.hero_title,d.hero_em);cmsHeading('.portfolio-heading h2',d.portfolio_title,d.portfolio_em);cmsHeading('.about-content h2',d.about_title,d.about_em);
const text=(sel,v)=>{if(typeof v==='string'){const n=document.querySelector(sel);if(n)n.textContent=v}};
text('.hero-content > p',d.hero_description);text('.hero-actions .primary-button',d.hero_cta);text('.hero-actions .text-button',d.hero_secondary);text('.portfolio-heading > p',d.portfolio_description);text('.about-content > p:nth-of-type(1)',d.about_1);text('.about-content > p:nth-of-type(2)',d.about_2);text('.footer-statement p',d.footer);
const filters=document.querySelector('.portfolio-filters');filters.replaceChildren();for(const c of [{id:'todos',name:'Todos'},...data.categories]){const b=cmsNode('button',c.name.toLocaleUpperCase('pt-BR'),'portfolio-filter');b.type='button';b.dataset.filter=c.id;b.setAttribute('aria-pressed','false');filters.append(b)}portfolioFilters=document.querySelectorAll('.portfolio-filter');wireFilters();lookGrid.replaceChildren();for(const [i,w] of data.works.entries()){const article=cmsNode('article',undefined,'portfolio-item'+(w.featured?' portfolio-item-featured':''));article.id='look-'+w.id;article.dataset.look=w.id;article.dataset.category=w.categories.join(' ');article.dataset.description=w.description||'';article.dataset.service=w.service||'';const b=cmsNode('button',undefined,'portfolio-card');b.type='button';b.setAttribute('aria-label','Abrir '+w.title+' no portfólio');const img=cmsNode('img');if(w.image.startsWith('asset:')){img.dataset.asset=w.image.slice(6);if(portfolioAssetObserver)portfolioAssetObserver.observe(img);else requestAnimationFrame(()=>loadPortfolioAsset(img))}else img.src=w.image;img.alt=w.alt;img.width=1000;img.height=1250;img.loading='lazy';img.decoding='async';const overlay=cmsNode('span',undefined,'portfolio-overlay'),meta=cmsNode('span',undefined,'portfolio-meta');meta.append(cmsNode('strong',w.title),cmsNode('small',w.caption||''));overlay.append(cmsNode('span',String(i+1).padStart(2,'0'),'portfolio-index'),meta,cmsNode('span','↗','portfolio-open'));b.append(img,overlay);const acts=cmsNode('div',undefined,'look-actions');for(const [label,cls] of [['Quero este estilo','look-choose'],['Copiar link','look-share']]){const btn=cmsNode('button',label,cls+' signature-button');btn.type='button';acts.append(btn)}article.append(b,acts);lookGrid.append(article)}portfolioItems=document.querySelectorAll('.portfolio-item');wireLooks();wireLightbox();if(![...portfolioFilters].some(b=>b.dataset.filter===lookFilter))lookFilter='todos';for(const b of portfolioFilters){const active=b.dataset.filter===lookFilter;b.classList.toggle('is-active',active);b.setAttribute('aria-pressed',String(active))}filterLooks();if(location.hash.startsWith('#look-')){const el=document.getElementById(location.hash.slice(1));if(el)requestAnimationFrame(()=>el.scrollIntoView({block:'center',inline:'center'}))}}
async function loadPublishedCms(){const note=document.getElementById('catalog-status');try{const data=await luenceRpc('luence_cms6_public');if(!validCms(data))throw Error('Catálogo não configurado');applyCms(data);try{localStorage.setItem('luence-cms6-public-v1',JSON.stringify(data))}catch{}note.hidden=true}catch{try{const cached=JSON.parse(localStorage.getItem('luence-cms6-public-v1')||'null');if(validCms(cached)){applyCms(cached);note.textContent='Exibindo a última publicação disponível neste navegador.';note.hidden=false;return}}catch{}note.textContent='Exibindo o acervo inicial; não foi possível consultar a publicação atual.';note.hidden=false}}

let colorCatalog=[],selectedColor=null,colorSelectionPending=!!new URLSearchParams(location.search).get('cor');
async function loadColorReferences(){const id=new URLSearchParams(location.search).get('cor'),box=document.getElementById('selected-color'),name=document.getElementById('selected-color-name');if(id){box.hidden=false;name.textContent='Validando a tonalidade...'}try{const rows=await luenceRpc('luence_color7_public');if(!Array.isArray(rows))throw Error('Catálogo indisponível');colorCatalog=rows.filter(x=>x&&typeof x.id==='string'&&typeof x.data?.title==='string'&&Array.isArray(x.data.looks));if(id&&new URLSearchParams(location.search).get('cor')===id){selectedColor=colorCatalog.find(x=>x.id===id)||null;name.textContent=selectedColor?selectedColor.data.title+(selectedColor.code?' · '+selectedColor.code:''):'Tonalidade indisponível no catálogo atual — remova para continuar';colorSelectionPending=!selectedColor}if(!portfolioLightbox.hidden)renderLightbox(activeLightboxIndex)}catch{if(id&&new URLSearchParams(location.search).get('cor')===id){name.textContent='Não foi possível validar a tonalidade — remova ou atualize a página';colorSelectionPending=true}}finally{updateBookingSubmitState()}}

document.getElementById('remove-color').addEventListener('click',()=>{selectedColor=null;colorSelectionPending=false;document.getElementById('selected-color').hidden=true;const url=new URL(location.href);url.searchParams.delete('cor');history.replaceState(null,'',url);updateBookingSubmitState();bookingService.focus()});
function initPremiumMotion(){if(!('IntersectionObserver'in window))return;const io=new IntersectionObserver(entries=>{for(const e of entries){if(e.isIntersecting){e.target.classList.add('motion8-enter');io.unobserve(e.target)}}},{threshold:.12});for(const e of document.querySelectorAll('.services-intro,.service-card,.portfolio-heading,.about-content,.journey-steps article,.color-invitation-inner,.booking-intro,.signature-faq .section-container'))io.observe(e)}


loadPublishedCms();
loadColorReferences();
initPremiumMotion();
setupLuenceBooking();
updatePortfolioCount();
if(location.hash.startsWith('#look-')){const item=document.getElementById(location.hash.slice(1));if(item){requestAnimationFrame(()=>item.scrollIntoView({block:'center',inline:'center'}))}}
