-- The door and the map, and what the other client files share (table C). The server decides everything that matters.
C = {
    role = nil, owned = nil, -- 'owner' or 'team'; whether somebody owns the company (nil before the character is there)
    inside = false,          -- in the office (see client/inside.lua)
    moving = false, busy = false,
}
local spots, zones = {}, {}

function C.notify(key, kind, ...) exports['rsg-core']:Notify({ description = L(key, ...), type = kind, icon = 'briefcase' }) end
function C.help(key, ...)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(L(key, ...))
    EndTextCommandDisplayHelp(0, false, true, -1)
end
-- Asks the server and shows what went wrong. Returns the answer, or nil.
function C.request(name, ...)
    local res = Callback.await(name, ...)
    if res and res.ok then return res end
    C.notify(res and res.err or 'err_generic', 'error', table.unpack(res and res.args or {}))
end
function C.dead() return IsEntityDead(PlayerPedId()) end

local function load(request, loaded, name)
    local limit = GetGameTimer() + 6000
    request(name)
    while not loaded(name) and GetGameTimer() < limit do Wait(10) end
    return loaded(name)
end
function C.model(name)
    local hash = joaat(name)
    return IsModelInCdimage(hash) and load(RequestModel, HasModelLoaded, hash) and hash or nil
end

---------------------------------------------------------------- spots: rsg-target, or a marker and the E key
-- A spot: pos, radius, dist, first (goes before the others with the E key), and options = { { name, label, icon, can, act }, ... }. can has to be quick: rsg-target asks it often.
function C.useTarget() return Config.UseTarget and GetResourceState('rsg-target') == 'started' end

local function free() return not C.busy and not C.moving end
local function addZone(name)
    local s = spots[name]
    if not s or zones[name] or not C.useTarget() then return end
    local options = {}
    for i, o in ipairs(s.options) do
        options[i] = { name = 'ht_' .. o.name, label = L(o.label), icon = o.icon, distance = s.dist, canInteract = function() return free() and o.can() == true end,
            onSelect = function() CreateThread(o.act) end }
    end
    zones[name] = exports['rsg-target']:addSphereZone({ coords = s.pos, radius = s.radius, name = 'rsg-helitours:' .. name, options = options })
end
local function removeZone(name)
    if zones[name] and GetResourceState('rsg-target') == 'started' then exports['rsg-target']:removeZone(zones[name]) end
    zones[name] = nil
end
function C.addSpot(name, spot) removeZone(name) spots[name] = spot addZone(name) end
function C.removeSpot(name) removeZone(name) spots[name] = nil end

AddEventHandler('onClientResourceStart', function(res)
    if res ~= 'rsg-target' then return end
    zones = {}
    for name in pairs(spots) do addZone(name) end
end)

CreateThread(function()
    while true do
        local wait = 700
        if not C.useTarget() and free() and not IsNuiFocused() and not C.dead() and not IsPedInAnyVehicle(PlayerPedId(), false) then
            local pos, best, gap = GetEntityCoords(PlayerPedId()), nil, nil
            for _, s in pairs(spots) do
                local d = #(pos - s.pos)
                if d < s.dist and s.first then d = d - 10.0 end
                if d < s.dist and (not gap or d < gap) then
                    for _, o in ipairs(s.options) do if o.can() then best, gap = o, d break end end
                end
            end
            if best then
                wait = 0
                C.help('prompt', L(best.label))
                if IsControlJustPressed(0, 38) then CreateThread(best.act) Wait(500) end
            end
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- the map
local function blip(at, look, text, short)
    local b = AddBlipForCoord(at.x, at.y, at.z)
    SetBlipSprite(b, look.sprite)
    SetBlipColour(b, look.colour)
    SetBlipScale(b, look.scale)
    SetBlipAsShortRange(b, short)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandSetBlipName(b)
    return b
end
-- The name on the map of a business with an owner.
local function named(label, owner)
    return Config.BlipOwner and owner and Config.BlipOwner:format(label, (owner:gsub('~', ''))) or label
end
local home
local function drop() if home and DoesBlipExist(home) then RemoveBlip(home) end home = nil end

RegisterNetEvent('rsg-helitours:client:mine', function(m)
    C.role, C.owned = m.role, m.owned
    drop()
    if m.owned ~= nil and Config.Blip then home = blip(Places.door, Config.Blip, C.owned and named(L('company_name'), m.owner) or L('blip_sale'), true) end
end)

local up = vector3(0.0, 0.0, 1.0)
CreateThread(function()
    TriggerServerEvent('rsg-helitours:server:hello')
    local function outside() return not C.inside end
    C.addSpot('door', { pos = Places.door + up, radius = 1.6, dist = Config.DoorDistance + 0.5, options = {
        { name = 'enter', label = 'target_enter', icon = 'fa-solid fa-door-open', can = function() return C.owned ~= nil and outside() end, act = function() C.request('enter') end },
        { name = 'desk', label = 'target_desk', icon = 'fa-solid fa-helicopter', can = function() return C.owned ~= nil and outside() and (C.role ~= nil or not C.owned) end, act = function() C.openPage('page') end },
        { name = 'book', label = 'target_book', icon = 'fa-solid fa-ticket', can = function() return Config.Booking.enabled and C.owned == true and outside() end, act = function() C.openPage('counter') end } } })
end)

-- A ring on the ground at the door.
CreateThread(function()
    while true do
        local wait = 800
        if not C.inside and #(GetEntityCoords(PlayerPedId()) - Places.door) < 15.0 then
            wait = 0
            DrawMarker(1, Places.door.x, Places.door.y, Places.door.z - 0.05, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.9, 0.9, 0.3, 96, 165, 250, 110, false, false, 2, false, nil, nil, false)
        end
        Wait(wait)
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    drop()
    for name in pairs(zones) do removeZone(name) end
end)
