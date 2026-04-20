local ActiveBodycams = {}

RegisterNetEvent('bossmenu:bodycamStart')
AddEventHandler('bossmenu:bodycamStart', function()
    local source = source
    local xPlayer = ESX.GetPlayerFromId(source)
    
    if not xPlayer then return end
    
    local job = xPlayer.job.name
    local identifier = xPlayer.identifier
    local name = xPlayer.getName()
    
    if ActiveBodycams[identifier] then
        TriggerClientEvent('ox_lib:notify', source, { description = 'Bodycam ju¿ aktywna!', type = 'error' })
        return
    end
    
    MySQL.Async.execute('INSERT INTO boss_bodycam (job_name, player_identifier, player_name, is_active, started_at) VALUES (@job, @identifier, @name, 1, NOW()) ON DUPLICATE KEY UPDATE is_active = 1, started_at = NOW()', {
        ['@job'] = job,
        ['@identifier'] = identifier,
        ['@name'] = name
    })
    
    ActiveBodycams[identifier] = {
        source = source,
        job = job,
        name = name,
        startedAt = os.time(),
        lastUpdate = os.time(),
        data = {}
    }
    
    if Config.EnableLogs then
        SendBodycamWebhook(job, name, 'start')
    end
end)

RegisterNetEvent('bossmenu:bodycamUpdate')
AddEventHandler('bossmenu:bodycamUpdate', function(data)
    local source = source
    local xPlayer = ESX.GetPlayerFromId(source)
    
    if not xPlayer then return end
    
    local identifier = xPlayer.identifier
    
    if ActiveBodycams[identifier] then
        ActiveBodycams[identifier].lastUpdate = os.time()
        ActiveBodycams[identifier].data = data
        ActiveBodycams[identifier].source = source
    end
end)

RegisterNetEvent('bossmenu:bodycamStop')
AddEventHandler('bossmenu:bodycamStop', function()
    local source = source
    local xPlayer = ESX.GetPlayerFromId(source)
    
    if not xPlayer then return end
    
    local identifier = xPlayer.identifier
    local job = xPlayer.job.name
    local name = xPlayer.getName()
    
    MySQL.Async.execute('UPDATE boss_bodycam SET is_active = 0, stopped_at = NOW() WHERE player_identifier = @identifier', {
        ['@identifier'] = identifier
    })
    
    ActiveBodycams[identifier] = nil
    
    if Config.EnableLogs then
        SendBodycamWebhook(job, name, 'stop')
    end
end)

ESX.RegisterServerCallback('bossmenu:getActiveBodycams', function(source, cb, job)
    local xPlayer = ESX.GetPlayerFromId(source)
    
    if not xPlayer then
        cb({})
        return
    end
    
    local activeList = {}
    
    for identifier, data in pairs(ActiveBodycams) do
        if data.job == job then
            local playerData = {
                identifier = identifier,
                name = data.name,
                source = data.source,
                startedAt = data.startedAt,
                online = true
            }
            
            if data.data.coords then
                playerData.coords = data.data.coords
                playerData.street = data.data.street or 'Nieznana'
            end
            
            if data.data.health then
                playerData.health = data.data.health
                playerData.maxHealth = data.data.maxHealth
            end
            
            if data.data.armor then
                playerData.armor = data.data.armor
            end
            
            table.insert(activeList, playerData)
        end
    end
    
    MySQL.Async.fetchAll('SELECT * FROM boss_bodycam WHERE job_name = @job AND is_active = 1', {
        ['@job'] = job
    }, function(result)
        for _, row in ipairs(result) do
            if not ActiveBodycams[row.player_identifier] then
                MySQL.Async.execute('UPDATE boss_bodycam SET is_active = 0, stopped_at = NOW() WHERE player_identifier = @identifier', {
                    ['@identifier'] = row.player_identifier
                })
            end
        end
        
        cb(activeList)
    end)
end)

ESX.RegisterServerCallback('bossmenu:hasBodycamItem', function(source, cb)
    local xPlayer = ESX.GetPlayerFromId(source)
    
    if not xPlayer then
        cb(false)
        return
    end
    
    local item = xPlayer.getInventoryItem('bodycam')
    cb(item and item.count > 0)
end)

AddEventHandler('playerDropped', function(reason)
    local source = source
    local xPlayer = ESX.GetPlayerFromId(source)
    
    if xPlayer then
        local identifier = xPlayer.identifier
        
        if ActiveBodycams[identifier] then
            MySQL.Async.execute('UPDATE boss_bodycam SET is_active = 0, stopped_at = NOW() WHERE player_identifier = @identifier', {
                ['@identifier'] = identifier
            })
            ActiveBodycams[identifier] = nil
        end
    end
end)

Citizen.CreateThread(function()
    while true do
        Citizen.Wait(300000)
        
        local currentTime = os.time()
        for identifier, data in pairs(ActiveBodycams) do
            if currentTime - data.lastUpdate > 30 then
                MySQL.Async.execute('UPDATE boss_bodycam SET is_active = 0, stopped_at = NOW() WHERE player_identifier = @identifier', {
                    ['@identifier'] = identifier
                })
                ActiveBodycams[identifier] = nil
            end
        end
    end
end)