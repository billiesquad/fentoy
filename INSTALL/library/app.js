'use strict';
const byId = id => document.getElementById(id);
const images = new Map(), references = new Map(), digests = new Map();
const filename = file => file.webkitRelativePath || file.name;
const order = new Intl.Collator(undefined, { numeric: true, sensitivity: 'base' });
let selected, active, importing = false;
let page = 0;
const pageSize = 100;
const visible = new Map();
function element(tag, text, cls = '') {
  const node = document.createElement(tag);
  node.className = cls;
  node.textContent = text;
  return node;
}
function button(text, fn, cls) {
  const node = element('button', text, cls);
  node.onclick = fn;
  return node;
}
function size(n) {
  let i = 0;
  while (n >= 1024 && i < 4) { i++; n /= 1024; }
  return n.toLocaleString(undefined, {maximumFractionDigits: 2}) + ' ' + ['B','KiB','MiB','GiB','TiB'][i];
}
function status(item) {
  if (item === active?.item) return 'Checking…';
  if (item.error) return 'Read error';
  if (item.invalid) return 'Bad reference';
  if (!item.digest) return item.expected ? 'Ready' : 'Unchecked';
  if (!item.expected) return 'Calculated';
  return item.expected === item.digest ? 'Verified' : 'Mismatch';
}
const problems = new Set(['Mismatch','Read error','Bad reference']);
function tone(item) {
  const value = status(item);
  return problems.has(value) ? 'bad' : value === 'Verified' ? 'good' : '';
}
function setReference(item, text) {
  const value = text.trim().toLowerCase();
  item.expected = /^[0-9a-f]{64}$/.test(value) ? value : '';
  item.invalid = !item.expected || !!(item.pin && value !== item.pin);
  if (item.pin) item.expected = item.pin;
}
async function readReference(file) {
  if (file.size > 16384) return '';
  const text = (await file.text()).trim();
  if (/[\r\n]/.test(text)) return '';
  const match = text.match(/^([a-f0-9]{64})(?:[ \t]+.*)?$/i) ||
                text.match(/^sha256\s*\(.*\)\s*=\s*([a-f0-9]{64})$/i);
  return match?.[1] || '';
}
async function addFiles(files) {
  if (active || importing || !files.length) return;
  importing = true;
  byId('notice').textContent = 'Reading file names…';
  let ignored = 0, unreadable = 0, replaced = 0;
  try {
    for (const file of files) {
      const key = filename(file);
      if (/\.sha256$/i.test(key)) {
        const path = key.slice(0, -7);
        let value = '';
        try { value = await readReference(file); } catch { unreadable++; }
        references.set(path, value);
        if (images.has(path)) setReference(images.get(path), value);
      } else if (/\.(iso|img|wim|vhdx?|efi)$/i.test(key)) {
        if (images.has(key)) {
          // A new File with an existing name must never inherit an old calculation.
          replaced++;
          forgetDigest(images.get(key));
        }
        const item = { file, key, expected: '', invalid: false };
        item.pin = imageCatalog.find(x => x.url.endsWith('/' + file.name))?.sha256;
        if (item.pin) item.expected = item.pin;
        if (references.has(key)) setReference(item, references.get(key));
        images.set(key, item);
        if (!selected || selected.key === key) selected = item;
      } else ignored++;
    }
    const waiting = [...references.keys()].filter(k => !images.has(k)).length;
    byId('notice').textContent = [
      waiting ? waiting + ' checksum file(s) waiting for a matching image.' : '',
      unreadable ? unreadable + ' checksum file(s) could not be read.' : '',
      replaced ? replaced + ' image(s) replaced by name. Use Open folder to distinguish matching names in different folders.' : '',
      ignored ? ignored + ' unsupported file(s) skipped.' : ''
    ].filter(Boolean).join(' ');
    render();
  } finally { importing = false; }
}
function forgetDigest(item) {
  const group = digests.get(item.digest);
  if (group) {
    group.delete(item);
    if (!group.size) digests.delete(item.digest);
  }
  item.digest = '';
}
function duplicate(item) { return digests.get(item.digest)?.size > 1; }
function matches(item) {
  if (!item.key.toLowerCase().includes(byId('query').value.toLowerCase())) return false;
  switch (byId('filter').value) {
    case 'verified': return status(item) === 'Verified';
    case 'attention': return problems.has(status(item));
    case 'duplicates': return duplicate(item);
    case 'pending': return !item.digest;
    default: return true;
  }
}
function list() {
  const all = [...images.values()];
  const rows = all.filter(matches);
  const bytes = all.reduce((n, it) => n + it.file.size, 0);
  const issues = all.filter(it => problems.has(status(it))).length;
  const copies = [...digests.values()].reduce((n, g) => n + Math.max(0, g.size - 1), 0);
  byId('summary').textContent = all.length ?
    [rows.length === all.length ? all.length + (all.length === 1 ? ' image' : ' images') : rows.length + ' of ' + all.length,
     size(bytes), issues && issues + ' need attention', copies && copies + ' duplicate' + (copies === 1 ? '' : 's')].filter(Boolean).join('  ·  ') : 'No images yet';
  const bigFirst = byId('sort').value === 'size';
  rows.sort((a,b) => (bigFirst && b.file.size - a.file.size) || order.compare(a.key, b.key));
  const pages = Math.ceil(rows.length / pageSize);
  page = Math.max(0, Math.min(page, pages - 1));
  byId('pager').hidden = pages <= 1;
  byId('prev').disabled = page === 0;
  byId('next').disabled = page + 1 >= pages;
  byId('page').textContent = (page + 1) + ' / ' + pages;
  const slice = rows.slice(page * pageSize, (page + 1) * pageSize);
  if (!slice.includes(selected)) selected = slice[0];
  visible.clear();
  const frag = document.createDocumentFragment();
  for (const item of slice) {
    const row = button('', () => {
      selected = item;
      for (const r of byId('rows').children) r.setAttribute('aria-pressed', r === row);
      details();
    }, 'row');
    row.setAttribute('aria-pressed', item === selected);
    row.title = item.key;
    const name = element('span', '', 'name');
    const folder = item.key.slice(0, -item.file.name.length);
    name.append(element('b', item.file.name), element('small',
      [size(item.file.size), duplicate(item) && 'Duplicate', folder].filter(Boolean).join(' · ')));
    row.append(element('span', item.file.name.split('.').pop().toUpperCase(), 'type'), name,
               element('span', status(item), 'state ' + tone(item)));
    visible.set(item, row.lastElementChild);
    frag.append(row);
  }
  if (!rows.length) frag.append(element('p','No images match this view.', 'message'));
  byId('rows').replaceChildren(frag);
}
function details() {
  const item = selected, panel = byId('detail');
  panel.replaceChildren();
  if (!item) { panel.append(element('p', 'Change the search or filter to see more images.')); return; }
  panel.append(element('h3', item.file.name), element('small', item.key + ' · ' + size(item.file.size)));
  const label = element('label', 'Expected SHA-256');
  label.htmlFor = 'reference';
  const input = element('input', '');
  input.id = 'reference';
  input.placeholder = 'Paste a trusted digest';
  input.autocomplete = 'off';
  input.spellcheck = false;
  input.disabled = !!active;
  input.value = item.expected;
  if (item.pin) {
    input.readOnly = true;
    label.textContent = item.invalid ? 'Checksum conflicts with catalog' : 'Catalog SHA-256';
  }
  const note = element('p', '');
  const feedback = () => {
    note.className = tone(item) || 'note';
    note.textContent = ({
      'Mismatch':'Mismatch. Do not boot this image.',
      'Read error':'Unable to read the image. Select the file again.',
      'Bad reference':'Invalid reference. Supply one 64-digit SHA-256 value.',
      'Verified':'Verified against the supplied SHA-256.',
      'Calculated':'Calculated only. Compare with a trusted source.',
      'Ready':'Ready to compare with the supplied reference.',
      'Unchecked':'Optional. Add a matching .sha256 file or paste a digest.',
      'Checking…':'Calculating SHA-256…'
    })[status(item)];
  };
  feedback();
  input.oninput = () => {
    setReference(item, input.value);
    if (input.value === '') item.invalid = false;
    list();
    if (item !== selected) details();
    else feedback();
  };
  const actions = element('div', '', 'actions');
  const check = button(item.digest ? 'Recheck' : 'Check image', () => start([item]), 'solid');
  check.disabled = !!active;
  actions.append(check);
  panel.append(label, input, note, actions);
  if (item.digest) {
    panel.append(element('p','Calculated SHA-256','note'),element('code',item.digest));
    if (!item.invalid && status(item) !== 'Mismatch') {
      actions.append(button('Save .sha256', () => {
        const blob = new Blob([item.digest + '\n'], {type:'text/plain'});
        const a = element('a','');
        a.download = item.file.name + '.sha256';
        a.href = URL.createObjectURL(blob);
        a.click();
        setTimeout(() => URL.revokeObjectURL(a.href), 5000);
      }));
    }
    if (duplicate(item)) {
      panel.append(element('p','Identical content also found in'));
      for (const other of digests.get(item.digest)) {
        if (other !== item) panel.append(element('p',other.key,'note'));
      }
    }
  }
}
function render() {
  byId('library').hidden = !images.size;
  byId('empty').hidden = !!images.size;
  byId('clear').hidden = !images.size && !references.size;
  byId('progress').hidden = !active;
  for (const id of ['add','folder','clear','batch','health']) byId(id).disabled = !!active;
  list();
  details();
}
function updateStatus(item) {
  const cell = visible.get(item);
  if (!cell) return;
  cell.textContent = status(item);
  cell.className = 'state ' + tone(item);
}
function finish() {
  if (!active) return;
  if (active.health && active.health.every(it => it.digest || it.error)) {
    const group = active.health;
    const good = group.filter(it => it.digest && !it.invalid && it.digest === it.expected).length;
    const bad = group.filter(it => it.error || it.invalid || (it.expected && it.digest !== it.expected)).length;
    byId('notice').textContent = 'USB folder · ' + good + ' verified · ' + bad + ' need attention · ' +
      (group.length - good - bad) + ' without a reference';
  }
  active.worker.terminate();
  URL.revokeObjectURL(active.url);
  active = undefined;
  render();
}
function start(queue) {
  if (active || importing || !queue.length) return;
  const url = URL.createObjectURL(new Blob(['(' + fentoyHashWorker.toString() + ')()'],
    {type:'text/javascript'}));
  let worker;
  try { worker = new Worker(url); }
  catch {
    URL.revokeObjectURL(url);
    byId('notice').textContent = 'Local workers are unavailable. Open the extracted library in a current desktop browser.';
    return;
  }
  let index = 0;
  byId('notice').textContent = '';
  function next() {
    const item = queue[index];
    forgetDigest(item);
    item.error = false;
    active = {item, worker, url, health:active?.health};
    byId('task').textContent = (index + 1) + ' of ' + queue.length + ' · ' + item.key;
    byId('meter').value = 0;
    if (!index) render();
    else if (item === selected) details();
    updateStatus(item);
    worker.postMessage(item.file);
  }
  worker.onerror = () => {
    if (active?.worker !== worker) return;
    active.item.error = true;
    byId('notice').textContent = 'Checksum worker stopped. Extract the entire package before opening the library.';
    finish();
  };
  worker.onmessage = ({ data }) => {
    if (active?.worker !== worker) return;
    if ('percent' in data) { byId('meter').value = data.percent; return; }
    const item = active.item;
    if (data.error) item.error = true;
    else {
      item.digest = data.digest;
      if (!digests.has(item.digest)) digests.set(item.digest, new Set());
      digests.get(item.digest).add(item);
    }
    index++;
    if (index === queue.length) finish();
    else {
      next();
      updateStatus(item);
      if (item === selected) details();
    }
  };
  next();
}
byId('help').onclick = () => byId('guide').showModal();
byId('close').onclick = () => byId('guide').close();
byId('add').onclick = () => byId('files').click();
byId('folder').onclick = () => byId('tree').click();
for (const id of ['files','tree']) {
  byId(id).onchange = e => {
    const files = Array.from(e.target.files);
    e.target.value = '';
    addFiles(files);
  };
}
for (const id of ['query','filter','sort']) byId(id).oninput = () => {
  showPage(0);
};
function showPage(n) {
  page = n;
  list(); details(); byId('rows').parentNode.scrollTop = 0;
}
byId('prev').onclick = () => showPage(page - 1);
byId('next').onclick = () => showPage(page + 1);
byId('batch').onclick = () => start([...images.values()]);
byId('stop').onclick = () => {
  finish();
  byId('notice').textContent = 'Stopped. Completed results are still available.';
};
byId('clear').onclick = () => {
  if (importing || active) return;
  images.clear(); references.clear(); digests.clear();
  selected = undefined;
  byId('query').value = '';
  byId('filter').value = 'all';
  byId('notice').textContent = '';
  render();
};
document.addEventListener('dragover', e => {
  e.preventDefault();
  document.body.classList.add('drag');
});
document.addEventListener('dragleave', e => {
  if (!e.relatedTarget) document.body.classList.remove('drag');
});
document.addEventListener('drop', e => {
  e.preventDefault();
  document.body.classList.remove('drag');
  addFiles(Array.from(e.dataTransfer.files));
});
document.addEventListener('keydown', e => {
  if (e.key === '/' && images.size && !byId('guide').open && !e.target.matches('input,select')) {
    e.preventDefault();
    byId('query').focus();
  }
});
