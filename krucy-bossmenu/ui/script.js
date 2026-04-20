let currentSociety = null;
let societyData = null;
let allSocieties = {};
let ranks = {};
let currentBonusIdentifier = null;
let currentBonusName = '';
let locale = {};
let sections = {};
let emergencyCodes = [];
let currentEmergencyCode = 'zielony';
let pendingFireIdentifier = null;
let pendingFireName = '';
let pendingEmergencyCode = null;
let watchingPlayer = null;
let bodycamUpdateInterval = null;

function sendNUIRequest(endpoint, data = {}) {
    return fetch(`https://${GetParentResourceName()}/${endpoint}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify(data)
    }).then(resp => resp.json()).catch(err => {
        console.error('[BossMenu] Fetch error:', err);
        return {};
    });
}

function showNotification(message, isError = false) {
    const notif = document.getElementById('notification');
    if (!notif) return;
    notif.textContent = message;
    notif.className = 'notification' + (isError ? ' error' : '');
    notif.style.display = 'block';
    setTimeout(() => {
        if (notif) notif.style.display = 'none';
    }, 3000);
}

window.addEventListener('message', function(event) {
    const data = event.data;
    if (data.type === 'openBossMenu') {
        currentSociety = data.society;
        societyData = data.societyData;
        allSocieties = data.societies || {};
        locale = data.locale || {};
        sections = data.sections || {};
        emergencyCodes = data.emergencyCodes || [];
        currentEmergencyCode = data.currentEmergencyCode || 'zielony';
        
        document.getElementById('menu-title').textContent = (locale.boss_menu_title || 'BOSS MENU - %s').replace('%s', societyData.label || currentSociety);
        document.getElementById('boss-menu').style.display = 'block';
        
        buildMainMenu();
        updateMoney();
        showSection('main');
    } else if (data.type === 'closeMenu') {
        document.getElementById('boss-menu').style.display = 'none';
    } else if (data.type === 'openBodycamUI') {
        document.getElementById('bodycam-player-name-ui').textContent = data.playerName;
        document.getElementById('bodycam-watching-ui').style.display = 'block';
    } else if (data.type === 'closeBodycamUI') {
        document.getElementById('bodycam-watching-ui').style.display = 'none';
    } else if (data.type === 'updateBodycamStats') {
        document.getElementById('bodycam-health').textContent = data.stats.health + '%';
        document.getElementById('bodycam-armor').textContent = data.stats.armor + '%';
        document.getElementById('bodycam-weapon').textContent = data.stats.weapon;
        document.getElementById('bodycam-location').textContent = data.stats.zone || data.stats.street;
    }
});

function buildMainMenu() {
    const grid = document.getElementById('menu-grid');
    grid.innerHTML = '';
    
    const menuItems = [
        { id: 'employees', icon: 'fa-users', label: locale.employees || 'Pracownicy', section: 'employees' },
        { id: 'ranks', icon: 'fa-chart-line', label: locale.ranks || 'Stopnie', section: 'ranks' },
        { id: 'money', icon: 'fa-coins', label: locale.money || 'Finanse', section: 'money' },
        { id: 'logs', icon: 'fa-history', label: locale.logs || 'Historia', section: 'logs' },
        { id: 'transfer', icon: 'fa-exchange-alt', label: locale.transfer || 'Przelew', section: 'transfer' },
        { id: 'emergency', icon: 'fa-exclamation-triangle', label: locale.emergency || 'Kod Zagrożenia', section: 'emergency' },
        { id: 'bodycam', icon: 'fa-video', label: locale.bodycam || 'Bodycam', section: 'bodycam' }
    ];
    
    menuItems.forEach(item => {
        if (sections[item.section] !== false) {
            const div = document.createElement('div');
            div.className = 'menu-item';
            div.setAttribute('onclick', `showSection('${item.section}')`);
            div.innerHTML = `
                <i class="fas ${item.icon}"></i>
                <span>${item.label}</span>
            `;
            grid.appendChild(div);
        }
    });
}

function updateMoney() {
    sendNUIRequest('getSocietyMoney', {}).then(money => {
        document.getElementById('society-money').textContent = '$' + (money || 0).toLocaleString();
    });
}

function showSection(section) {
    document.querySelectorAll('.menu-section').forEach(s => s.style.display = 'none');
    document.getElementById(`${section}-section`).style.display = 'block';
    hideAllModals();
    
    if (section === 'employees') loadEmployees();
    if (section === 'ranks') loadRanks();
    if (section === 'logs') loadLogs();
    if (section === 'transfer') loadSocieties();
    if (section === 'emergency') loadEmergencySection();
    if (section === 'bodycam') loadBodycams();
}

function hideAllModals() {
    hideBonusPanel();
    hideConfirmFirePanel();
    hideConfirmEmergencyPanel();
}

function loadBodycams() {
    sendNUIRequest('getActiveBodycams', {}).then(bodycams => {
        const container = document.getElementById('bodycam-list');
        container.innerHTML = '';
        
        if (!bodycams || bodycams.length === 0) {
            container.innerHTML = `<div class="bodycam-empty">${locale.bodycam_no_active || 'Brak aktywnych transmisji'}</div>`;
            return;
        }
        
        bodycams.forEach(cam => {
            const card = document.createElement('div');
            card.className = 'bodycam-card';
            
            const duration = Math.floor((Date.now() / 1000) - (cam.startedAt || Date.now() / 1000));
            const minutes = Math.floor(duration / 60);
            const seconds = duration % 60;
            
            let healthPercent = 0;
            if (cam.health && cam.maxHealth) {
                healthPercent = Math.floor((cam.health / cam.maxHealth) * 100);
            }
            
            card.innerHTML = `
                <div class="bodycam-info">
                    <div class="bodycam-player">
                        <i class="fas fa-user"></i>
                        <span>${cam.name}</span>
                        <span class="bodycam-status ${cam.online ? 'online' : 'offline'}">?</span>
                    </div>
                    <div class="bodycam-details">
                        <div><i class="fas fa-clock"></i> ${minutes}:${seconds.toString().padStart(2, '0')}</div>
                        ${cam.street ? `<div><i class="fas fa-map-marker-alt"></i> ${cam.street}</div>` : ''}
                        ${healthPercent > 0 ? `<div><i class="fas fa-heart"></i> ${healthPercent}%</div>` : ''}
                        ${cam.armor !== undefined ? `<div><i class="fas fa-shield-alt"></i> ${cam.armor}%</div>` : ''}
                    </div>
                </div>
                <div class="bodycam-actions">
                    ${cam.online ? `
                        <button class="action-btn" onclick="startWatching(${cam.source}, '${cam.name.replace(/'/g, "\\'")}')">
                            <i class="fas fa-play"></i> ${locale.bodycam_start_watching || 'Podglądaj'}
                        </button>
                    ` : `
                        <button class="action-btn" disabled>
                            <i class="fas fa-ban"></i> Offline
                        </button>
                    `}
                </div>
            `;
            container.appendChild(card);
        });
    });
}

function refreshBodycams() {
    loadBodycams();
}

function startWatching(targetId, playerName) {
    sendNUIRequest('startWatchingBodycam', { targetId: targetId }).then(() => {
        watchingPlayer = targetId;
        document.getElementById('watching-player-name').textContent = playerName;
        document.getElementById('watching-panel').style.display = 'block';
        document.getElementById('boss-menu').style.display = 'none';
        
        if (bodycamUpdateInterval) clearInterval(bodycamUpdateInterval);
        bodycamUpdateInterval = setInterval(() => {
            updateWatchingStats();
        }, 1000);
    });
}

function stopWatching() {
    if (watchingPlayer) {
        sendNUIRequest('stopWatchingBodycam', {}).then(() => {
            watchingPlayer = null;
            document.getElementById('watching-panel').style.display = 'none';
            
            if (bodycamUpdateInterval) {
                clearInterval(bodycamUpdateInterval);
                bodycamUpdateInterval = null;
            }
        });
    }
}

function stopBodycamWatching() {
    sendNUIRequest('stopBodycamWatching', {}).then(() => {
        watchingPlayer = null;
        document.getElementById('watching-panel').style.display = 'none';
        document.getElementById('bodycam-watching-ui').style.display = 'none';
        
        if (bodycamUpdateInterval) {
            clearInterval(bodycamUpdateInterval);
            bodycamUpdateInterval = null;
        }
    });
}

function updateWatchingStats() {
    if (!watchingPlayer) return;
    
    sendNUIRequest('getActiveBodycams', {}).then(bodycams => {
        const cam = bodycams.find(c => c.source === watchingPlayer);
        if (cam) {
            const statsDiv = document.getElementById('watching-stats');
            
            let healthPercent = 0;
            if (cam.health && cam.maxHealth) {
                healthPercent = Math.floor((cam.health / cam.maxHealth) * 100);
            }
            
            statsDiv.innerHTML = `
                <div class="stat-item">
                    <i class="fas fa-heart" style="color: #f44336;"></i>
                    <span>${healthPercent}%</span>
                </div>
                <div class="stat-item">
                    <i class="fas fa-shield-alt" style="color: #2196F3;"></i>
                    <span>${cam.armor || 0}%</span>
                </div>
                <div class="stat-item">
                    <i class="fas fa-map-marker-alt" style="color: #4CAF50;"></i>
                    <span>${cam.street || 'Nieznana'}</span>
                </div>
            `;
        } else {
            stopWatching();
        }
    });
}

function loadEmergencySection() {
    const container = document.getElementById('emergency-buttons-container');
    const display = document.getElementById('current-emergency-display');
    
    const currentCodeData = emergencyCodes.find(c => c.code === currentEmergencyCode) || emergencyCodes[0];
    
    display.textContent = currentCodeData.label;
    display.style.backgroundColor = currentCodeData.color;
    display.style.color = 'white';
    
    container.innerHTML = '';
    
    emergencyCodes.forEach(codeData => {
        const btn = document.createElement('button');
        btn.className = 'emergency-btn';
        btn.style.backgroundColor = codeData.color;
        btn.style.color = 'white';
        btn.innerHTML = `
            <strong>${codeData.label}</strong>
            <small>${codeData.description}</small>
        `;
        btn.onclick = () => showConfirmEmergencyPanel(codeData.code);
        
        if (codeData.code === currentEmergencyCode) {
            btn.style.opacity = '0.6';
            btn.disabled = true;
        }
        
        container.appendChild(btn);
    });
}

function showConfirmEmergencyPanel(code) {
    pendingEmergencyCode = code;
    const newCodeData = emergencyCodes.find(c => c.code === code);
    const oldCodeData = emergencyCodes.find(c => c.code === currentEmergencyCode);
    
    const message = document.getElementById('confirm-emergency-message');
    message.textContent = `Czy na pewno chcesz zmieniń kod zagrożenia z ${oldCodeData.label} na ${newCodeData.label}?`;
    
    document.getElementById('confirm-emergency-panel').style.display = 'flex';
}

function hideConfirmEmergencyPanel() {
    document.getElementById('confirm-emergency-panel').style.display = 'none';
    pendingEmergencyCode = null;
}

function confirmEmergencyChange() {
    if (pendingEmergencyCode) {
        sendNUIRequest('changeEmergencyCode', { code: pendingEmergencyCode }).then(response => {
            if (response.success) {
                currentEmergencyCode = pendingEmergencyCode;
                loadEmergencySection();
                showNotification(locale.emergency_updated.replace('%s', pendingEmergencyCode) || `Kod zagrożenia zmieniony na ${pendingEmergencyCode}`);
            }
            hideConfirmEmergencyPanel();
        });
    }
}

function loadEmployees() {
    sendNUIRequest('getEmployees', {}).then(employees => {
        const container = document.getElementById('employees-list');
        container.innerHTML = '';
        
        if (!employees || employees.length === 0) {
            container.innerHTML = `<div class="employee-item" style="justify-content:center;color:#666;padding:20px;">${locale.no_employees || 'Brak pracowników'}</div>`;
            return;
        }
        
        employees.forEach(emp => {
            const item = document.createElement('div');
            item.className = 'employee-item';
            
            let ssn = emp.ssn || 'Brak';
            
            item.innerHTML = `
                <div class="employee-left">
                    <div class="employee-status ${emp.online ? 'status-online' : 'status-offline'}"></div>
                    <div class="employee-info">
                        <h4>${emp.name} ${!emp.online ? `<span style="color:#666;font-size:11px;">(${locale.offline || 'offline'})</span>` : ''}</h4>
                        <p>${emp.gradeLabel || 'Brak'} (${locale.level || 'Poziom'} ${emp.grade || 0}) | <span style="color:#888;">${locale.ssn_label || 'SSN:'} ${ssn}</span></p>
                    </div>
                </div>
                <div class="employee-actions">
                    <button onclick="changeGrade('${emp.identifier}', 1)" title="Awansuj">✅</button>
                    <button onclick="changeGrade('${emp.identifier}', -1)" title="Degraduj">❌</button>
                    <button onclick="showBonusPanel('${emp.identifier}', '${emp.name.replace(/'/g, "\\'")}')" title="Premia">💸</button>
                    <button class="danger-btn" onclick="showConfirmFirePanel('${emp.identifier}', '${emp.name.replace(/'/g, "\\'")}')" title="Zwolnij">❌</button>
                </div>
            `;
            container.appendChild(item);
        });
    });
    
    sendNUIRequest('getRanks', {}).then(loadedRanks => {
        ranks = loadedRanks || {};
        const select = document.getElementById('hire-grade-select');
        select.innerHTML = '';
        
        const sortedGrades = Object.entries(ranks).sort((a, b) => parseInt(a[0]) - parseInt(b[0]));
        
        for (const [grade, data] of sortedGrades) {
            const option = document.createElement('option');
            option.value = grade;
            option.textContent = `${data.label || 'Stopień ' + grade} (${locale.level || 'Poziom'} ${grade})`;
            select.appendChild(option);
        }
    });
}

function showBonusPanel(identifier, name) {
    currentBonusIdentifier = identifier;
    currentBonusName = name;
    
    document.getElementById('bonus-employee-name').textContent = name;
    document.getElementById('bonus-panel').style.display = 'flex';
    document.getElementById('bonus-amount').value = '';
    document.getElementById('bonus-amount').focus();
}

function hideBonusPanel() {
    document.getElementById('bonus-panel').style.display = 'none';
    document.getElementById('bonus-amount').value = '';
    currentBonusIdentifier = null;
    currentBonusName = '';
}

function giveBonus() {
    const amount = parseInt(document.getElementById('bonus-amount').value);
    
    if (!amount || amount <= 0) {
        showNotification(locale.invalid_amount_error || 'Podaj prawidłową kwote!', true);
        return;
    }
    
    if (!currentBonusIdentifier) {
        showNotification('Błąd: nie wybrano pracownika!', true);
        return;
    }
    
    sendNUIRequest('giveBonus', { identifier: currentBonusIdentifier, amount: amount }).then(() => {
        showNotification((locale.bonus_given || 'Wypłacono $%s premii dla %s!').replace('%s', amount).replace('%s', currentBonusName));
        updateMoney();
        hideBonusPanel();
    });
}

function showConfirmFirePanel(identifier, name) {
    pendingFireIdentifier = identifier;
    pendingFireName = name;
    
    const message = document.getElementById('confirm-fire-message');
    message.textContent = (locale.confirm_fire || 'Czy na pewno chcesz zwolnić %s?').replace('%s', name);
    
    document.getElementById('confirm-fire-panel').style.display = 'flex';
}

function hideConfirmFirePanel() {
    document.getElementById('confirm-fire-panel').style.display = 'none';
    pendingFireIdentifier = null;
    pendingFireName = '';
}

function confirmFireEmployee() {
    if (pendingFireIdentifier) {
        sendNUIRequest('fireEmployee', { identifier: pendingFireIdentifier }).then(() => {
            showNotification(locale.employee_fired || 'Zwolniono pracownika');
            loadEmployees();
            hideConfirmFirePanel();
        });
    }
}

function hireBySSN() {
    const ssn = document.getElementById('hire-ssn').value.trim();
    const grade = parseInt(document.getElementById('hire-grade-select').value);
    
    if (!ssn) {
        showNotification(locale.enter_ssn || 'Wpisz SSN gracza!', true);
        return;
    }
    
    sendNUIRequest('hireBySSN', { ssn, grade }).then(response => {
        if (response.success) {
            showNotification(response.message || (locale.employee_hired || 'Zatrudniono gracza!'));
            document.getElementById('hire-ssn').value = '';
            loadEmployees();
        } else {
            showNotification(response.message || (locale.employee_not_found || 'Nie znaleziono gracza!'), true);
        }
    });
}

function changeGrade(identifier, change) {
    sendNUIRequest('changeGrade', { identifier, change }).then(() => loadEmployees());
}

function loadRanks() {
    sendNUIRequest('getRanks', {}).then(loadedRanks => {
        ranks = loadedRanks || {};
        const container = document.getElementById('ranks-list');
        container.innerHTML = '';
        
        const sortedGrades = Object.entries(ranks).sort((a, b) => parseInt(a[0]) - parseInt(b[0]));
        
        for (const [grade, data] of sortedGrades) {
            const card = document.createElement('div');
            card.className = 'rank-card';
            card.innerHTML = `
                <div class="rank-header">
                    <span class="rank-grade">#${grade}</span>
                    <span class="rank-badge">${locale.level || 'Poziom'} ${grade}</span>
                </div>
                <div class="rank-inputs">
                    <div class="rank-input-group">
                        <label>${locale.rank_name || 'Nazwa stopnia'}</label>
                        <input type="text" id="rank-label-${grade}" value="${data.label || ''}" placeholder="${locale.rank_name || 'Nazwa stopnia'}">
                    </div>
                    <div class="rank-input-group">
                        <label>${locale.rank_salary || 'Pensja ($)'}</label>
                        <input type="number" id="rank-salary-${grade}" value="${data.salary || 0}" placeholder="500">
                    </div>
                </div>
                <button class="action-btn" onclick="saveRank(${grade})">
                    <i class="fas fa-save"></i> ${locale.save_rank || 'Zapisz zmiany'}
                </button>
            `;
            container.appendChild(card);
        }
    });
}

function saveRank(grade) {
    const label = document.getElementById(`rank-label-${grade}`).value;
    const salary = parseInt(document.getElementById(`rank-salary-${grade}`).value);
    sendNUIRequest('saveRank', { grade: parseInt(grade), label, salary })
        .then(() => showNotification(locale.rank_saved || 'Stopień zapisany!'));
}

function depositMoney() {
    const amount = parseInt(document.getElementById('deposit-amount').value);
    const reason = document.getElementById('deposit-reason').value;
    
    if (amount > 0) {
        sendNUIRequest('moneyOperation', { action: 'deposit', amount, reason }).then(() => {
            updateMoney();
            document.getElementById('deposit-amount').value = '';
            document.getElementById('deposit-reason').value = '';
            showNotification((locale.deposit_success || 'Wpłacono $%s').replace('%s', amount));
        });
    } else {
        showNotification(locale.invalid_amount_error || 'Podaj kwote!', true);
    }
}

function withdrawMoney() {
    const amount = parseInt(document.getElementById('withdraw-amount').value);
    const reason = document.getElementById('withdraw-reason').value;
    
    if (amount > 0) {
        sendNUIRequest('moneyOperation', { action: 'withdraw', amount, reason }).then(() => {
            updateMoney();
            document.getElementById('withdraw-amount').value = '';
            document.getElementById('withdraw-reason').value = '';
            showNotification((locale.withdraw_success || 'Wypłacono $%s').replace('%s', amount));
        });
    } else {
        showNotification(locale.invalid_amount_error || 'Podaj kwote!', true);
    }
}

function loadLogs() {
    sendNUIRequest('getLogs', {}).then(logs => {
        const tbody = document.getElementById('logs-body');
        tbody.innerHTML = '';
        
        if (!logs || logs.length === 0) {
            tbody.innerHTML = `<tr><td colspan="5" style="text-align:center;padding:40px;color:#666;">${locale.no_logs || 'Brak transakcji'}</td></tr>`;
            return;
        }
        
        logs.forEach(log => {
            tbody.innerHTML += `<tr>
                <td>${new Date(log.date).toLocaleString()}</td>
                <td>${log.player_name}</td>
                <td>${log.action}</td>
                <td>$${(log.amount || 0).toLocaleString()}</td>
                <td>${log.reason || '-'}</td>
            </tr>`;
        });
    });
}

function loadSocieties() {
    const select = document.getElementById('target-society');
    select.innerHTML = `<option value="">${locale.select_society || 'Wybierz firme...'}</option>`;
    
    for (const [name, data] of Object.entries(allSocieties)) {
        if (name !== currentSociety) {
            select.innerHTML += `<option value="${name}">${data.label}</option>`;
        }
    }
}

function sendTransfer() {
    const target = document.getElementById('target-society').value;
    const amount = parseInt(document.getElementById('transfer-amount').value);
    const reason = document.getElementById('transfer-reason').value;
    
    if (!target || amount <= 0) {
        showNotification(locale.select_society_error || 'Wybierz firme i podaj kwote!', true);
        return;
    }
    
    sendNUIRequest('transferToSociety', { targetSociety: target, amount, reason }).then(() => {
        updateMoney();
        document.getElementById('transfer-amount').value = '';
        document.getElementById('transfer-reason').value = '';
        showSection('main');
        showNotification(locale.transfer_success || 'Przelew wykonany!');
    });
}

function closeMenu() {
    sendNUIRequest('closeMenu', {}).then(() => {
        document.getElementById('boss-menu').style.display = 'none';
    });
}

document.addEventListener('keydown', function(e) {
    if (e.key === 'Escape') {
        hideAllModals();
    }
});