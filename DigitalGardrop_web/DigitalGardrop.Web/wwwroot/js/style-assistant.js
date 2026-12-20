(() => {
    const root = document.getElementById('styleChat');
    if (!root) return;
    const thread = document.getElementById('styleThread');
    const form = document.getElementById('styleChatForm');
    const input = document.getElementById('styleChatInput');
    const send = document.getElementById('styleChatSend');
    const aiButton = document.getElementById('styleAiButton');
    const consent = document.getElementById('styleAiConsent');
    const newChat = document.getElementById('styleNewChat');
    const errorBox = document.getElementById('styleChatError');
    const mode = document.getElementById('styleMode');
    const configured = root.dataset.aiConfigured === 'true';
    const token = () => form.querySelector('input[name="__RequestVerificationToken"]')?.value;
    const welcome = document.getElementById('styleWelcome').cloneNode(true);
    const archive = document.getElementById('styleArchive');
    const archiveList = document.getElementById('styleArchiveList');
    const archiveStatus = document.getElementById('styleArchiveStatus');
    const archiveSearch = document.getElementById('styleArchiveSearch');
    const archiveTools = document.getElementById('styleArchiveTools');
    const editForm = document.getElementById('styleArchiveEdit');
    const titleInput = document.getElementById('styleArchiveTitleInput');
    const confirmDelete = document.getElementById('styleArchiveConfirm');
    const archiveUrl = root.dataset.archiveUrl;
    let conversations = [];
    let currentId = null;
    let restoring = false;
    let archiveLoaded = false;
    let aiAllowed = false;
    let busy = false;

    function element(tag, cls, text) {
        const node = document.createElement(tag);
        if (cls) node.className = cls;
        if (text !== undefined) node.textContent = text;
        return node;
    }
    function scrollToEnd() { if (!restoring) thread.scrollTop = thread.scrollHeight; }
    function setError(text) { errorBox.hidden = !text; errorBox.textContent = text || ''; }
    function resizeInput() {
        input.style.height = 'auto';
        input.style.height = Math.min(input.scrollHeight, 150) + 'px';
    }
    function setMode() {
        mode.replaceChildren(element('span', 'dg-chat-dot' + (aiAllowed ? ' active' : '')));
        mode.append(document.createTextNode(aiAllowed ? 'AI izinli' : configured ? 'Yerel mod · AI hazır' : 'Yerel mod'));
        aiButton.textContent = aiAllowed ? 'AI’yi kapat' : 'AI’yi aç';
        aiButton.setAttribute('aria-pressed', String(aiAllowed));
    }
    function toggleConsent(on) {
        consent.hidden = !on;
        aiButton.setAttribute('aria-expanded', String(on));
    }
    function makeRow(role) {
        const row = element('div', 'dg-chat-row dg-chat-' + role);
        if (role === 'assistant') {
            const avatar = element('span', 'dg-chat-message-avatar', '✦');
            avatar.setAttribute('aria-hidden', 'true');
            row.append(avatar);
        }
        const bubble = element('div', 'dg-chat-bubble');
        row.append(bubble);
        thread.append(row);
        return { row, bubble };
    }
    function appendUser(message) {
        const { row, bubble } = makeRow('user');
        bubble.textContent = message;
        thread.querySelector('#styleWelcome')?.remove();
        scrollToEnd();
        return row;
    }
    function makeCard(item) {
        const id = Number(item.id);
        if (!Number.isSafeInteger(id) || id <= 0) return null;
        const card = element('a', 'dg-chat-card');
        card.href = '/ClothingItems/Details/' + id;
        const imageUrl = typeof item.imageUrl === 'string' ? item.imageUrl : '';
        // Yalnız yerel kiyafet görselleri. Modelden HTML veya URL render edilmez.
        if (/^\/uploads\/clothing\/[1-9]\d*\/[A-Za-z0-9_-]+\.(jpg|jpeg|png|webp)$/i.test(imageUrl)) {
            const photo = element('img');
            photo.src = imageUrl;
            photo.alt = '';
            photo.loading = 'lazy';
            photo.addEventListener('error', () => photo.replaceWith(element('div', 'dg-chat-no-photo', 'Fotoğraf yok')), { once: true });
            card.append(photo);
        } else card.append(element('div', 'dg-chat-no-photo', 'Fotoğraf yok'));
        card.append(element('strong', '', item.name || 'Kıyafet'));
        card.append(element('small', '', [item.category, item.color].filter(Boolean).join(' · ')));
        return card;
    }
    function appendCards(container, items, label) {
        if (!Array.isArray(items) || !items.length) return;
        if (label) container.append(element('div', 'dg-chat-card-label', label));
        const cards = element('div', 'dg-chat-cards');
        items.forEach(item => {
            const card = makeCard(item);
            if (card) cards.append(card);
        });
        container.append(cards);
    }
    function appendCitedText(container, answer) {
        const p = element('p', 'dg-chat-answer');
        const message = answer.message || 'Yanıt alınamadı.';
        const citations = Array.isArray(answer.citations) ? answer.citations : [];
        const valid = [];
        for (const cite of citations) {
            try {
                const url = new URL(cite.url);
                if (url.protocol === 'https:' && !url.username && !url.password &&
                    Number.isInteger(cite.end) && cite.end >= 0 && cite.end <= message.length)
                    valid.push({ ...cite, url: url.href });
            } catch { /* no invalid external links */ }
        }
        valid.sort((a, b) => a.end - b.end);
        let pos = 0;
        valid.forEach((cite, i) => {
            const end = Math.max(pos, cite.end);
            p.append(document.createTextNode(message.slice(pos, end)));
            const a = element('a', 'dg-chat-cite', '[' + (i + 1) + ']');
            a.href = cite.url; a.title = cite.title || 'Kaynak'; a.target = '_blank'; a.rel = 'noopener noreferrer';
            p.append(a); pos = end;
        });
        p.append(document.createTextNode(message.slice(pos)));
        container.append(p);
        if (valid.length) {
            const sources = element('div', 'dg-chat-sources');
            sources.append(element('strong', '', 'Kaynaklar'));
            valid.forEach((cite, i) => {
                const a = element('a', '', '[' + (i + 1) + '] ' + (cite.title || new URL(cite.url).hostname));
                a.href = cite.url; a.target = '_blank'; a.rel = 'noopener noreferrer';
                sources.append(a);
            });
            container.append(sources);
        }
    }
    function appendSave(container, items) {
        const ids = [...new Set(items.map(item => Number(item.id)).filter(id => Number.isSafeInteger(id) && id > 0))];
        if (ids.length < 2 || ids.length > 30) return;
        const panel = element('div', 'dg-chat-save');
        const nameLabel = element('label', 'dg-chat-save-label', 'Kombin adı');
        const name = element('input', 'form-control');
        name.type = 'text'; name.maxLength = 80; name.value = 'Asistan kombini';
        nameLabel.append(name);
        const btn = element('button', 'btn btn-primary', 'Kombinlerime ekle'); btn.type = 'button';
        const status = element('div', 'dg-chat-save-status'); status.setAttribute('role', 'status');
        panel.append(nameLabel, btn, status); container.append(panel);
        btn.addEventListener('click', async () => {
            if (btn.disabled) return;
            const value = name.value.trim();
            if (value.length < 3 || value.length > 80) { status.textContent = 'Kombin adı 3–80 karakter olmalı.'; return; }
            btn.disabled = true; name.disabled = true; status.textContent = 'Kaydediliyor…';
            try {
                const response = await fetch('/api/styleassistant/save-outfit', {
                    method: 'POST', credentials: 'same-origin',
                    headers: { 'Content-Type': 'application/json', 'RequestVerificationToken': token() },
                    body: JSON.stringify({ name: value, itemIds: ids })
                });
                const result = await response.json();
                if (!response.ok || !Number.isSafeInteger(result.id) || result.id <= 0)
                    throw new Error(result.errors ? Object.values(result.errors).flat().join(' ') : 'Kombin kaydedilemedi.');
                status.replaceChildren(document.createTextNode('Kaydedildi! '));
                const link = element('a', '', 'Kombini aç');
                link.href = '/Outfits/Details/' + result.id; status.append(link);
                btn.textContent = 'Kaydedildi';
            } catch (error) {
                status.textContent = error.message || 'Kombin kaydedilemedi.';
                name.disabled = false; btn.disabled = false;
            }
        });
    }
    function appendAnswer(answer) {
        const { bubble } = makeRow('assistant');
        appendCitedText(bubble, answer);
        const weather = answer.weather;
        if (weather && Number.isFinite(weather.temperatureC)) {
            const info = weather.date && Number.isFinite(weather.minC) && Number.isFinite(weather.maxC)
                ? weather.date + ' tahmini · ' + weather.minC.toFixed(1) + '–' + weather.maxC.toFixed(1) + ' °C'
                : 'Şu an · ' + weather.temperatureC.toFixed(1).replace('.0', '') + ' °C';
            const weatherBox = element('div', 'dg-chat-weather',
                [weather.location, info, weather.condition,
                    Number.isFinite(weather.rainProbability) ? 'Yağış %' + weather.rainProbability : null].filter(Boolean).join(' · '));
            const source = element('a', '', 'Open-Meteo');
            source.href = 'https://open-meteo.com/'; source.target = '_blank'; source.rel = 'noopener noreferrer';
            weatherBox.append(source); bubble.append(weatherBox);
        }
        appendCards(bubble, answer.items, answer.intent === 'catalog' ? 'Gardırop kayıtları' : 'Gardırobundan seçilenler');
        if (['outfit', 'save'].includes(answer.intent) && Array.isArray(answer.items)) appendSave(bubble, answer.items);
        if (Array.isArray(answer.savedOutfits)) {
            answer.savedOutfits.forEach(outfit => {
                if (!Number.isSafeInteger(outfit.id) || outfit.id <= 0) return;
                const box = element('section', 'dg-chat-saved');
                const link = element('a', 'dg-chat-saved-link', outfit.name || 'Kayıtlı kombin');
                link.href = '/Outfits/Details/' + outfit.id;
                box.append(link);
                appendCards(box, outfit.items, null);
                if (!outfit.items?.length) box.append(element('small', '', 'Bu kombinin kıyafetleri silinmiş.'));
                bubble.append(box);
            });
        }
        if (Array.isArray(answer.missingCategories) && answer.missingCategories.length)
            bubble.append(element('div', 'dg-chat-notice', 'Eksik: ' + answer.missingCategories.join(', ')));
        if (Array.isArray(answer.warnings))
            answer.warnings.forEach(warning => bubble.append(element('div', 'dg-chat-notice', warning)));
        const labels = { ai: 'Yapay zekâ', catalog: 'Kişisel gardırop', web: 'Canlı web araştırması', weather: 'Open-Meteo', local: 'Yerel asistan' };
        bubble.append(element('small', 'dg-chat-source', labels[answer.source] || 'Stil asistanı'));
        // Uzun katalog yanıtlarında başı göster; aksi halde ilk parçalar görünmez.
        if (!restoring && (answer.intent === 'catalog' || (answer.savedOutfits?.length || 0) > 1))
            thread.scrollTop = bubble.closest('.dg-chat-row').offsetTop - thread.offsetTop;
        else scrollToEnd();
    }
    function setBusy(value) {
        busy = value;
        send.disabled = value;
        newChat.disabled = value;
        aiButton.disabled = value || !configured;
        form.setAttribute('aria-busy', String(value));
        archive.querySelectorAll('button:not(.btn-close), input').forEach(node => node.disabled = value);
    }
    function guid(value) {
        return typeof value === 'string' && /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(value);
    }
    function setCurrent(id) {
        currentId = guid(id) ? id : null;
        const url = new URL(window.location.href);
        if (currentId) url.searchParams.set('sohbet', currentId);
        else url.searchParams.delete('sohbet');
        window.history.replaceState(null, '', url);
        editForm.hidden = true; confirmDelete.hidden = true;
        renderArchive();
    }
    function dateText(value) {
        const date = new Date(value);
        return Number.isNaN(date.getTime()) ? '' : new Intl.DateTimeFormat('tr-TR', {dateStyle: 'medium'}).format(date);
    }
    function renderArchive() {
        archiveList.replaceChildren();
        const query = archiveSearch.value.trim().toLocaleLowerCase('tr');
        const filtered = conversations.filter(c => c.title.toLocaleLowerCase('tr').includes(query));
        if (archiveLoaded) {
            archiveStatus.textContent = !conversations.length ? 'Henüz kayıtlı sohbet yok.' :
                !filtered.length ? 'Aramana uygun sohbet bulunamadı.' : '';
            archiveStatus.hidden = !archiveStatus.textContent;
        }
        for (const conversation of filtered) {
            const button = element('button', 'dg-archive-item' + (currentId === conversation.id ? ' active' : ''));
            button.type = 'button'; button.disabled = busy;
            if (currentId === conversation.id) button.setAttribute('aria-current', 'true');
            button.append(element('strong', '', conversation.title), element('small', '', dateText(conversation.updatedAt)));
            button.addEventListener('click', () => openConversation(conversation.id));
            archiveList.append(button);
        }
        archiveTools.hidden = !currentId || !conversations.some(c => c.id === currentId);
    }
    async function archiveRequest(path = '', options = {}) {
        const method = options.method || 'GET';
        const headers = { 'Accept': 'application/json' };
        if (method !== 'GET') {
            headers['RequestVerificationToken'] = token() || '';
            if (options.data !== undefined) headers['Content-Type'] = 'application/json';
        }
        const response = await fetch(archiveUrl + path, {
            method, credentials: 'same-origin', cache: 'no-store', headers,
            body: options.data === undefined ? undefined : JSON.stringify(options.data),
            signal: options.signal
        });
        if (!response.ok) {
            let detail = response.status === 401 ? 'Oturumun sona erdi. Tekrar giriş yap.' :
                response.status === 404 ? 'Sohbet bulunamadı.' :
                response.status === 429 ? 'Çok fazla mesaj gönderdin. Bir dakika sonra tekrar dene.' :
                'İşlem tamamlanamadı. Tekrar dene.';
            try {
                const problem = await response.json();
                if (problem.message) detail = problem.message;
                else if (problem.errors) detail = Object.values(problem.errors).flat().join(' ');
            } catch { /* HTML veya düz metin hatası */ }
            throw new Error(detail);
        }
        return response.status === 204 ? null : response.json();
    }
    async function refreshArchive() {
        try {
            const items = await archiveRequest();
            conversations = Array.isArray(items) ? items.filter(c => guid(c.id) && typeof c.title === 'string') : [];
            archiveLoaded = true;
            renderArchive();
        } catch (err) {
            archiveLoaded = false;
            archiveStatus.hidden = false;
            archiveStatus.textContent = err.message;
        }
    }
    function closeArchive() {
        if (window.bootstrap && window.innerWidth < 992)
            bootstrap.Offcanvas.getInstance(archive)?.hide();
    }
    function resetThread() {
        thread.replaceChildren(welcome.cloneNode(true));
        input.value = ''; resizeInput(); setError('');
        aiAllowed = false; toggleConsent(false); setMode();
    }
    async function openConversation(id) {
        if (busy || !guid(id)) return;
        setBusy(true);
        try {
            const saved = await archiveRequest('/' + id);
            if (!Array.isArray(saved.exchanges)) throw new Error('Sohbet yüklenemedi.');
            resetThread();
            setCurrent(id);
            restoring = true;
            for (const exchange of saved.exchanges) {
                appendUser(exchange.message);
                appendAnswer(exchange.answer);
            }
            restoring = false;
            scrollToEnd(); closeArchive();
        } catch (err) {
            restoring = false;
            setError(err.message);
        } finally { setBusy(false); }
    }
    function rememberSummary(summary) {
        if (!guid(summary?.id) || typeof summary.title !== 'string') throw new Error('Sohbet arşivlenemedi.');
        conversations = [summary, ...conversations.filter(c => c.id !== summary.id)]
            .sort((a,b) => new Date(b.updatedAt) - new Date(a.updatedAt));
        archiveLoaded = true;
        setCurrent(summary.id);
    }
    function startNew() {
        if (busy) return;
        setCurrent(null); resetThread(); closeArchive();
        input.focus({preventScroll:true});
    }
    archiveSearch.addEventListener('input', renderArchive);
    document.getElementById('styleArchiveRename').addEventListener('click', () => {
        const record = conversations.find(c => c.id === currentId);
        if (!record || busy) return;
        confirmDelete.hidden = true; editForm.hidden = false;
        titleInput.value = record.title; titleInput.focus(); titleInput.select();
    });
    document.getElementById('styleArchiveEditCancel').addEventListener('click', () => editForm.hidden = true);
    editForm.addEventListener('submit', async event => {
        event.preventDefault();
        if (!currentId || busy) return;
        const title = titleInput.value.trim();
        if (!title) return;
        setBusy(true);
        try { rememberSummary(await archiveRequest('/' + currentId, { method:'PUT', data:{title} })); }
        catch (err) { archiveStatus.hidden = false; archiveStatus.textContent = err.message; }
        finally { setBusy(false); }
    });
    document.getElementById('styleArchiveDelete').addEventListener('click', () => {
        if (!currentId || busy) return;
        editForm.hidden = true; confirmDelete.hidden = false;
    });
    document.getElementById('styleArchiveDeleteCancel').addEventListener('click', () => confirmDelete.hidden = true);
    document.getElementById('styleArchiveDeleteConfirm').addEventListener('click', async () => {
        const id = currentId;
        if (!id || busy) return;
        setBusy(true);
        try {
            await archiveRequest('/' + id, { method:'DELETE' });
            conversations = conversations.filter(c => c.id !== id);
            setCurrent(null); resetThread();
        } catch (err) { archiveStatus.hidden = false; archiveStatus.textContent = err.message; }
        finally { setBusy(false); }
    });
    thread.addEventListener('click', event => {
        const prompt = event.target.closest('[data-style-prompt]');
        if (prompt && !busy) { input.value = prompt.dataset.stylePrompt; resizeInput(); input.focus(); }
    });

    aiButton.addEventListener('click', () => {
        if (!configured || busy) return;
        if (aiAllowed) { aiAllowed = false; toggleConsent(false); setMode(); }
        else toggleConsent(consent.hidden);
    });
    document.getElementById('styleAiAccept').addEventListener('click', () => {
        aiAllowed = true;
        toggleConsent(false);
        setMode();
        input.focus();
    });
    document.getElementById('styleAiCancel').addEventListener('click', () => toggleConsent(false));
    newChat.addEventListener('click', startNew);
    input.addEventListener('input', resizeInput);
    input.addEventListener('keydown', event => {
        if (event.key === 'Enter' && !event.shiftKey && !event.isComposing) {
            event.preventDefault();
            if (!busy) form.requestSubmit();
        }
    });

    form.addEventListener('submit', async event => {
        // JS yoksa MVC'nin tek mesajlık yerel formu hâlâ çalışır.
        event.preventDefault();
        if (busy) return;
        const message = input.value.trim();
        if (!message) { setError('Önce mesajını yaz.'); input.focus(); return; }
        if (message.length > 1000) { setError('Mesaj en fazla 1000 karakter olabilir.'); return; }
        if (!token()) { setError('Sayfayı yenileyip tekrar dene.'); return; }
        setError('');
        toggleConsent(false);
        setBusy(true);
        input.value = '';
        resizeInput();
        const userRow = appendUser(message);
        const pending = makeRow('assistant');
        pending.bubble.append(element('span', 'dg-chat-typing', 'Yanıt hazırlanıyor…'));
        scrollToEnd();
        const controller = new AbortController();
        const timer = window.setTimeout(() => controller.abort(), 65000);
        try {
            const result = await archiveRequest(currentId ? '/' + currentId + '/messages' : '', {
                method: 'POST',
                data: { message, allowExternalAi: aiAllowed },
                signal: controller.signal
            });
            const answer = result.answer;
            if (typeof answer?.message !== 'string') throw new Error('Geçersiz yanıt. Tekrar dene.');
            rememberSummary(result.conversation);
            pending.row.remove();
            appendAnswer(answer);
        } catch (err) {
            pending.row.remove();
            userRow.remove();
            if (!thread.childElementCount) thread.append(welcome.cloneNode(true));
            input.value = input.value ? input.value + '\n' + message : message;
            resizeInput();
            setError(err.name === 'AbortError' ? 'Yanıt zaman aşımına uğradı. Biraz sonra tekrar dene.' : err.message);
        } finally {
            window.clearTimeout(timer);
            setBusy(false);
            input.focus({ preventScroll: true });
        }
    });
    setMode();
    resizeInput();
    scrollToEnd();
    (async () => {
        const requested = new URL(window.location.href).searchParams.get('sohbet');
        setBusy(true);
        await refreshArchive();
        setBusy(false);
        if (guid(requested)) await openConversation(requested);
    })();
})();
