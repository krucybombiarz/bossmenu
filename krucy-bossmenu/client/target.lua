Citizen.CreateThread(function()
    for job, data in pairs(Config.Societies) do
        if data.boss_location then
            exports.ox_target:addSphereZone({
                coords = data.boss_location,
                radius = 2.5,
                debug = false,
                options = {
                    {
                        name = 'boss_menu_' .. job,
                        icon = 'fas fa-user-tie',
                        label = 'Menu Szefa - ' .. data.label,
                        onSelect = function()
                            local playerJob = ESX.PlayerData.job.name
                            local playerGrade = ESX.PlayerData.job.grade
                            
                            if playerJob ~= job then
                                ESX.ShowNotification('Nie pracujesz w ' .. data.label)
                                return
                            end
                            
                            ESX.TriggerServerCallback('bossmenu:getRanks', function(ranks)
                                local maxGrade = 0
                                for grade, _ in pairs(ranks) do
                                    if tonumber(grade) > maxGrade then
                                        maxGrade = tonumber(grade)
                                    end
                                end
                                
                                if playerGrade == maxGrade then
                                    OpenBossMenu(job)
                                else
                                    ESX.ShowNotification('Tylko szef może otworzyć to menu!')
                                end
                            end, job)
                        end
                    }
                }
            })
            
            local blip = AddBlipForCoord(data.boss_location)
            SetBlipSprite(blip, data.blip.sprite or 60)
            SetBlipColour(blip, data.blip.color or 3)
            SetBlipScale(blip, data.blip.scale or 0.8)
            SetBlipAsShortRange(blip, true)
            BeginTextCommandSetBlipName("STRING")
            AddTextComponentString(data.label .. ' - Szef')
            EndTextCommandSetBlipName(blip)
        end
    end
end)