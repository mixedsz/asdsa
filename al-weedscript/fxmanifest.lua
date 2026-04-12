fx_version 'cerulean'
game 'gta5'
lua54 'yes'
author 'Alivemonstor'

shared_scripts {
    'config.lua',
    '@ox_lib/init.lua',
}

client_scripts {
    'client/blips.lua',
    'client/main.lua',
    'client/smoking.lua',
}

server_scripts {
    'server/main.lua',
    '@oxmysql/lib/MySQL.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/main.css',
    'html/main.js',
    'html/images/*.png',
}