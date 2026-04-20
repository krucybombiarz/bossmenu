ESX = exports['es_extended']:getSharedObject()


local EmergencyCodes = {}
local playerCooldowns = {}
local COOLDOWN_TIME = 1000

Citizen.CreateThread(function()
    Wait(1000)
    MySQL.Async.fetchAll('SELECT * FROM boss_emergency_codes', {}, function(result)
        for _, row in ipairs(result) do
            EmergencyCodes[row.job_name] = row.current_code
        end
    end)
end)

local function IsPlayerBoss(xPlayer, society)
    if not xPlayer or not society then return false end
    if xPlayer.job.name ~= society then return false end
    
    local ranks = MySQL.Sync.fetchAll('SELECT grade FROM job_grades WHERE job_name = @job', {
        ['@job'] = society
    })
    
    local maxGrade = 0
    for _, rank in ipairs(ranks) do
        if rank.grade > maxGrade then
            maxGrade = rank.grade
        end
    end
    
    return xPlayer.job.grade == maxGrade
end

local function CheckCooldown(source)
    local identifier = GetPlayerIdentifierByType(source, 'license')
    if not identifier then
        identifier = GetPlayerIdentifierByType(source, 'steam')
    end
    
    if not identifier then return true end
    
    local currentTime = GetGameTimer()
    local lastAction = playerCooldowns[identifier] or 0
    
    if currentTime - lastAction < COOLDOWN_TIME then
        return false
    end
    
    playerCooldowns[identifier] = currentTime
    return true
end

local function ValidateAmount(amount)
    amount = tonumber(amount)
    if not amount then return false end
    if amount <= 0 then return false end
    if amount > 100000000 then return false end
    if math.floor(amount) ~= amount then return false end
    return true
end

local function ValidateSSN(ssn)
    if not ssn or type(ssn) ~= 'string' then return false end
    ssn = ssn:gsub('%s+', '')
    if #ssn < 1 or #ssn > 50 then return false end
    if ssn:match("[%'%;%\"%\\]") then return false end
    return true
end

ESX.RegisterServerCallback('bossmenu:getRanks', function(source, cb, society)
    local xPlayer = ESX.GetPlayerFromId(source)
    
    if not xPlayer then
        cb({})
        return
    end
    
    if xPlayer.job.name ~= society then
        cb({})
        return
    end
    
    MySQL.Async.fetchAll('SELECT grade, label, salary FROM job_grades WHERE job_name = @job ORDER BY grade ASC', {
        ['@job'] = society
    }, function(result)
        local ranks = {}
        if result then
            for _, row in ipairs(result) do
                ranks[row.grade] = {
                    label = row.label,
                    salary = row.salary or 0
                }
            end
        end
        cb(ranks)
    end)
end)

ESX.RegisterServerCallback('bossmenu:getEmployees', function(source, cb, society)
    local xPlayer = ESX.GetPlayerFromId(source)
    
    if not xPlayer then
        cb({})
        return
    end
    
    if not IsPlayerBoss(xPlayer, society) then
        cb({})
        return
    end
    
    local employees = {}
    local xPlayers = ESX.GetExtendedPlayers()
    
    for _, xPlayerLoop in pairs(xPlayers) do
        if xPlayerLoop.job.name == society then
            table.insert(employees, {
                identifier = xPlayerLoop.identifier,
                name = xPlayerLoop.getName(),
                grade = xPlayerLoop.job.grade,
                gradeLabel = xPlayerLoop.job.grade_label,
                online = true,
                ssn = 'Online'
            })
        end
    end
    
    MySQL.Async.fetchAll('SELECT identifier, firstname, lastname, job_grade, ssn FROM users WHERE job = @job', {
        ['@job'] = society
    }, function(result)
        if result then
            for _, row in ipairs(result) do
                local isOnline = false
                for _, emp in ipairs(employees) do
                    if emp.identifier == row.identifier then
                        isOnline = true
                        break
                    end
                end
                
                if not isOnline then
                    local gradeLabel = 'Pracownik'
                    local gradeResult = MySQL.Sync.fetchAll('SELECT label FROM job_grades WHERE job_name = @job AND grade = @grade', {
                        ['@job'] = society,
                        ['@grade'] = row.job_grade
                    })
                    if gradeResult[1] then
                        gradeLabel = gradeResult[1].label
                    end
                    
                    table.insert(employees, {
                        identifier = row.identifier,
                        name = row.firstname .. ' ' .. row.lastname,
                        grade = row.job_grade,
                        gradeLabel = gradeLabel,
                        online = false,
                        ssn = row.ssn or 'Brak'
                    })
                end
            end
        end
        
        table.sort(employees, function(a, b)
            if a.online and not b.online then return true
            elseif not a.online and b.online then return false
            else return a.name < b.name end
        end)
        
        cb(employees)
    end)
end)

