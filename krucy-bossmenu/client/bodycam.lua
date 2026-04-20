local isBodycamActive = false
local isWatching = false
local watchingPlayer = nil
local watchCam = nil

AddEventHandler('ox_inventory:usedItem', function(item)
    if item.name == 'bodycam' then
        ToggleBodycam()
    end
end)

AddEventHandler('esx:useItem', function(item)
    if item == 'bodycam' then
        ToggleBodycam()
    end
end)

RegisterCommand('bodycam', function()
    ToggleBodycam()
end, false)

function ToggleBodycam()
    if Config.Bodycam.requireItem then
        ESX.TriggerServerCallback('bossmenu:hasBodycamItem', function(hasItem)
            if hasItem then
                if isBodycamActive then
                    StopBodycam()
                else
                    StartBodycam()
                end
            else
                ESX.ShowNotification('~r~Nie masz bodycam!')
            end
        end)
    else
        if isBodycamActive then
            StopBodycam()
        else
            StartBodycam()
        end
    end
end

function StartBodycam()
    if isBodycamActive then
        ESX.ShowNotification('Bodycam jest już aktywny!')
        return
    end
    
    isBodycamActive = true
    TriggerServerEvent('bossmenu:bodycamStart')
    ESX.ShowNotification('Bodycam ON')
    
    Citizen.CreateThread(function()
        local playerPed = PlayerPedId()
        
        while isBodycamActive do
            local coords = GetEntityCoords(playerPed)
            local heading = GetEntityHeading(playerPed)
            local health = GetEntityHealth(playerPed)
            local maxHealth = GetEntityMaxHealth(playerPed)
            local armor = GetPedArmour(playerPed)
            local weapon = GetSelectedPedWeapon(playerPed)
            local street, crossing = GetStreetNameAtCoord(coords.x, coords.y, coords.z)
            local streetName = GetStreetNameFromHashKey(street)
            
            local data = {
                coords = { x = coords.x, y = coords.y, z = coords.z },
                heading = heading,
                health = health,
                maxHealth = maxHealth,
                armor = armor,
                weapon = weapon,
                street = streetName
            }
            
            TriggerServerEvent('bossmenu:bodycamUpdate', data)
            Citizen.Wait(Config.Bodycam.updateInterval)
        end
    end)
end

function StopBodycam()
    if not isBodycamActive then
        ESX.ShowNotification('Bodycam nie jest aktywny!')
        return
    end
    
    isBodycamActive = false
    TriggerServerEvent('bossmenu:bodycamStop')
    ESX.ShowNotification('Bodycam OFF')
end

RegisterNetEvent('bossmenu:startWatching')
AddEventHandler('bossmenu:startWatching', function(targetServerId)
    if isWatching then
        StopWatching()
    end
    
    watchingPlayer = targetServerId
    
    Citizen.CreateThread(function()
        local targetPlayer = GetPlayerFromServerId(targetServerId)
        local targetPed = GetPlayerPed(targetPlayer)
        
        if not targetPed or targetPed == 0 then
            ESX.ShowNotification('Gracz jest offline!')
            return
        end
        
        SetNuiFocus(false, false)
        SendNUIMessage({ type = 'closeMenu' })
        
        watchCam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
        AttachCamToPedBone(watchCam, targetPed, 0x796E, 0.0, 0.0, 0.1, true)
        SetCamActive(watchCam, true)
        RenderScriptCams(true, true, 1000, true, true)
        
        isWatching = true
        
        SendNUIMessage({
            type = 'openBodycamUI',
            playerName = GetPlayerName(targetPlayer)
        })
        
        Citizen.CreateThread(function()
            while isWatching do
                local targetPlayer = GetPlayerFromServerId(targetServerId)
                local targetPed = GetPlayerPed(targetPlayer)
                
                if not targetPed or targetPed == 0 then
                    StopWatching()
                    ESX.ShowNotification('Gracz rozłączył się!')
                    break
                end
                
                DisplayBodycamInfo(targetServerId)
                
                if IsControlJustPressed(0, 177) or IsControlJustPressed(0, 194) then
                    StopWatching()
                    break
                end
                
                Citizen.Wait(0)
            end
        end)
        
        local targetName = GetPlayerName(targetPlayer)
        ESX.ShowNotification('Podgladasz: ' .. targetName)
    end)
end)

function StopWatching()
    isWatching = false
    watchingPlayer = nil
    
    SendNUIMessage({ type = 'closeBodycamUI' })
    
    if watchCam then
        RenderScriptCams(false, true, 1000, true, true)
        DestroyCam(watchCam, false)
        watchCam = nil
    end
end

function DisplayBodycamInfo(targetServerId)
    local targetPlayer = GetPlayerFromServerId(targetServerId)
    local targetPed = GetPlayerPed(targetPlayer)
    if not targetPed then return end
    
    local health = GetEntityHealth(targetPed)
    local maxHealth = GetEntityMaxHealth(targetPed)
    local armor = GetPedArmour(targetPed)
    local weapon = GetSelectedPedWeapon(targetPed)
    local coords = GetEntityCoords(targetPed)
    local street, crossing = GetStreetNameAtCoord(coords.x, coords.y, coords.z)
    local streetName = GetStreetNameFromHashKey(street)
    local zoneName = GetLabelText(GetNameOfZone(coords.x, coords.y, coords.z))
    
    local healthPercent = math.floor((health / maxHealth) * 100)
    local armorPercent = math.floor(armor)
    
    local weaponName = 'Brak'
    if weapon and weapon ~= -1569615261 then
        for _, w in pairs(Config.Weapons or {}) do
            if GetHashKey(w.name) == weapon then
                weaponName = w.label
                break
            end
        end
    end
    
    SendNUIMessage({
        type = 'updateBodycamStats',
        stats = {
            name = GetPlayerName(targetPlayer),
            health = healthPercent,
            armor = armorPercent,
            weapon = weaponName,
            zone = zoneName,
            street = streetName
        }
    })
end

RegisterNUICallback('stopBodycamWatching', function(data, cb)
    StopWatching()
    cb('ok')
end)

RegisterNetEvent('bossmenu:stopWatching')
AddEventHandler('bossmenu:stopWatching', function()
    StopWatching()
end)

AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() == resourceName then
        StopWatching()
        if isBodycamActive then
            TriggerServerEvent('bossmenu:bodycamStop')
        end
    end
end)

exports('ToggleBodycam', function()
    ToggleBodycam()
end)

exports('IsBodycamActive', function()
    return isBodycamActive
end)

exports('IsWatching', function()
    return isWatching
end)