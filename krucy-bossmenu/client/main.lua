local currentSociety = nil
local isMenuOpen = false
local currentEmergencyCode = 'zielony'

function OpenBossMenu(society)
    if isMenuOpen then return end
    
    currentSociety = society
    isMenuOpen = true
    SetNuiFocus(true, true)
    
    local hasEmergency = false
    for _, job in ipairs(Config.EmergencyJobs) do
        if society == job then
            hasEmergency = true
            break
        end
    end
    
    local sectionsCopy = {}
    for k, v in pairs(Config.Sections) do
        sectionsCopy[k] = v
    end
    if not hasEmergency then
        sectionsCopy.emergency = false
    end
    
    ESX.TriggerServerCallback('bossmenu:getEmergencyCode', function(code)
        currentEmergencyCode = code or 'zielony'
        
        SendNUIMessage({
            type = 'openBossMenu',
            society = society,
            societyData = Config.Societies[society],
            locale = Locales[Config.Locale],
            societies = Config.Societies,
            sections = sectionsCopy,
            emergencyCodes = Config.EmergencyCodes,
            currentEmergencyCode = currentEmergencyCode
        })
    end, society)
end

RegisterNUICallback('closeMenu', function(data, cb)
    isMenuOpen = false
    SetNuiFocus(false, false)
    currentSociety = nil
    cb('ok')
end)

Citizen.CreateThread(function()
    while true do
        Citizen.Wait(0)
        if isMenuOpen then
            if IsControlJustPressed(0, 177) then
                isMenuOpen = false
                SetNuiFocus(false, false)
                SendNUIMessage({ type = 'closeMenu' })
            end
            DisableAllControlActions(0)
            EnableControlAction(0, 1, true)
            EnableControlAction(0, 2, true)
            EnableControlAction(0, 177, true)
        end
    end
end)

RegisterNUICallback('getSocietyMoney', function(data, cb)
    ESX.TriggerServerCallback('bossmenu:getSocietyMoney', function(money)
        cb(money or 0)
    end, currentSociety)
end)

RegisterNUICallback('getEmployees', function(data, cb)
    ESX.TriggerServerCallback('bossmenu:getEmployees', function(employees)
        cb(employees or {})
    end, currentSociety)
end)

RegisterNUICallback('getRanks', function(data, cb)
    ESX.TriggerServerCallback('bossmenu:getRanks', function(ranks)
        cb(ranks or {})
    end, currentSociety)
end)

RegisterNUICallback('saveRank', function(data, cb)
    TriggerServerEvent('bossmenu:saveRank', currentSociety, data.grade, data.label, data.salary)
    cb('ok')
end)

RegisterNUICallback('hireBySSN', function(data, cb)
    ESX.TriggerServerCallback('bossmenu:hireBySSN', function(result)
        cb(result)
    end, data.ssn, currentSociety, data.grade)
end)

RegisterNUICallback('fireEmployee', function(data, cb)
    TriggerServerEvent('bossmenu:fireEmployee', data.identifier, currentSociety)
    cb('ok')
end)

RegisterNUICallback('changeGrade', function(data, cb)
    TriggerServerEvent('bossmenu:changeGrade', data.identifier, currentSociety, data.change)
    cb('ok')
end)

RegisterNUICallback('giveBonus', function(data, cb)
    TriggerServerEvent('bossmenu:giveBonus', data.identifier, currentSociety, data.amount)
    cb('ok')
end)

RegisterNUICallback('moneyOperation', function(data, cb)
    TriggerServerEvent('bossmenu:moneyOperation', currentSociety, data.action, data.amount, data.reason)
    cb('ok')
end)

RegisterNUICallback('getLogs', function(data, cb)
    ESX.TriggerServerCallback('bossmenu:getLogs', function(logs)
        cb(logs or {})
    end, currentSociety)
end)

RegisterNUICallback('transferToSociety', function(data, cb)
    TriggerServerEvent('bossmenu:transferToSociety', currentSociety, data.targetSociety, data.amount, data.reason)
    cb('ok')
end)

RegisterNUICallback('changeEmergencyCode', function(data, cb)
    local oldCode = currentEmergencyCode
    local newCode = data.code
    
    TriggerServerEvent('bossmenu:changeEmergencyCode', currentSociety, oldCode, newCode)
    currentEmergencyCode = newCode
    cb({ success = true })
end)

RegisterNUICallback('getActiveBodycams', function(data, cb)
    ESX.TriggerServerCallback('bossmenu:getActiveBodycams', function(bodycams)
        cb(bodycams or {})
    end, currentSociety)
end)

RegisterNUICallback('startWatchingBodycam', function(data, cb)
    TriggerEvent('bossmenu:startWatching', data.targetId)
    cb('ok')
end)

RegisterNUICallback('stopWatchingBodycam', function(data, cb)
    TriggerEvent('bossmenu:stopWatching')
    cb('ok')
end)

RegisterCommand('bossmenu', function()
    local playerJob = ESX.PlayerData.job.name
    local playerGrade = ESX.PlayerData.job.grade
    
    if Config.Societies[playerJob] then
        ESX.TriggerServerCallback('bossmenu:getRanks', function(ranks)
            local maxGrade = 0
            for grade, _ in pairs(ranks) do
                if tonumber(grade) > maxGrade then
                    maxGrade = tonumber(grade)
                end
            end
            
            if playerGrade == maxGrade then
                OpenBossMenu(playerJob)
            else
                ESX.ShowNotification(Locales[Config.Locale]['not_boss'])
            end
        end, playerJob)
    else
        ESX.ShowNotification(Locales[Config.Locale]['society_not_found'])
    end
end, false)

RegisterCommand('boss', function()
    ExecuteCommand('bossmenu')
end, false)