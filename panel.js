(function () {
    var keyInput = document.getElementById('key');
    var statusSel = document.getElementById('status');
    var list = document.getElementById('list');
    var msg = document.getElementById('msg');

    try { keyInput.value = sessionStorage.getItem('adminKey') || ''; } catch (e) {}

    function api(path, method, body) {
        return fetch(path, {
            method: method || 'GET',
            headers: { 'x-admin-key': keyInput.value, 'Content-Type': 'application/json' },
            body: body ? JSON.stringify(body) : undefined
        }).then(function (r) {
            return r.json().then(function (d) {
                if (!r.ok) throw new Error(d.error || ('Ошибка ' + r.status));
                return d;
            });
        });
    }

    function el(tag, cls, text) {
        var e = document.createElement(tag);
        if (cls) e.className = cls;
        if (text !== undefined) e.textContent = text;
        return e;
    }

    function fmtPhone(p) {
        var d = String(p || '').replace(/\D/g, '');
        if (d.length === 11) {
            return '+7 ' + d.slice(1, 4) + ' ' + d.slice(4, 7) + '-' + d.slice(7, 9) + '-' + d.slice(9);
        }
        return p;
    }

    function render(rows) {
        list.textContent = '';
        if (!rows.length) {
            list.appendChild(el('div', 'muted', 'Заявок нет'));
            return;
        }
        rows.forEach(function (w) {
            var card = el('div', 'card');

            var top = el('div', 'row');
            top.appendChild(el('div', 'amount', Number(w.amount).toFixed(2) + ' ₽'));
            top.appendChild(el('div', 'muted', '#' + w.id + ' · ' + new Date(w.created_at).toLocaleString('ru-RU')));
            card.appendChild(top);

            card.appendChild(el('div', 'phone', fmtPhone(w.wallet)));
            card.appendChild(el('div', 'muted', 'Банк: ' + (w.bank || '—') + ' · Пользователь: ' + w.username));
            if (w.admin_note) card.appendChild(el('div', 'muted', 'Заметка: ' + w.admin_note));

            if (w.status === 'pending') {
                var actions = el('div', 'actions');

                var copy = el('button', 'ghost', 'Копировать номер');
                copy.onclick = function () {
                    var digits = String(w.wallet);
                    if (navigator.clipboard) navigator.clipboard.writeText(digits);
                };
                actions.appendChild(copy);

                var ok = el('button', '', 'Выплачено');
                ok.onclick = function () {
                    if (!confirm('Подтверждаешь, что ' + Number(w.amount).toFixed(2) + ' ₽ отправлено по СБП?')) return;
                    api('/admin/withdrawals/' + w.id + '/approve', 'POST', {}).then(load).catch(show);
                };
                actions.appendChild(ok);

                var no = el('button', 'bad', 'Отклонить');
                no.onclick = function () {
                    var reason = prompt('Причина отказа (увидит пользователь):', 'Проверьте реквизиты');
                    if (reason === null) return;
                    api('/admin/withdrawals/' + w.id + '/reject', 'POST', { note: reason }).then(load).catch(show);
                };
                actions.appendChild(no);

                card.appendChild(actions);
            }
            list.appendChild(card);
        });
    }

    function show(err) { msg.textContent = err.message || String(err); }

    function load() {
        msg.textContent = '';
        try { sessionStorage.setItem('adminKey', keyInput.value); } catch (e) {}
        api('/admin/withdrawals?status=' + encodeURIComponent(statusSel.value)).then(render).catch(show);
    }

    document.getElementById('load').onclick = load;
    statusSel.onchange = load;
    if (keyInput.value) load();
})();