ESX.RegisterServerCallback('bossmenu:hireBySSN', function(source, cb, ssn, society, grade)
    if not CheckCooldown(source) then
        cb({ success = false, message = 'Zbyt szybko! Poczekaj chwil�.' })
        return
    end
    
    local xPlayer = ESX.GetPlayerFromId(source)
    
    if not xPlayer then
        cb({ success = false, message = 'Błąd!' })
        return
    end
    
    if not ValidateSSN(ssn) then
        cb({ success = false, message = 'Nieprawidłowy SSN!' })
        return
    end
    
    grade = tonumber(grade)
    if not grade or grade < 0 or grade > 100 then
        cb({ success = false, message = 'Nieprawidłowy stopień!' })
        return
    end
    
    if not IsPlayerBoss(xPlayer, society) then
        cb({ success = false, message = 'Nie masz uprawnień!' })
        return
    end
    
    MySQL.Async.fetchAll('SELECT identifier, firstname, lastname, job FROM users WHERE ssn = @ssn', {
        ['@ssn'] = ssn
    }, function(result)
        if result[1] then
            local identifier = result[1].identifier
            local fullName = result[1].firstname .. ' ' .. result[1].lastname
            
            if result[1].job == society then
                cb({ success = false, message = 'Gracz już pracuje w tej firmie!' })
                return
            end
            
            MySQL.Async.execute('UPDATE users SET job = @job, job_grade = @grade WHERE identifier = @identifier', {
                ['@job'] = society,
                ['@grade'] = grade,
                ['@identifier'] = identifier
            }, function(affectedRows)
                if affectedRows > 0 then
                    local xTarget = ESX.GetPlayerFromIdentifier(identifier)
                    if xTarget then
                        xTarget.setJob(society, grade)
                        TriggerClientEvent('ox_lib:notify', xTarget.source, { 
                            description = 'Zostałeś zatrudniony w ' .. Config.Societies[society].label, 
                            type = 'success' 
                        })
                    end
                    
                    cb({ success = true, message = 'Zatrudniono: ' .. fullName })
                else
                    cb({ success = false, message = 'Nie udało się zaktualizować' })
                end
            end)
        else
            cb({ success = false, message = 'Nie znaleziono gracza z podanym SSN' })
        end
    end)
end)

RegisterNetEvent('bossmenu:saveRank')
AddEventHandler('bossmenu:saveRank', function(society, grade, label, salary)
    local source = source
    
    if not CheckCooldown(source) then
        TriggerClientEvent('ox_lib:notify', source, { description = 'Zbyt szybko! Poczekaj chwilę.', type = 'error' })
        return
    end
    
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return end
    
    grade = tonumber(grade)
    if not grade or grade < 0 or grade > 100 then return end
    
    salary = tonumber(salary)
    if not salary or salary < 0 or salary > 10000000 then return end
    
    if not IsPlayerBoss(xPlayer, society) then return end
    
    MySQL.Async.execute('UPDATE job_grades SET label = @label, salary = @salary WHERE job_name = @job AND grade = @grade', {
        ['@job'] = society,
        ['@grade'] = grade,
        ['@label'] = label,
        ['@salary'] = salary
    }, function(affectedRows)
        if affectedRows > 0 then
            TriggerClientEvent('ox_lib:notify', source, { description = 'Stopie� zaktualizowany!', type = 'success' })
            
            local xPlayers = ESX.GetExtendedPlayers()
            for _, xPlayerLoop in pairs(xPlayers) do
                if xPlayerLoop.job.name == society and xPlayerLoop.job.grade == grade then
                    xPlayerLoop.setJob(society, grade)
                end
            end
        end
    end)
end)

