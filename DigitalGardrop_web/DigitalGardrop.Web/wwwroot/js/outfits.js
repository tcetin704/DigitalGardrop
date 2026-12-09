(() => {
    'use strict';
    const catalog = document.getElementById('outfitChoices');
    const select = document.getElementById('outfitCategory');
    const preview = document.getElementById('outfitPreview');
    const counter = document.getElementById('outfitSelectionCount');
    const empty = document.getElementById('outfitNoMatches');
    if (!catalog || !select || !preview || !counter || !empty) return;
    const columns = Array.from(catalog.querySelectorAll('.outfit-choice-column'));
    const checks = Array.from(catalog.querySelectorAll('.outfit-piece-check'));
    function filter() {
        let visible = 0;
        for (const col of columns) {
            col.hidden = Boolean(select.value && col.dataset.category !== select.value);
            if (!col.hidden) visible++;
        }
        empty.hidden = visible !== 0;
    }
    function render() {
        preview.replaceChildren();
        const chosen = checks.filter(x => x.checked);
        counter.textContent = `${chosen.length} parça seçildi (2–30).`;
        for (const check of chosen) {
            const label = check.closest('label');
            if (!label) continue;
            const name = label.querySelector('.outfit-piece-name')?.textContent ?? '';
            const image = label.querySelector('img');
            const tile = document.createElement('div');
            if (image) {
                const thumb = image.cloneNode();
                thumb.alt = '';
                tile.append(thumb);
            }
            const caption = document.createElement('span');
            caption.textContent = name;
            tile.append(caption);
            preview.append(tile);
        }
    }
    select.addEventListener('change', filter);
    catalog.addEventListener('change', render);
    filter();
    render();
})();
