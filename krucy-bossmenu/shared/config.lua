Config = {}

Config.Locale = 'pl'
Config.UseTarget = true
Config.EnableLogs = true

Config.Sections = {
    employees = true,      
    ranks = true,          
    money = true,         
    logs = true,           
    transfer = true,      
    emergency = true,      
    bodycam = true         
}

Config.EmergencyCodes = {
    { code = 'zielony', label = 'Zielony', color = '#4CAF50', description = 'Sytuacja normalna' },
    { code = 'pomaranczowy', label = 'Pomarańczowy', color = '#FF9800', description = 'Podwyższone zagrożenie' },
    { code = 'czerwony', label = 'Czerwony', color = '#F44336', description = 'Wysokie zagrożenie' },
    { code = 'czarny', label = 'Czarny', color = '#212121', description = 'Stan wyjątkowy' }
}

Config.EmergencyJobs = {
    'police'  
}

Config.Bodycam = {
    item = 'bodycam',
    updateInterval = 1000,
    maxDistance = 500,
    requireItem = false,
    notifyOnStart = true,
    notifyOnStop = true,
    bossCanWatch = true,
    recordPosition = true,
    recordHealth = true,
    recordArmor = true,
    recordWeapon = true
}

Config.Societies = {
    ['police'] = {
        label = 'LSPD',
        boss_location = vector3(448.5, -978.0, 30.7),
        blip = { sprite = 60, color = 3, scale = 0.8 },
        money = 0
    },
    ['ambulance'] = {
        label = 'EMS',
        boss_location = vector3(285.2902, -583.8661, 43.5287),
        blip = { sprite = 61, color = 1, scale = 0.8 },
        money = 0
    },
    ['mechanic'] = {
        label = 'LS Customs',
        boss_location = vector3(-344.0, -129.0, 39.0),
        blip = { sprite = 72, color = 5, scale = 0.8 },
        money = 0
    }
}