RegisterNetEvent('bossmenu:fireEmployee')
AddEventHandler('bossmenu:fireEmployee', function(identifier, society)
    local source = source
    
    if not CheckCooldown(source) then
        TriggerClientEvent('ox_lib:notify', source, { description = 'Zbyt szybko! Poczekaj chwilę.', type = 'error' })
        return
    end
    
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return end
    
    if not IsPlayerBoss(xPlayer, society) then return end
    
    if identifier == xPlayer.identifier then
        TriggerClientEvent('ox_lib:notify', source, { description = 'Nie możesz zwolnić samego siebie!', type = 'error' })
        return
    end
    
    MySQL.Async.execute('UPDATE users SET job = "unemployed", job_grade = 0 WHERE identifier = @identifier', {
        ['@identifier'] = identifier
    }, function(affectedRows)
        if affectedRows > 0 then
            local xTarget = ESX.GetPlayerFromIdentifier(identifier)
            if xTarget then
                xTarget.setJob('unemployed', 0)
                TriggerClientEvent('ox_lib:notify', xTarget.source, { description = 'Zostałeś zwolniony!', type = 'error' })
            end
            
            TriggerClientEvent('ox_lib:notify', source, { description = 'Zwolniono pracownika!', type = 'success' })
        end
    end)
end)

RegisterNetEvent('bossmenu:changeGrade')
AddEventHandler('bossmenu:changeGrade', function(identifier, society, change)
    local source = source
    
    if not CheckCooldown(source) then
        TriggerClientEvent('ox_lib:notify', source, { description = 'Zbyt szybko! Poczekaj chwilę.', type = 'error' })
        return
    end
    
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return end
    
    change = tonumber(change)
    if not change or change < -10 or change > 10 then return end
    
    if not IsPlayerBoss(xPlayer, society) then return end
    
    local xTarget = ESX.GetPlayerFromIdentifier(identifier)
    
    if xTarget then
        local newGrade = xTarget.job.grade + change
        
        ESX.TriggerServerCallback('bossmenu:getRanks', function(ranks)
            if ranks[newGrade] then
                xTarget.setJob(society, newGrade)
                TriggerClientEvent('ox_lib:notify', xTarget.source, { description = 'Twój stopień został zmieniony!', type = 'info' })
                TriggerClientEvent('ox_lib:notify', source, { description = 'Zmieniono stopień!', type = 'success' })
            else
                TriggerClientEvent('ox_lib:notify', source, { description = 'Nie można zmienic stopnia!', type = 'error' })
            end
        end, society)
    else
        MySQL.Async.fetchAll('SELECT job_grade FROM users WHERE identifier = @identifier', {
            ['@identifier'] = identifier
        }, function(userResult)
            if userResult[1] then
                local newGrade = userResult[1].job_grade + change
                
                ESX.TriggerServerCallback('bossmenu:getRanks', function(ranks)
                    if ranks[newGrade] then
                        MySQL.Async.execute('UPDATE users SET job_grade = @grade WHERE identifier = @identifier', {
                            ['@grade'] = newGrade,
                            ['@identifier'] = identifier
                        })
                        TriggerClientEvent('ox_lib:notify', source, { description = 'Zmieniono stopień (offline)!', type = 'success' })
                    else
                        TriggerClientEvent('ox_lib:notify', source, { description = 'Nie można zmienić stopnia!', type = 'error' })
                    end
                end, society)
            end
        end)
    end
end)

