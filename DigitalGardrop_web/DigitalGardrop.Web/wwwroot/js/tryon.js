(() => {
  'use strict';
  const $ = s => document.querySelector(s);
  const el = (tag, text, cls) => {
    const n = document.createElement(tag);
    if (text) n.textContent = text;
    if (cls) n.className = cls;
    return n;
  };
  const form = $('#fit-form'), file = $('#fit-file'), submit = $('#fit-start');
  const profileForm = $('#fit-profile-form');
  const consent = $('#fit-consent'), search = $('#fit-search'), choices = $('#fit-choices');
  const results = $('#fit-results'), preview = $('#fit-preview');
  const token = form.querySelector('[name=__RequestVerificationToken]').value;
  const params = new URLSearchParams(location.search);
  let kind = params.has('outfitId') ? 'outfits' : 'clothes';
  let selected = Number(params.get(kind === 'outfits' ? 'outfitId' : 'clothingItemId'));
  let catalog = {clothes: [], outfits: [], maxPieces: 10}, profileReady = false, profileHasFace = false, busy = false, pending = false, timer, sequence = 0;
  function notice(message = '') {
    $('#fit-error').hidden = !message;
    $('#fit-error').textContent = message;
  }
  async function request(path = '', method = 'GET', body) {
    let r;
    try {
      r = await fetch('/api/tryon' + path, {
        method, body, cache: 'no-store', redirect: 'error',
        headers: method === 'GET' ? {} : {RequestVerificationToken: token}
      });
    } catch {
      throw new Error('Bağlantı kesildi. Tekrar göndermeden önce denemelerini yenile.');
    }
    if (r.status === 204) return;
    const json = await r.json().catch(() => null);
    if (r.ok && json) return json;
    const fallback = {401:'Oturumun sona erdi. Yeniden giriş yap.', 413:'Fotoğraf en fazla 5 MB olabilir.',
      429:'Deneme sınırına ulaştın. Beş dakika sonra tekrar dene.'};
    throw new Error(fallback[r.status] || json?.errors?.tryOn?.[0] || json?.message ||
      'İşlem tamamlanamadı. Kaydı ve bağlantını kontrol edip sayfayı yenile.');
  }
  function update() {
    const choice = catalog[kind].find(x => x.id === selected && x.available);
    const useProfile = profileReady && $('#fit-use-profile').checked;
    submit.disabled = busy || pending || !choice || (!useProfile && !file.files.length) || !consent.checked;
    $('#fit-selection').textContent = choice ? 'Seçimin · ' + choice.name :
      kind === 'outfits' ? `Tüm parçalarının fotoğrafı olan 2–${catalog.maxPieces ?? 4} parçalık bir kombin seç.` :
        'Kendi hesabına fotoğraf yüklediğin bir parça seç.';
  }
  function drawChoices() {
    document.querySelectorAll('#tryon [data-kind]').forEach(b =>
      b.setAttribute('aria-pressed', String(b.dataset.kind === kind)));
    choices.replaceChildren();
    const needle = search.value.trim().toLocaleLowerCase('tr');
    const rows = catalog[kind].filter(o => [o.name,...o.items.map(i=>i.color+' '+i.category+' '+i.name)]
      .join(' ').toLocaleLowerCase('tr').includes(needle)).sort((a,b) => Number(b.available)-Number(a.available));
    $('#fit-total').textContent = rows.length + ' sonuç';
    for (const row of rows) {
      const button = el('button', '', 'fit-choice');
      button.type = 'button';
      button.disabled = !row.available;
      button.setAttribute('aria-pressed', String(row.id === selected && row.available));
      button.onclick = () => {
        selected = row.id;
        choices.querySelectorAll('button').forEach(b => b.setAttribute('aria-pressed',String(b===button)));
        update();
      };
      const photos = el('span', '', 'fit-thumbs');
      for (const i of row.items.slice(0, 3)) {
        if (!i.imageUrl?.startsWith('/uploads/clothing/')) continue;
        const img = el('img');
        img.loading = 'lazy';
        img.src = i.imageUrl;
        img.alt = '';
        img.onerror = () => img.remove();
        photos.append(img);
      }
      const detail = kind === 'clothes' ? row.items[0].color : row.items.length + ' parça';
      button.append(photos, el('strong',row.name), el('small',detail));
      if (!row.available) {
        const reason = row.unavailableReason || 'Fotoğraf veya parça sayısı uygun değil.';
        button.append(el('small', reason, 'fit-choice-reason'));
        button.title = reason;
      }
      choices.append(button);
    }
    if (!rows.length) {
      const empty = el('div', needle ? 'Aramanla eşleşen parça yok.' : 'Burada henüz bir kayıt yok. ', 'fit-blank');
      if (!needle) {
        const link = el('a', kind === 'outfits' ? 'Kombin oluştur' : 'Kıyafet ekle');
        link.href = kind === 'outfits' ? '/Outfits/Create' : '/ClothingItems/Create';
        empty.append(link);
      }
      choices.append(empty);
    }
    update();
  }
  document.querySelectorAll('#tryon [data-kind]').forEach(b => b.onclick = () => {
    if (kind !== b.dataset.kind) { kind = b.dataset.kind; selected = 0; search.value = ''; drawChoices(); }
  });
  search.oninput = drawChoices;
  consent.onchange = update;
  function showPhoto() {
    if (preview.hasAttribute('src')) URL.revokeObjectURL(preview.src);
    preview.removeAttribute('src');
    const image = file.files[0];
    if (image && (image.size > 5242880 || !/^image\/(jpeg|png|webp)$/.test(image.type))) {
      file.value = '';
      notice('JPG, PNG veya WebP biçiminde en fazla 5 MB bir fotoğraf seç.');
    }
    preview.hidden = !file.files.length;
    $('.fit-replace').hidden = preview.hidden;
    $('.fit-hint').hidden = !preview.hidden;
    if (!preview.hidden) preview.src = URL.createObjectURL(image);
    consent.checked = false;
    update();
  }
  file.onchange = () => { notice(); showPhoto(); };
  $('#fit-use-profile').onchange = () => {
    const saved = $('#fit-use-profile').checked;
    $('.fit-upload').hidden = saved;
    $('#fit-photo-tip').hidden = saved;
    if (saved) { file.value = ''; showPhoto(); }
    consent.checked = false;
    update();
  };
  function drawRecord(r) {
    const row = el('article','','fit-record');
    if (r.status === 'Succeeded') {
      const link = el('a');
      link.href = '/api/tryon/' + encodeURIComponent(r.id) + '/image';
      link.target = '_blank';
      link.rel = 'noopener';
      const image = el('img');
      image.src = link.href;
      image.alt = r.title + ' denemesini büyüt';
      link.append(image);
      row.append(link);
    }
    const info = el('div');
    info.append(el('h3', r.title), el('small', new Date(r.createdAt).toLocaleString('tr-TR')));
    const labels = {Pending:'Sırada…', Processing:'Görsel hazırlanıyor…', Failed:'Tamamlanamadı', Succeeded:'Hazır · Büyütmek için görsele dokun.'};
    info.append(el('p', r.error || labels[r.status]));
    row.append(info);
    if (r.status === 'Failed') {
      const retry = el('button','Tekrar dene','fit-link');
      retry.onclick = () => {
        kind = r.outfitId ? 'outfits' : 'clothes';
        selected = r.outfitId || r.clothingItemId;
        search.value = '';
        notice();
        drawChoices();
        file.value = '';
        showPhoto();
        file.focus();
        form.scrollIntoView();
      };
      row.append(retry);
    }
    const remove = el('button','Sil','fit-link fit-remove');
    remove.onclick = async () => {
      if (!confirm('Bu deneme ve varsa sonucu silinsin mi? Başlamış bir dış servis işleminin ücreti geri alınamaz.')) return;
      remove.disabled = true;
      try { await request('/'+encodeURIComponent(r.id), 'DELETE'); await refresh(); }
      catch (e) { remove.disabled = false; notice(e.message); }
    };
    row.append(remove);
    return row;
  }
  async function refresh() {
    const version = ++sequence;
    clearTimeout(timer);
    try {
      const rows = await request();
      if (version !== sequence) return;
      pending = rows.some(x => x.status === 'Pending' || x.status === 'Processing');
      results.replaceChildren(...rows.map(drawRecord));
      if (!rows.length) results.append(el('div','İlk denemeni başlattığında sonucunu burada göreceksin.', 'fit-blank'));
      update();
      if (pending) timer = setTimeout(refresh, 3000);
    } catch (e) {
      if (version === sequence) results.replaceChildren(el('p',e.message));
    }
  }
  async function load() {
    try {
      catalog = await request('/catalog');
      profileReady = catalog.hasProfile;
      $('#fit-saved-choice').hidden = !profileReady;
      $('#fit-use-profile').checked = profileReady;
      $('.fit-upload').hidden = profileReady;
      $('#fit-photo-tip').hidden = profileReady;
      $('#fit-setup').hidden = catalog.configured;
      drawChoices();
      choices.querySelector('[aria-pressed=true]')?.scrollIntoView({block:'nearest'});
    } catch (e) { choices.textContent = e.message; }
  }
  async function loadProfile() {
    try {
      const p = await request('/profile');
      profileReady = p.configured;
      profileHasFace = p.hasFace === true;
      $('#fit-profile-status').textContent = profileReady
        ? `Kayıtlı · ${p.heightCm} cm · ${profileHasFace ? 'Yüz referansı hazır' : 'Yüz referansı eksik'}`
        : 'Henüz profil yok';
      $('#fit-profile-delete').hidden = !profileReady;
      $('#fit-profile-update-tip').hidden = !profileReady;
      for (const key of ['front', 'side', 'back']) profileForm.elements[key].required = !profileReady;
      profileForm.elements.face.required = !profileHasFace;
      savedArea = p.faceArea || null;
      if (profileReady && !profileForm.elements.front.files.length)
        await showMaskPhoto(null, savedArea);
      else if (!profileReady && !profileForm.elements.front.files.length)
        clearMaskPreview();
      if (profileReady) {
        for (const key of ['heightCm', 'chestCm', 'waistCm', 'hipCm']) profileForm.elements[key].value = p[key];
      }
      $('#fit-saved-choice').hidden = !profileReady;
      $('#fit-use-profile').checked = profileReady;
      $('.fit-upload').hidden = profileReady;
      $('#fit-photo-tip').hidden = profileReady;
      update();
    } catch (e) { $('#fit-profile-error').hidden = false; $('#fit-profile-error').textContent = e.message; }
  }
  // Manual head box on the exact first reference. Store normalized integer coordinates.
  const maskCanvas = $('#fit-mask-canvas'), maskPanel = $('#fit-mask-panel');
  let maskPhoto = null, faceArea = null, savedArea = null, maskDirty = false, maskVersion = 0, dragStart = null;
  const clamp = (number, min, max) => Math.min(max, Math.max(min, number));
  const validArea = a => a && a.x >= 0 && a.y >= 0 && a.width >= 200 && a.width <= 8000 &&
    a.height >= 200 && a.height <= 6500 && a.x + a.width <= 10000 && a.y + a.height <= 10000;
  function drawMask() {
    if (!maskPhoto) return;
    const ctx = maskCanvas.getContext('2d');
    ctx.drawImage(maskPhoto, 0, 0, maskCanvas.width, maskCanvas.height);
    if (faceArea) {
      const x = faceArea.x * maskCanvas.width / 10000, y = faceArea.y * maskCanvas.height / 10000;
      const w = faceArea.width * maskCanvas.width / 10000, h = faceArea.height * maskCanvas.height / 10000;
      ctx.fillStyle = 'rgba(31, 160, 140, .23)'; ctx.fillRect(x, y, w, h);
      ctx.strokeStyle = '#13897a'; ctx.lineWidth = 3; ctx.strokeRect(x, y, w, h);
    }
    $('#fit-mask-status').textContent = validArea(faceArea) ? 'Korunacak yüz alanı seçildi.' : 'Henüz geçerli bir yüz alanı seçilmedi.';
  }
  function clearMaskPreview() {
    maskVersion++;
    maskPhoto = null; faceArea = null; dragStart = null;
    maskCanvas.width = maskCanvas.height = 1;
    maskPanel.hidden = true;
  }
  async function showMaskPhoto(file, initialArea) {
    const version = ++maskVersion;
    const url = file ? URL.createObjectURL(file) : '/api/tryon/profile/front?t=' + Date.now();
    const image = new Image();
    try {
      await new Promise((resolve, reject) => {
        image.onload = resolve; image.onerror = reject; image.src = url;
      });
      if (version !== maskVersion) return;
      dragStart = null; maskPhoto = image;
      const scale = Math.min(1, 600 / Math.max(image.naturalWidth, image.naturalHeight));
      maskCanvas.width = Math.max(1, Math.round(image.naturalWidth * scale));
      maskCanvas.height = Math.max(1, Math.round(image.naturalHeight * scale));
      faceArea = initialArea && validArea(initialArea) ? {...initialArea} : null;
      maskDirty = !!file;
      maskPanel.hidden = false;
      drawMask();
    } catch {
      if (version !== maskVersion) return;
      clearMaskPreview();
      maskDirty = !!file; // Do not reuse the old mask on an unreadable new photo.
    } finally {
      if (file) URL.revokeObjectURL(url);
    }
  }
  function maskPoint(e) {
    const r = maskCanvas.getBoundingClientRect();
    return {x: Math.round(clamp((e.clientX-r.left)/r.width, 0, 1)*10000),
      y: Math.round(clamp((e.clientY-r.top)/r.height, 0, 1)*10000)};
  }
  maskCanvas.addEventListener('pointerdown', e => {
    if (!maskPhoto || (e.pointerType === 'mouse' && e.button !== 0)) return;
    e.preventDefault(); maskCanvas.setPointerCapture(e.pointerId); dragStart = maskPoint(e);
  });
  maskCanvas.addEventListener('pointermove', e => {
    if (!dragStart) return;
    const point = maskPoint(e);
    faceArea = {x:Math.min(dragStart.x,point.x), y:Math.min(dragStart.y,point.y),
      width:Math.abs(dragStart.x-point.x), height:Math.abs(dragStart.y-point.y)};
    maskDirty = true; drawMask();
  });
  const finishMask = () => {
    if (!dragStart) return;
    dragStart = null;
    if (!validArea(faceArea)) faceArea = null;
    drawMask();
  };
  maskCanvas.addEventListener('pointerup', finishMask);
  maskCanvas.addEventListener('pointercancel', finishMask);
  maskCanvas.addEventListener('keydown', e => {
    if (!maskPhoto || !['Enter','ArrowUp','ArrowDown','ArrowLeft','ArrowRight'].includes(e.key)) return;
    e.preventDefault();
    if (!faceArea || e.key === 'Enter') faceArea = {x:3800,y:500,width:2400,height:1800};
    else {
      const dx = e.key === 'ArrowLeft' ? -150 : e.key === 'ArrowRight' ? 150 : 0;
      const dy = e.key === 'ArrowUp' ? -150 : e.key === 'ArrowDown' ? 150 : 0;
      if (e.shiftKey) {
        faceArea.width = clamp(faceArea.width+dx,200,Math.min(8000,10000-faceArea.x));
        faceArea.height = clamp(faceArea.height+dy,200,Math.min(6500,10000-faceArea.y));
      } else {
        faceArea.x = clamp(faceArea.x+dx,0,10000-faceArea.width);
        faceArea.y = clamp(faceArea.y+dy,0,10000-faceArea.height);
      }
    }
    maskDirty = true; drawMask();
  });
  $('#fit-mask-clear').onclick = () => { faceArea = null; maskDirty = true; drawMask(); };
  profileForm.elements.front.addEventListener('change', () => {
    const front = profileForm.elements.front.files[0];
    if (front) {
      clearMaskPreview(); maskDirty = true;
      showMaskPhoto(front, null);
    } else if (profileReady) showMaskPhoto(null, savedArea);
    else clearMaskPreview();
  });

  // Telefon fotoğrafları sıkça 16 MP veya 5 MB sınırını aşar. Önce tarayıcıda
  // çöz, oranı koruyarak küçült ve gerçek bir JPEG olarak yeniden kodla.
  async function prepareProfilePhoto(photo, label, maxEdge = 1536) {
    if (!photo || !photo.size) throw new Error(`${label}: bir fotoğraf seç.`);
    if (photo.size > 50 * 1024 * 1024) throw new Error(`${label}: kaynak fotoğraf 50 MB'den büyük. Daha küçük bir kopya seç.`);
    const url = URL.createObjectURL(photo);
    const image = new Image();
    let canvas;
    try {
      await new Promise((resolve, reject) => {
        image.onload = resolve;
        image.onerror = () => reject(new Error(`${label}: tarayıcı fotoğrafın içeriğini okuyamadı. Fotoğrafı JPEG olarak dışa aktar ve tekrar seç.`));
        image.src = url;
      });
      const width = image.naturalWidth, height = image.naturalHeight;
      if (!width || !height) throw new Error(`${label}: fotoğrafın çözünürlüğü okunamadı.`);
      const scale = Math.min(1, maxEdge / Math.max(width, height));
      canvas = document.createElement('canvas');
      canvas.width = Math.max(1, Math.round(width * scale));
      canvas.height = Math.max(1, Math.round(height * scale));
      const context = canvas.getContext('2d');
      if (!context) throw new Error(`${label}: fotoğrafı hazırlamak mümkün olmadı.`);
      context.fillStyle = '#fff';
      context.fillRect(0, 0, canvas.width, canvas.height);
      context.drawImage(image, 0, 0, canvas.width, canvas.height);
      let jpeg = await new Promise(resolve => canvas.toBlob(resolve, 'image/jpeg', 0.94));
      if (jpeg?.size > 5 * 1024 * 1024)
        jpeg = await new Promise(resolve => canvas.toBlob(resolve, 'image/jpeg', 0.88));
      if (!jpeg || !jpeg.size || jpeg.type !== 'image/jpeg' || jpeg.size > 5 * 1024 * 1024)
        throw new Error(`${label}: JPEG kopyası hazırlanamadı. Daha küçük bir fotoğraf seç.`);
      return jpeg;
    } finally {
      URL.revokeObjectURL(url);
      image.removeAttribute('src');
      if (canvas) { canvas.width = 0; canvas.height = 0; }
    }
  }
  profileForm.onsubmit = async event => {
    event.preventDefault();
    const data = new FormData(profileForm);
    data.set('consent', String(profileForm.elements.consent.checked));
    const button = profileForm.querySelector('[type=submit]');
    const error = $('#fit-profile-error');
    const status = $('#fit-profile-upload-status');
    button.disabled = true;
    error.hidden = true;
    status.textContent = 'Fotoğraflar hazırlanıyor…';
    try {
      const bodyCount = ['front','side','back'].filter(key => profileForm.elements[key].files.length).length;
      if ((bodyCount !== 0 && bodyCount !== 3) || (!profileReady && bodyCount !== 3))
        throw new Error('Vücut fotoğraflarını birlikte seç: ön, yan ve arka.');
      if (!profileHasFace && !profileForm.elements.face.files.length)
        throw new Error('Yakın plan yüz referansını seç.');
      for (const [key, label, edge] of [['front', 'Önden fotoğraf', 2048], ['side', 'Yandan fotoğraf', 1536], ['back', 'Arkadan fotoğraf', 1536], ['face', 'Yakın plan yüz', 2048]]) {
        data.delete(key);
        const photo = profileForm.elements[key].files[0];
        if (!photo) continue;
        status.textContent = `${label} hazırlanıyor…`;
        const prepared = await prepareProfilePhoto(photo, label, edge);
        data.set(key, prepared, `${key}.jpg`);
      }
      if (maskDirty) {
        data.set('updateFaceArea', 'true');
        if (validArea(faceArea)) {
          data.set('faceX', String(faceArea.x)); data.set('faceY', String(faceArea.y));
          data.set('faceWidth', String(faceArea.width)); data.set('faceHeight', String(faceArea.height));
        }
      }
      status.textContent = 'Şifreli profil kaydediliyor…';
      const r = await fetch('/api/tryon/profile', {method:'POST', body:data, cache:'no-store', headers:{RequestVerificationToken:profileForm.querySelector('[name=__RequestVerificationToken]').value}});
      const body = await r.json().catch(() => null);
      if (!r.ok) {
        const details = body?.errors ? Object.values(body.errors).flat().join(' ') : '';
        throw new Error(body?.message || details || (r.status === 413 ? 'Yüklenen fotoğrafların toplam boyutu fazla.' : r.status === 401 ? 'Oturumun sona erdi. Tekrar giriş yap.' : `Profil kaydedilemedi (HTTP ${r.status}).`));
      }
      for (const key of ['front', 'side', 'back', 'face']) profileForm.elements[key].value = '';
      maskDirty = false;
      status.textContent = 'Kişisel profilin kaydedildi.';
      await loadProfile(); await load();
    } catch (e) { error.hidden = false; error.textContent = e.message; status.textContent = ''; }
    finally { button.disabled = false; }
  };
  $('#fit-profile-delete').onclick = async () => {
    if (!confirm('Şifreli fotoğraflarını ve ölçülerini silmek istiyor musun?')) return;
    try { await request('/profile', 'DELETE'); profileReady = false; profileHasFace = false; maskDirty = false; savedArea = null; clearMaskPreview(); profileForm.reset(); await loadProfile(); await load(); }
    catch (e) { $('#fit-profile-error').hidden = false; $('#fit-profile-error').textContent = e.message; }
  };
  $('#fit-refresh').onclick = () => { load(); refresh(); };
  form.onsubmit = async event => {
    event.preventDefault();
    if (submit.disabled) return;
    busy = true;
    update();
    notice();
    const data = new FormData();
    data.append('consent', String(consent.checked));
    if (profileReady && $('#fit-use-profile').checked) data.append('useSavedProfile', 'true');
    else data.append('photo', file.files[0], 'photo');
    data.append(kind === 'clothes' ? 'clothingItemId' : 'outfitId', String(selected));
    try {
      await request('', 'POST', data);
      file.value = '';
      showPhoto();
      await refresh();
      $('#fit-history').scrollIntoView({block:'start'});
    } catch (e) { notice(e.message); }
    finally { busy = false; update(); }
  };
  load();
  loadProfile();
  refresh();
})();
