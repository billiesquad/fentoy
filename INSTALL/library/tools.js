'use strict';
const utility = byId('utility'), body = byId('utilityBody');
byId('dismiss').onclick = () => utility.close();

function showTool(title, description) {
  byId('utilityTitle').textContent = title;
  body.replaceChildren(element('p', description));
  utility.showModal();
}
function command(text, parent = body) {
  const block = element('div', '', 'snippet');
  const code = element('code', text);
  const copy = button('Copy', async () => {
    try {
      await navigator.clipboard.writeText(text);
      copy.textContent = 'Copied';
    } catch {
      const selection = getSelection();
      selection.selectAllChildren(code);
      copy.textContent = 'Press Ctrl+C';
    }
  });
  block.append(code, copy);
  parent.append(block);
}
byId('catalog').onclick = () => {
  showTool('Image catalog', 'Run the command in your extracted package folder. Install aria2 first. Downloads resume and are checked against the pinned SHA-256 before the ISO appears.');
  const platforms = element('select', '');
  platforms.setAttribute('aria-label', 'Download platform');
  for (const name of ['Windows · Python 3', 'Linux', 'aria2c only']) platforms.add(new Option(name));
  if (!navigator.platform.startsWith('Win')) platforms.selectedIndex = 1;
  const list = element('section', '');
  body.append(platforms, list);
  function refresh() {
    list.replaceChildren();
    for (const item of imageCatalog) {
      const section = element('article', '');
      const link = element('a', 'Publisher ↗');
      Object.assign(link, {href:item.page, target:'_blank', rel:'noopener noreferrer'});
      section.append(link, element('h3', item.name + ' ' + item.version),
        element('p', size(item.bytes) + ' · ' + item.description),
        element('code', item.sha256, 'checksum'));
      const actions = element('div', '');
      if (item.id === 'raye') {
        const label = element('label', ''), check = element('input', '');
        check.type = 'checkbox';
        check.onchange = () => actions.hidden = !check.checked;
        actions.hidden = true;
        label.append(check, ' I have read and agree to the terms on Raye’s download page.');
        section.append(label);
      }
      const options = ' fetch ' + item.id + ' .' + (item.id === 'raye' ? ' --accept-raye-terms' : '');
      const raw = 'aria2c --no-conf=true -c -x4 -s4 --auto-file-renaming=false --check-integrity=true --checksum=sha-256=' + item.sha256 + ' "' + item.url + '"';
      if (platforms.selectedIndex === 2) {
        actions.append(element('p', 'Download to an empty staging folder. Move the ISO to your USB only after aria2c reports OK.'));
      }
      command(['py fentoy-tools.py' + options, './fentoyctl' + options, raw][platforms.selectedIndex], actions);
      section.append(actions);
      list.append(section);
    }
  }
  platforms.onchange = refresh;
  refresh();
};

function reportPicker(type) {
  const input = element('input', '');
  input.type = 'file';
  input.accept = '.json';
  input.setAttribute('aria-label', 'Open diagnostic report');
  const report = element('div', '', 'report');
  input.onchange = async () => {
    report.replaceChildren();
    try {
      const file = input.files[0];
      if (!file || file.size > 4194304) throw Error();
      // Windows PowerShell 5 redirection can produce UTF-16LE.
      const bytes = new Uint8Array(await file.arrayBuffer());
      const encoding = bytes[0] === 255 && bytes[1] === 254 ? 'utf-16le' : 'utf-8';
      const data = JSON.parse(new TextDecoder(encoding).decode(bytes));
      if (data.check !== type || !Array.isArray(data.checks) || data.checks.length > 10000) throw Error();
      for (const item of data.checks) {
        if (!['ok','warning','error'].includes(item.status)) throw Error();
        const row = element('article', '');
        row.append(element('strong', item.status.toUpperCase() + ' · ' + item.name),
                   element('p', item.message));
        report.append(row);
      }
    } catch {
      report.textContent = 'Select the matching JSON report (up to 4 MiB).';
    }
  };
  body.append(element('h3', 'Read a saved report'), input, report);
}
byId('doctor').onclick = () => {
  showTool('Linux Doctor', 'Boot a working Linux live system. Identify your installed Linux root with lsblk -f. Mount it read-only at /mnt/system, including any separate boot partitions.');
  command('./fentoyctl doctor --root /mnt/system --json > doctor.json');
  body.append(element('p', 'Checks mount references, free space, kernels, initramfs files, boot entries and recent text logs. The report suggests next steps. It makes no repairs.'));
  reportPicker('rescue');
};
byId('health').onclick = () => {
  showTool('USB health', 'Select your data folder to read each image and compare it with catalog or local checksums. Missing references are reported separately. This does not test flash wear.');
  const pick = element('input', '');
  pick.type = 'file';
  pick.webkitdirectory = true;
  pick.multiple = true;
  pick.hidden = true;
  pick.onchange = async () => {
    const files = Array.from(pick.files);
    utility.close();
    if (active || importing) return;
    await addFiles(files);
    const queue = files.map(f => images.get(filename(f))).filter(Boolean);
    if (!queue.length) {
      byId('notice').textContent = 'No supported images in that folder.';
      return;
    }
    start(queue);
    if (active) active.health = queue;
  };
  body.append(pick, button('Check USB folder', () => pick.click(), 'solid'),
    element('h3', 'Include space and x64 boot files'),
    element('p', 'For a fuller report, substitute the actual data and EFI mount points. Omit --efi if the EFI partition is unavailable.'));
  command('./fentoyctl health /mnt/data --efi /mnt/efi --json > health.json');
  command('py fentoy-tools.py health E:\\ --efi F:\\ --json > health.json');
  reportPicker('health');
};