RegisterNetEvent('bossmenu:giveBonus')
AddEventHandler('bossmenu:giveBonus', function(identifier, society, amount)
    local source = source
    
    if not CheckCooldown(source) then
        TriggerClientEvent('ox_lib:notify', source, { description = 'Zbyt szybko! Poczekaj chwilę.', type = 'error' })
        return
    end
    
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return end
    
    if not ValidateAmount(amount) then return end
    
    if not IsPlayerBoss(xPlayer, society) then return end
    
    local xTarget = ESX.GetPlayerFromIdentifier(identifier)
    
    if xTarget then
        if (Config.Societies[society].money or 0) >= amount then
            Config.Societies[society].money = Config.Societies[society].money - amount
            xTarget.addMoney(amount)
            
            TriggerClientEvent('ox_lib:notify', source, { description = 'Premia' .. amount .. ' wypłacona!', type = 'success' })
            TriggerClientEvent('ox_lib:notify', xTarget.source, { description = 'Otrzymałeś premie $' .. amount, type = 'success' })
        else
            TriggerClientEvent('ox_lib:notify', source, { description = 'Brak środków na koncie!', type = 'error' })
        end
    else
        TriggerClientEvent('ox_lib:notify', source, { description = 'Gracz jest offline!', type = 'error' })
    end
end)

RegisterNetEvent('bossmenu:moneyOperation')
AddEventHandler('bossmenu:moneyOperation', function(society, action, amount, reason)
    local source = source
    
    if not CheckCooldown(source) then
        TriggerClientEvent('ox_lib:notify', source, { description = 'Zbyt szybko! Poczekaj chwilę.', type = 'error' })
        return
    end
    
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return end
    
    if action ~= 'deposit' and action ~= 'withdraw' then return end
    
    if not ValidateAmount(amount) then return end
    
    if not IsPlayerBoss(xPlayer, society) then return end
    
    if action == 'deposit' then
        if xPlayer.getMoney() >= amount then
            xPlayer.removeMoney(amount)
            Config.Societies[society].money = (Config.Societies[society].money or 0) + amount
            TriggerClientEvent('ox_lib:notify', source, { description = 'Wpłacono $' .. amount, type = 'success' })
        else
            TriggerClientEvent('ox_lib:notify', source, { description = 'Brak środków!', type = 'error' })
        end
    elseif action == 'withdraw' then
        if (Config.Societies[society].money or 0) >= amount then
            xPlayer.addMoney(amount)
            Config.Societies[society].money = Config.Societies[society].money - amount
            TriggerClientEvent('ox_lib:notify', source, { description = 'Wypłacono $' .. amount, type = 'success' })
        else
            TriggerClientEvent('ox_lib:notify', source, { description = 'Brak środków w kasie!', type = 'error' })
        end
    end
end)

ESX.RegisterServerCallback('bossmenu:getSocietyMoney', function(source, cb, society)
    local xPlayer = ESX.GetPlayerFromId(source)
    
    if not xPlayer then
        cb(0)
        return
    end
    
    if xPlayer.job.name ~= society then
        cb(0)
        return
    end
    
    cb(Config.Societies[society].money or 0)
end)

ESX.RegisterServerCallback('bossmenu:getLogs', function(source, cb, society)
    local xPlayer = ESX.GetPlayerFromId(source)
    
    if not xPlayer then
        cb({})
        return
    end
    
    if not IsPlayerBoss(xPlayer, society) then
        cb({})
        return
    end
    
    MySQL.Async.fetchAll('SELECT * FROM boss_transactions WHERE job_name = @job ORDER BY date DESC LIMIT 50', {
        ['@job'] = society
    }, function(result)
        cb(result or {})
    end)
end)

RegisterNetEvent('bossmenu:transferToSociety')
AddEventHandler('bossmenu:transferToSociety', function(fromSociety, toSociety, amount, reason)
    local source = source
    
    if not CheckCooldown(source) then
        TriggerClientEvent('ox_lib:notify', source, { description = 'Zbyt szybko! Poczekaj chwilę.', type = 'error' })
        return
    end
    
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return end
    
    if fromSociety == toSociety then
        TriggerClientEvent('ox_lib:notify', source, { description = 'Nie możesz przelać do tej samej firmy!', type = 'error' })
        return
    end
    
    if not Config.Societies[toSociety] then
        TriggerClientEvent('ox_lib:notify', source, { description = 'Firma docelowa nie istnieje!', type = 'error' })
        return
    end
    
    if not ValidateAmount(amount) then return end
    
    if not IsPlayerBoss(xPlayer, fromSociety) then return end
    
    if (Config.Societies[fromSociety].money or 0) >= amount then
        Config.Societies[fromSociety].money = Config.Societies[fromSociety].money - amount
        Config.Societies[toSociety].money = (Config.Societies[toSociety].money or 0) + amount
        
        TriggerClientEvent('ox_lib:notify', source, { description = 'Przelew wykonany!', type = 'success' })
    else
        TriggerClientEvent('ox_lib:notify', source, { description = 'Brak środków!', type = 'error' })
    end
end)

