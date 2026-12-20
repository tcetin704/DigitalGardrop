(() => {
  const root = document.querySelector('#podium-results');
  const token = document.querySelector('#podium-token [name=__RequestVerificationToken]')?.value || '';
  let timer;
  let version = 0;
  const waits = new Set();
  const node = (tag, text, cls) => { const n=document.createElement(tag); if(text)n.textContent=text; if(cls)n.className=cls; return n; };
  function mount3D(record, body, snapshot) {
    const pane = node('section','','podium-3d');
    const title = node('h3','3D görünüm');
    const state = node('p','Model durumu kontrol ediliyor…','podium-3d-status');
    state.setAttribute('role','status');
    const controls = node('div','','podium-3d-controls');
    const start = node('button','3D model oluştur','podium-primary'); start.type='button'; start.hidden=true;
    const remove = node('button','3D modeli sil','fit-link fit-remove'); remove.type='button'; remove.hidden=true;
    const refresh = node('button','Durumu kontrol et','fit-link'); refresh.type='button'; refresh.hidden=true;
    const viewerBox = node('div','','podium-3d-stage'); viewerBox.hidden=true;
    controls.append(start, refresh, remove);
    pane.append(title, state, controls, viewerBox); body.append(pane);
    const endpoint = '/api/tryon/' + encodeURIComponent(record.id) + '/3d';
    let busy = false, localTimer;
    const schedule = () => {
      clearTimeout(localTimer); waits.delete(localTimer);
      localTimer = setTimeout(() => { waits.delete(localTimer); status(); }, 7000);
      waits.add(localTimer);
    };
    async function jsonRequest(url, options) {
      const response = await fetch(url, {...options,cache:'no-store'});
      if (!response.ok) {
        const error = await response.json().catch(() => ({}));
        throw new Error(error.message || '3D servisi isteği tamamlayamadı ('+response.status+').');
      }
      return response.status === 204 ? null : await response.json();
    }
    function render(data) {
      if (snapshot !== version) return;
      start.hidden = !data.configured || !['None','Failed'].includes(data.status);
      start.textContent = data.status === 'Failed' ? 'Tekrar oluştur' : '3D model oluştur';
      refresh.hidden = !['Pending','Processing','Unknown'].includes(data.status);
      remove.hidden = !['Succeeded','Failed','Pending','Processing','Unknown'].includes(data.status);
      remove.textContent = data.status === 'Unknown' ? 'Belirsiz yerel kaydı kaldır' : '3D modeli sil';
      viewerBox.hidden = data.status !== 'Succeeded';
      state.textContent = data.message || ({
        None: data.configured ? 'Bu denemeden döndürülebilir, dokulu bir 3D model oluştur.' : '3D üretimi için sunucuda Meshy API anahtarı gerekli.',
        Pending:'3D model sırada…', Processing:'3D model hazırlanıyor · %'+data.progress,
        Succeeded:'Sürükleyerek döndür, yakınlaştır. Bu tek görselden oluşturulmuş tahmini bir modeldir.',
        Failed:'3D üretimi başarısız oldu.', Unknown:'İstek doğrulanamadı. Meshy hesabını kontrol et.'
      }[data.status] || 'Durum bilinmiyor.');
      if (data.status === 'Succeeded' && !viewerBox.firstChild) {
        const viewer = document.createElement('model-viewer');
        viewer.setAttribute('src', endpoint+'/model');
        viewer.setAttribute('alt', record.title+' 3D sanal kombin');
        viewer.setAttribute('camera-controls',''); viewer.setAttribute('touch-action','pan-y');
        viewer.setAttribute('shadow-intensity','0.8'); viewer.setAttribute('auto-rotate','');
        viewer.addEventListener('error', () => { state.textContent='Model görüntülenemedi. GLB dosyasını indirerek açabilirsin.'; });
        const download = node('a','GLB dosyasını indir','fit-link');
        download.href=endpoint+'/model'; download.download='sanal-kombin.glb';
        viewerBox.append(viewer,download);
        setTimeout(() => {
          if (!customElements.get('model-viewer') && snapshot === version)
            state.textContent='3D görüntüleyici yüklenemedi. GLB dosyasını indirerek açabilirsin.';
        }, 4000);
      }
      if (data.status !== 'Succeeded') viewerBox.replaceChildren();
      if (data.configured && ['Pending','Processing'].includes(data.status)) schedule();
    }
    async function status() {
      if (snapshot !== version || busy) return;
      busy=true;
      try { render(await jsonRequest(endpoint)); }
      catch(e) { state.textContent=e.message; refresh.hidden=false; }
      finally { busy=false; }
    }
    refresh.onclick=status;
    start.onclick=async()=>{
      if (busy || !confirm('Bu sanal deneme görseli 3D model üretimi için Meshy hizmetine gönderilecek. API kredisi harcanabilir. Onaylıyor musun?')) return;
      busy=true; start.disabled=true; state.textContent='3D üretimi başlatılıyor…';
      try {render(await jsonRequest(endpoint,{method:'POST',headers:{'Content-Type':'application/json',RequestVerificationToken:token},body:JSON.stringify({consent:true})}));}
      catch(e){ state.textContent=e.message; refresh.hidden=false; }
      finally {busy=false;start.disabled=false;}
    };
    remove.onclick=async()=>{
      if(busy || !confirm(remove.textContent.startsWith('Belirsiz') ? 'Meshy hesabında olası işi kontrol edip sildiysen yerel kaydı kaldır. Doğrulanmamış uzak kayıt otomatik silinemez.' : '3D model ve sağlayıcıdaki kaydı silinsin mi? Sanal deneme fotoğrafı kalacak.'))return;
      busy=true; remove.disabled=true; clearTimeout(localTimer); waits.delete(localTimer);
      try { await jsonRequest(endpoint,{method:'DELETE',headers:{RequestVerificationToken:token}}); await load(); }
      catch(e){ state.textContent=e.message; }
      finally {busy=false;remove.disabled=false;}
    };
    status();
  }
  async function load() {
    const snapshot = ++version;
    waits.forEach(clearTimeout); waits.clear();
    try {
      const response = await fetch('/api/tryon', {cache:'no-store'});
      if (!response.ok) throw new Error('Denemeler yüklenemedi. Oturumunu kontrol et.');
      const records = await response.json();
      if (snapshot !== version) return;
      clearTimeout(timer);
      root.replaceChildren();
      if (!records.length) { root.append(node('p','Henüz sanal deneme yok. İlk denemeni başlatınca burada görünür.','fit-blank')); return; }
      for (const record of records) {
        const card=node('article','','podium-card');
        if (record.status === 'Succeeded') {
          const image=node('img'); image.src=`/api/tryon/${encodeURIComponent(record.id)}/image`; image.alt=`${record.title} sanal deneme sonucu`; image.loading='lazy';
          const preview=node('div','','podium-image'); preview.append(image); card.append(preview);
        } else card.append(node('div',record.status==='Failed'?'Görsel hazırlanamadı':'Görsel hazırlanıyor…','podium-image podium-placeholder'));
        const body=node('div','','podium-copy'); body.append(node('h2',record.title),node('time',new Date(record.createdAt).toLocaleString('tr-TR')),
          node('p',record.error || ({Pending:'Sırada',Processing:'İşleniyor',Succeeded:'Hazır'}[record.status] || record.status)));
        const del=node('button','Sil','fit-link fit-remove'); del.type='button'; del.onclick=async()=>{
          if(!confirm('Bu sanal deneme ve görseli silinsin mi?'))return;
          del.disabled=true; try { const r=await fetch(`/api/tryon/${encodeURIComponent(record.id)}`,{method:'DELETE',headers:{RequestVerificationToken:token}}); if(!r.ok)throw new Error(); await load(); }
          catch { del.disabled=false; body.append(node('p','Silme başarısız oldu. 3D modelin varsa önce onu kaldırmayı dene.')); }
        };
        if (record.status === 'Succeeded') mount3D(record, body, snapshot);
        body.append(del); card.append(body); root.append(card);
      }
      if (records.some(x => x.status === 'Pending' || x.status === 'Processing')) timer = setTimeout(load, 3000);
    } catch(e) { if (snapshot === version) root.replaceChildren(node('p',e.message,'fit-blank')); }
  }
  document.querySelector('#podium-refresh').onclick = load;
  load();
})();
