document.addEventListener('DOMContentLoaded', () => {
  const form = document.querySelector('[data-release-upload]');
  if (!form) return;
  const fileInput = form.querySelector('[data-file]');
  const label = form.querySelector('[data-file-label]');
  const drop = form.querySelector('[data-drop]');
  const submit = form.querySelector('[data-submit]');
  const cancel = form.querySelector('[data-cancel]');
  const wrap = form.querySelector('[data-progress-wrap]');
  const progress = form.querySelector('[data-progress]');
  const value = form.querySelector('[data-progress-value]');
  const message = form.querySelector('[data-feedback]');
  const stateKey = 'smartdtm-release-upload-v1';
  const parseIni = text => {
    const match = /^\s*(\d+(?:\.\d+)?)\s*([KMG]?)\s*$/i.exec(text || '');
    if (!match) return 0;
    return Math.floor(Number(match[1]) * ({K:1024,M:1048576,G:1073741824}[match[2].toUpperCase()] || 1));
  };
  const postLimit = parseIni(form.dataset.postMax);
  const chunkBytes = Math.max(262144, Math.min(2097152, postLimit ? Math.floor(postLimit / 2) : 2097152));
  const fileLimit = Number(form.dataset.releaseMax);
  let request = null;
  let upload = null;
  let stopped = false;
  const identity = file => `${file.name}|${file.size}|${file.lastModified}`;
  const fields = () => Array.from(new FormData(form).entries()).filter(([key]) => key !== 'installer');
  const metadataIdentity = () => JSON.stringify(fields().filter(([key]) => key !== '_csrf'));
  const persist = () => { if (upload) sessionStorage.setItem(stateKey, JSON.stringify(upload)); };
  const feedback = (text, error = false) => { message.classList.toggle('error', error); message.textContent = text; };
  const selected = () => {
    const file = fileInput.files?.[0];
    label.textContent = file ? `${file.name} · ${(file.size / 1048576).toFixed(1)} Mo` : 'Aucun fichier sélectionné';
    upload = null;
    if (!file) return;
    try {
      const saved = JSON.parse(sessionStorage.getItem(stateKey) || 'null');
      if (saved?.identity === identity(file) && saved.chunkBytes === chunkBytes && saved.metadataIdentity === metadataIdentity()) {
        upload = saved;
        feedback(`Transfert interrompu à ${Math.round(saved.next * chunkBytes / file.size * 100)} %. Cliquez sur « Importer et vérifier » pour reprendre.`);
      }
    } catch { sessionStorage.removeItem(stateKey); }
  };
  fileInput.addEventListener('change', selected);
  drop.addEventListener('dragover', event => { event.preventDefault(); drop.classList.add('dragging'); });
  drop.addEventListener('dragleave', () => drop.classList.remove('dragging'));
  drop.addEventListener('drop', event => {
    event.preventDefault(); drop.classList.remove('dragging');
    if (event.dataTransfer?.files?.length) { fileInput.files = event.dataTransfer.files; selected(); }
  });
  cancel.addEventListener('click', () => {
    stopped = true;
    request?.abort();
    submit.disabled = false;
    cancel.hidden = true;
    feedback('Transfert interrompu. Vous pouvez le reprendre avec le même fichier.');
  });
  form.addEventListener('submit', event => {
    if (!window.XMLHttpRequest || !window.crypto?.getRandomValues) return;
    event.preventDefault();
    if (request) return;
    const file = fileInput.files?.[0];
    if (!file) { feedback('Sélectionnez un fichier.', true); return; }
    if (file.size > fileLimit) { feedback(`Le fichier dépasse la limite de ${Math.round(fileLimit / 1048576)} Mo configurée pour SmartDTM.`, true); return; }
    if (postLimit && postLimit < 524288) { feedback('La limite PHP est trop basse pour ce transfert. Utilisez le dépôt SFTP.', true); return; }
    const metadata = metadataIdentity();
    const frozenFields = fields();
    if (!upload || upload.identity !== identity(file) || upload.metadataIdentity !== metadata) {
      const bytes = new Uint8Array(16); crypto.getRandomValues(bytes);
      upload = {id: Array.from(bytes, b => b.toString(16).padStart(2, '0')).join(''), identity: identity(file), metadataIdentity: metadata, next: 0, chunkBytes};
      persist();
    }
    const count = Math.ceil(file.size / chunkBytes);
    stopped = false;
    submit.disabled = true;
    cancel.hidden = false;
    wrap.hidden = false;
    feedback('Envoi sécurisé par blocs. Vous pouvez reprendre si la connexion est interrompue.');
    const sendNext = () => {
      if (stopped || upload.next >= count) return;
      const index = upload.next;
      const start = index * chunkBytes;
      const end = Math.min(file.size, start + chunkBytes);
      const data = new FormData();
      frozenFields.forEach(([key, field]) => data.append(key, field));
      data.append('chunk', file.slice(start, end), `${file.name}.part`);
      data.append('upload_id', upload.id);
      data.append('chunk_index', String(index));
      data.append('chunk_count', String(count));
      data.append('chunk_bytes', String(chunkBytes));
      data.append('total_size', String(file.size));
      request = new XMLHttpRequest();
      request.open('POST', '/admin/app-releases/upload-chunk');
      request.setRequestHeader('Accept', 'application/json');
      request.upload.onprogress = e => {
        const sent = start + (e.lengthComputable ? Math.min(e.loaded, end - start) : 0);
        const percent = Math.min(100, Math.round(sent / file.size * 100));
        progress.value = percent;
        value.textContent = `${percent} %`;
        progress.setAttribute('aria-label', `Transfert ${percent} %`);
        if (percent === 100) feedback('Transfert terminé. Vérification de l’intégrité sur le serveur…');
      };
      request.onload = () => {
        let body = {};
        try { body = JSON.parse(request.responseText); } catch {}
        const status = request.status;
        request = null;
        if (status >= 200 && status < 300 && body.data?.id) {
          sessionStorage.removeItem(stateKey);
          feedback('Fichier complet vérifié et enregistré en brouillon. Ouverture de la version…');
          window.location.href = `/admin/app-releases#release-${body.data.id}`;
          return;
        }
        if (status >= 200 && status < 300 && Number.isInteger(body.data?.next_index)) {
          upload.next = body.data.next_index;
          persist();
          setTimeout(sendNext, 0);
          return;
        }
        stopped = true;
        submit.disabled = false;
        cancel.hidden = true;
        if ([409, 413, 422].includes(status)) { sessionStorage.removeItem(stateKey); upload = null; }
        feedback(body.error?.message || `Import impossible (HTTP ${status}). Vous pouvez réessayer.`, true);
      };
      request.onerror = () => { request = null; stopped = true; submit.disabled = false; cancel.hidden = true; feedback('Connexion interrompue. Cliquez sur « Importer et vérifier » pour reprendre.', true); };
      request.onabort = () => { request = null; };
      request.send(data);
    };
    sendNext();
  });
});