ESX.RegisterServerCallback('bossmenu:getEmergencyCode', function(source, cb, society)
    if EmergencyCodes[society] then
        cb(EmergencyCodes[society])
        return
    end
    
    MySQL.Async.fetchAll('SELECT current_code FROM boss_emergency_codes WHERE job_name = @job', {
        ['@job'] = society
    }, function(result)
        if result[1] then
            EmergencyCodes[society] = result[1].current_code
            cb(result[1].current_code)
        else
            MySQL.Async.execute('INSERT INTO boss_emergency_codes (job_name, current_code) VALUES (@job, "zielony")', {
                ['@job'] = society
            })
            EmergencyCodes[society] = 'zielony'
            cb('zielony')
        end
    end)
end)

RegisterNetEvent('bossmenu:changeEmergencyCode')
AddEventHandler('bossmenu:changeEmergencyCode', function(society, oldCode, newCode)
    local source = source
    
    local isEmergencyJob = false
    for _, job in ipairs(Config.EmergencyJobs) do
        if society == job then
            isEmergencyJob = true
            break
        end
    end
    
    if not isEmergencyJob then
        TriggerClientEvent('ox_lib:notify', source, { description = 'Kod zagrożenia dostępny tylko dla Policji!', type = 'error' })
        return
    end
    
    if not CheckCooldown(source) then
        TriggerClientEvent('ox_lib:notify', source, { description = 'Zbyt szybko! Poczekaj chwilę.', type = 'error' })
        return
    end
    
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return end
    
    local validCodes = {'zielony', 'pomaranczowy', 'czerwony', 'czarny'}
    local isValid = false
    for _, code in ipairs(validCodes) do
        if newCode == code then
            isValid = true
            break
        end
    end
    
    if not isValid then return end
    
    if not IsPlayerBoss(xPlayer, society) then return end
    
    local playerName = xPlayer.getName()
    local currentTime = os.date('%H:%M:%S')
    
    MySQL.Async.execute('INSERT INTO boss_emergency_codes (job_name, current_code, updated_by) VALUES (@job, @code, @player) ON DUPLICATE KEY UPDATE current_code = @code, updated_by = @player', {
        ['@job'] = society,
        ['@code'] = newCode,
        ['@player'] = playerName
    })
    
    EmergencyCodes[society] = newCode
    
    local chatColor = { 255, 255, 255 }
    if newCode == 'zielony' then
        chatColor = { 76, 175, 80 }
    elseif newCode == 'pomaranczowy' then
        chatColor = { 255, 152, 0 }
    elseif newCode == 'czerwony' then
        chatColor = { 244, 67, 54 }
    elseif newCode == 'czarny' then
        chatColor = { 33, 33, 33 }
    end
    
    local chatMessage = string.format('^1[KOD ZAGROŻENIA] ^7%s zmieni� kod z ^1%s ^7na ^1%s ^7[%s]', 
        playerName, oldCode:upper(), newCode:upper(), currentTime)
    
    TriggerClientEvent('chat:addMessage', -1, {
        color = chatColor,
        multiline = true,
        args = { '?? KOD ZAGROŻENIA', chatMessage }
    })
    
    TriggerClientEvent('ox_lib:notify', -1, {
        title = '?? KOD ZAGRO�ENIA',
        description = string.format('%s zmienił kod z %s na %s', playerName, oldCode:upper(), newCode:upper()),
        type = 'error',
        position = 'top-center',
        duration = 10000,
        icon = 'exclamation-triangle'
    })
    
    if Config.EnableLogs then
        SendEmergencyWebhook(society, playerName, oldCode, newCode, currentTime)
    end
end)