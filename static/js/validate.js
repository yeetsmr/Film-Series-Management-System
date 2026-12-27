// form validation (same rules as validators.py)
// open the form with ?noclient=1 to test only the server side
(function () {
  'use strict';

  const form = document.getElementById('titleForm');
  if (!form) return;

  const RATINGS = (form.dataset.ratings || '').split('|').filter(Boolean);
  const MIN_YEAR = 1900;
  const THIS_YEAR = new Date().getFullYear();
  const LABELS = {
    type: 'Type', name: 'Title', rating: 'Rating', release_year: 'Release year',
    date_added: 'Date added', duration_min: 'Duration', season_count: 'Number of seasons',
    description: 'Description',
  };
  const clientOff = new URLSearchParams(location.search).has('noclient');

  const $ = (id) => document.getElementById(id);
  const val = (name) => {
    if (name === 'type') {
      const checked = form.querySelector('input[name="type"]:checked');
      return checked ? checked.value : '';
    }
    const el = form.elements[name];
    return el ? String(el.value).trim() : '';
  };
  const isInt = (s) => /^-?\d+$/.test(s);

  // rules
  function validate() {
    const errors = {};
    const type = val('type');

    const name = val('name');
    if (!name) errors.name = 'Title is required.';
    else if (name.length > 255) errors.name = 'Title must be at most 255 characters.';

    if (type !== 'Movie' && type !== 'TV Show') errors.type = 'Type must be Movie or TV Show.';

    let releaseYear = null;
    const yearText = val('release_year');
    if (!yearText) errors.release_year = 'Release year is required.';
    else if (!isInt(yearText)) errors.release_year = 'Release year must be a whole number.';
    else {
      const y = parseInt(yearText, 10);
      if (y < MIN_YEAR || y > THIS_YEAR) errors.release_year = `Release year must be between ${MIN_YEAR} and ${THIS_YEAR}.`;
      else releaseYear = y;
    }

    const added = val('date_added');
    if (added) {
      const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(added);
      const d = m && new Date(Date.UTC(+m[1], +m[2] - 1, +m[3]));
      const valid = d && d.getUTCFullYear() === +m[1] && d.getUTCMonth() === +m[2] - 1 && d.getUTCDate() === +m[3];
      if (!valid) errors.date_added = 'Date added must be a valid date (YYYY-MM-DD).';
      else if (releaseYear !== null && +m[1] < releaseYear)
        errors.date_added = `Date added cannot be earlier than the release year (${releaseYear}).`;
    }

    if (type === 'Movie') {
      const t = val('duration_min');
      if (!t) errors.duration_min = 'Duration is required for a movie.';
      else if (!isInt(t) || parseInt(t, 10) <= 0) errors.duration_min = 'Duration must be a whole number greater than 0.';
    } else if (type === 'TV Show') {
      const t = val('season_count');
      if (!t) errors.season_count = 'Number of seasons is required for a TV show.';
      else if (!isInt(t) || parseInt(t, 10) < 1) errors.season_count = 'Number of seasons must be at least 1.';
    }

    if (!RATINGS.includes(val('rating'))) errors.rating = 'Please choose a rating from the list.';

    if (val('description').length > 1000) errors.description = 'Description must be at most 1000 characters.';

    return errors;
  }

  // rendering
  function fieldEl(name) {
    return name === 'type' ? $('f-type') : $('f-' + name);
  }

  function show(errors, onlyField) {
    Object.keys(LABELS).forEach((name) => {
      if (onlyField && name !== onlyField) return;
      const el = fieldEl(name);
      const fb = $('err-' + name);
      if (!el || !fb) return;
      const msg = errors[name];
      el.classList.toggle('is-invalid', !!msg);
      fb.textContent = msg || '';
      if (name === 'type') fb.classList.toggle('d-block', !!msg);
    });
  }

  function showSummary(errors) {
    const box = $('errorSummary');
    const list = $('errorList');
    const keys = Object.keys(LABELS).filter((k) => errors[k]);
    list.innerHTML = '';
    keys.forEach((k) => {
      const li = document.createElement('li');
      const a = document.createElement('a');
      a.href = '#f-' + k;
      a.textContent = LABELS[k] || k;
      li.append(a, ': ' + errors[k]);
      list.appendChild(li);
    });
    $('errorCount').textContent = keys.length;
    $('errorPlural').textContent = keys.length === 1 ? '' : 's';
    box.classList.toggle('d-none', keys.length === 0);
  }

  // Movie / TV Show toggle
  function applyType() {
    const type = val('type');
    form.querySelectorAll('.conditional-field').forEach((box) => {
      box.hidden = box.dataset.showFor !== type;
    });
  }

  // wiring
  const touched = new Set();

  form.querySelectorAll('input[name="type"]').forEach((r) =>
    r.addEventListener('change', () => {
      applyType();
      touched.add('type');
      if (!clientOff) show(validate(), 'type');
    }));

  if (!clientOff) {
    Object.keys(LABELS).forEach((name) => {
      const el = form.elements[name];
      if (!el || name === 'type') return;
      el.addEventListener('blur', () => { touched.add(name); show(validate(), name); });
      el.addEventListener('input', () => {
        if (!touched.has(name)) return;
        const errs = validate();
        show(errs, name);
        if (name === 'release_year' && touched.has('date_added')) show(errs, 'date_added');
      });
    });

    form.addEventListener('submit', (e) => {
      const errors = validate();
      show(errors);
      showSummary(errors);
      if (Object.keys(errors).length) {
        e.preventDefault();
        Object.keys(LABELS).forEach((n) => touched.add(n));
        window.scrollTo(0, 0);
      }
    });
  } else {
    const note = document.createElement('div');
    note.className = 'alert alert-warning py-2 small';
    note.innerHTML = 'Client-side validation is off, the server will check this form.';
    form.parentNode.insertBefore(note, form);
  }

  // small helpers
  $('f-release_year').max = THIS_YEAR;

  const desc = $('f-description');
  const count = $('descCount');
  const updateCount = () => { count.textContent = `${desc.value.length} / 1000`; };
  desc.addEventListener('input', updateCount);
  updateCount();

  // suggestion chips
  form.querySelectorAll('.suggestions').forEach((wrap) => {
    const input = $(wrap.dataset.target);
    wrap.addEventListener('click', (e) => {
      const btn = e.target.closest('button');
      if (!btn) return;
      const items = input.value.split(',').map((s) => s.trim()).filter(Boolean);
      if (!items.some((s) => s.toLowerCase() === btn.textContent.toLowerCase())) items.push(btn.textContent);
      input.value = items.join(', ');
      input.focus();
    });
  });

  applyType();
})();
