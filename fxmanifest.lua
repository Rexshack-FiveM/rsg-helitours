fx_version 'cerulean'
game 'gta5'
name 'rsg-helitours'
author 'RexShack'
version '1.0.0'
repository 'https://github.com/Rexshack-FiveM/rsg-helitours'
description 'RSG helicopter tours for FiveM for GTA V Enhanced: one player owned company with pilots, that flies tourists and players past the landmarks of San Andreas and back'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua', 'shared/places.lua' }
client_scripts { 'client/main.lua', 'client/page.lua', 'client/inside.lua', 'client/tours.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', '@rsg-core/shared/economy.lua', 'server/main.lua', 'server/room.lua', 'server/trade.lua', 'server/company.lua', 'server/bookings.lua', 'server/tours.lua' }
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json' }
dependencies { 'rsg-core', 'oxmysql' }
