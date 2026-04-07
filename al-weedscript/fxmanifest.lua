fx_version 'cerulean'
game 'gta5'
lua54 'yes'
author 'Alivemonstor'

shared_scripts {
  'config.lua',
  '@ox_lib/init.lua'
}

client_script {
  'client/*.lua',
}

server_scripts {'server/*.lua', '@oxmysql/lib/MySQL.lua'}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/main.css',
    'html/images/*.png',
    'html/main.js'
}