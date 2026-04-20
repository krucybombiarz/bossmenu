fx_version 'cerulean'
game 'gta5'

author 'krucy bombiarz'
description 'boss menu pod ByteScripts'
version '1.0.0'

shared_scripts {
    '@es_extended/imports.lua',
    '@ox_lib/init.lua',
    'shared/config.lua',
    'shared/locales/pl.lua'
}

client_scripts {
    'client/main.lua',
    'client/target.lua',
    'client/bodycam.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/webhook.lua',
    'server/main.lua',
    'server/bodycam.lua'
}

ui_page 'ui/index.html'

files {
    'ui/index.html',
    'ui/style.css',
    'ui/script.js'
}

dependencies {
    'es_extended',
    'ox_lib',
    'ox_target',
    'oxmysql'
}

exports {
    'ToggleBodycam',
    'IsBodycamActive',
    'IsWatching'
}