(() => {
  const main = document.querySelector('#intake-form');
  if (main) {
    const file = main.querySelector('#ImageFile');
    const ai = main.querySelector('#AiNormalizeImage');
    const target = main.querySelector('#ExtractionTarget');
    const sync = () => {
      const mode = main.querySelector('input[name=UploadMode]:checked')?.value || 'garment';
      document.querySelector('#intake-target').hidden = mode !== 'worn';
      document.querySelector('#intake-internet').hidden = mode !== 'internet';
      target.required = mode === 'worn';
      target.disabled = mode !== 'worn';
      file.required = mode !== 'garment';
      ai.required = mode === 'worn';
      document.querySelector('#intake-mode-note').textContent = {
        garment: 'Ürünü tek başına fotoğrafla. AI seçeneğiyle arka planı temizleyebilirsin.',
        worn: 'Sadece ayrılacak ürünü tarif et. AI kişiyi ve diğer ürünleri katalog görselinden çıkarır.',
        internet: 'Kullanma hakkın olan ürün görselini indir veya doğrudan görsel bağlantısı ile getir.'
      }[mode];
    };
    main.querySelectorAll('input[name=UploadMode]').forEach(n => n.addEventListener('change', sync));
    sync();
    document.querySelector('#intake-import').onclick = async e => {
      const button = e.currentTarget, status = document.querySelector('#intake-import-status');
      button.disabled = true;
      status.textContent = 'Görsel getiriliyor…';
      try {
        const url = new URL(document.querySelector('#intake-url').value);
        if (url.protocol !== 'https:' || url.username || url.password || url.port) throw new Error();
        const response = await fetch(url.href, {mode:'cors', credentials:'omit', redirect:'error', referrerPolicy:'no-referrer', signal:AbortSignal.timeout(15000)});
        const types = {'image/jpeg': 'jpg','image/png':'png','image/webp':'webp'};
        const type = response.headers.get('content-type')?.split(';')[0].toLowerCase();
        if (!response.ok || !types[type] || !response.body) throw new Error();
        const reader = response.body.getReader(), chunks = [];
        let size = 0;
        while (true) {
          const {done,value} = await reader.read();
          if (done) break;
          size += value.byteLength;
          if (size > 5 * 1024 * 1024) { await reader.cancel(); throw new Error(); }
          chunks.push(value);
        }
        const image = new File(chunks, 'internet.' + types[type], {type});
        const transfer = new DataTransfer(); transfer.items.add(image); file.files = transfer.files;
        file.dispatchEvent(new Event('change'));
        status.textContent = 'Görsel seçildi; kaydedildiğinde kendi gardırobuna yüklenir.';
      } catch { status.textContent = 'Bağlantı açılamadı. Görseli cihazına indir ve dosyayı seç (JPG, PNG veya WebP, 5 MB).'; }
      finally { button.disabled = false; }
    };
    main.addEventListener('submit', () => {
      if (!main.checkValidity() || (window.jQuery?.fn.valid && !window.jQuery(main).valid())) return;
      document.querySelector('#intake-submit').disabled = true;
      document.querySelector('#intake-wait').hidden = false;
    });
  }
  const batch = document.querySelector('#batch-form');
  if (batch) {
    const items = document.querySelector('#batch-items'), add = document.querySelector('#batch-add');
    const reindex = () => {
      [...items.children].forEach((entry, i) => {
        entry.querySelector('legend').textContent = 'Parça ' + (i+1);
        entry.querySelectorAll('[name]').forEach(n => n.name = n.name.replace(/Items\[\d+\]/, 'Items['+i+']'));
        entry.querySelector('.batch-remove').disabled = items.children.length <= 2;
      });
      add.disabled = items.children.length >= 4;
    };
    add.onclick = () => {
      if (items.children.length >= 4) return;
      const next = items.firstElementChild.cloneNode(true);
      next.querySelectorAll('input,select').forEach(n => n.value = '');
      items.append(next); reindex();
    };
    items.addEventListener('click', e => {
      if (e.target.closest('.batch-remove') && items.children.length > 2) {
        e.target.closest('.batch-entry').remove(); reindex();
      }
    });
    batch.addEventListener('submit', () => {
      if (!batch.checkValidity()) return;
      document.querySelector('#batch-submit').disabled = true;
      document.querySelector('#batch-wait').hidden = false;
    });
    reindex();
  }
})();
