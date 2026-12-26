-- A tour: the helicopter, the tourists on their roof, the landmarks, and the way back. The server knows every step.
local J = Config.Round
local tour, blips = nil, {}
local people = {} -- the tourists
local looking = false            -- a landmark is being shown

local function dropBlip(key) if blips[key] and DoesBlipExist(blips[key]) then RemoveBlip(blips[key]) end blips[key] = nil end
local function dropBlips() for key in pairs(blips) do dropBlip(key) end end
local function mark(key, pos, label, number, sprite)
    if blips[key] then return end
    local b = AddBlipForCoord(pos.x, pos.y, pos.z)
    SetBlipSprite(b, sprite or 1)
    SetBlipColour(b, 5)
    if number then ShowNumberOnBlip(b, number) end
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(label)
    EndTextCommandSetBlipName(b)
    blips[key] = b
end
local function entity(net)
    if not net or not NetworkDoesNetworkIdExist(net) then return end
    local e = NetworkGetEntityFromNetworkId(net)
    return e ~= 0 and DoesEntityExist(e) and e or nil
end
-- The helicopter is made by the server a little above the ground, with its engine off.
local function settle(heli)
    if not NetworkHasControlOfEntity(heli) or not HasCollisionLoadedAroundEntity(heli) then return false end
    SetVehicleOnGroundProperly(heli)
    SetVehicleDirtLevel(heli, 0.0)
    return true
end
local function startEngine(heli)
    local fuel = tonumber(Entity(heli).state.fuel)
    if (fuel and fuel <= 0) or GetVehicleEngineHealth(heli) <= 0 then return end
    SetVehicleNeedsToBeHotwired(heli, false)
    SetVehicleUndriveable(heli, false)
    SetVehicleEngineOn(heli, true, false, false)
end
local function landed(heli) return GetEntitySpeed(heli) < 0.8 and not IsEntityInAir(heli) end

---------------------------------------------------------------- the tourists
-- They are networked, so that everybody sees them in the helicopter.
local function removePeople()
    for _, ped in ipairs(people) do if DoesEntityExist(ped) then DeleteEntity(ped) end end
    people = {}
end
local function addPeople(id)
    local at = Tours[tour.tour].pickup
    local list = {}
    for i = 1, tour.tourists do
        local hash = C.model(TouristModels[(id + i) % #TouristModels + 1])
        if not hash or not tour or tour.id ~= id then break end
        local angle = i * 2.0 * math.pi / tour.tourists
        local x, y = at.x + math.cos(angle) * 1.1, at.y + math.sin(angle) * 1.1
        local ok, z = GetGroundZFor_3dCoord(x, y, at.z + 1.5, false)
        if not ok or math.abs(z - at.z) > 3.0 then z = at.z - 1.0 end
        local ped = CreatePed(4, hash, x, y, z, math.deg(angle) - 90.0, true, true)
        SetModelAsNoLongerNeeded(hash)
        if ped ~= 0 then
            SetEntityAsMissionEntity(ped, true, true)
            SetBlockingOfNonTemporaryEvents(ped, true)
            SetPedCanBeDraggedOut(ped, false)
            SetPedCanRagdoll(ped, false) -- the wind of the rotor
            TaskStartScenarioInPlace(ped, i % 2 == 0 and 'WORLD_HUMAN_TOURIST_MOBILE' or 'WORLD_HUMAN_TOURIST_MAP', 0, true)
            list[#list + 1] = ped
        end
    end
    if tour and tour.id == id then people = list
    else for _, ped in ipairs(list) do DeleteEntity(ped) end end
end
-- Free seats, those at the back first.
local function seats(heli)
    local list = {}
    for s = 1, GetVehicleMaxNumberOfPassengers(heli) - 1 do if IsVehicleSeatFree(heli, s) then list[#list + 1] = s end end
    if IsVehicleSeatFree(heli, 0) then list[#list + 1] = 0 end
    return list
end
-- True when all of them sit. False when the helicopter took off again.
local function board(id, heli)
    for _, ped in ipairs(people) do
        if not DoesEntityExist(ped) or IsEntityDead(ped) then removePeople() return false end -- others come
    end
    local all, waiting = seats(heli), {}
    for i, ped in ipairs(people) do if not IsPedInVehicle(ped, heli, false) then waiting[#waiting + 1] = i end end
    if #all < #waiting then C.notify('err_seats', 'error', #people) return false end
    local free = {} -- [tourist] = seat
    for n, i in ipairs(waiting) do free[i] = all[n] end
    for i, ped in ipairs(people) do
        if free[i] then
            ClearPedTasks(ped)
            TaskEnterVehicle(ped, heli, 20000, free[i], 1.5, 1, 0)
        end
    end
    local limit = GetGameTimer() + 14000
    while tour and tour.id == id and DoesEntityExist(heli) do
        local n = 0
        for i, ped in ipairs(people) do
            if IsPedInVehicle(ped, heli, false) then n = n + 1
            elseif GetGameTimer() > limit and free[i] and landed(heli) and IsVehicleSeatFree(heli, free[i]) then SetPedIntoVehicle(ped, heli, free[i]) end -- stuck behind something
        end
        if n == #people then return true end
        if GetGameTimer() > limit + 3000 then return false end
        if not landed(heli) then
            for _, ped in ipairs(people) do if not IsPedInVehicle(ped, heli, false) then ClearPedTasks(ped) end end
            return false
        end
        Wait(200)
    end
    return false
end
local function sendAway(heli)
    local at, list = Tours[tour.tour].pickup, people
    people = {}
    for _, ped in ipairs(list) do if DoesEntityExist(ped) then TaskLeaveVehicle(ped, heli, 0) end end
    CreateThread(function()
        Wait(3500)
        for _, ped in ipairs(list) do if DoesEntityExist(ped) then TaskGoStraightToCoord(ped, at.x, at.y, at.z, 1.4, 15000, 0.0, 0.5) end end
        Wait(15000)
        for _, ped in ipairs(list) do if DoesEntityExist(ped) then DeleteEntity(ped) end end
    end)
end

---------------------------------------------------------------- the landmarks
-- The camera turns to it. Also for players who fly along.
local function focus(heli, at, seconds)
    SetGameplayCoordHint(at.x, at.y, at.z, seconds * 1000, 1500, 1500, 0)
    local till = GetGameTimer() + seconds * 1000
    while GetGameTimer() < till and DoesEntityExist(heli) and IsPedInVehicle(PlayerPedId(), heli, false) do Wait(0) end
    StopGameplayHint(false)
end
RegisterNetEvent('rsg-helitours:client:look', function(net, t, i, seconds)
    local heli = entity(net)
    local p = Tours[t] and Tours[t].places[i]
    if not heli or not p or looking or not IsPedInVehicle(PlayerPedId(), heli, false) then return end
    looking = true
    C.notify('place_' .. p.key, 'info')
    focus(heli, p.at, seconds)
    looking = false
end)
local function show(id, i, heli)
    if looking then return end
    looking = true
    local at = Tours[tour.tour].places[i].at
    local res = C.request('look', id, i)
    if res then
        focus(heli, at, res.seconds)
        Wait(150)
        res = tour and tour.id == id and C.request('lookDone', id, i)
        if res then C.notify(res.right and 'place_calm' or 'place_rough', res.right and 'success' or 'warn') end
    end
    looking = false
end
-- The nearest landmark that is not shown yet and close enough, and what is wrong with the height: 1 too low, -1 too high.
local function nearest(pos)
    local best, gap, wrong
    for i, c in ipairs(tour.list) do
        local p = Tours[tour.tour].places[i]
        local radius, low, high = Window(p)
        local d = #(pos.xy - p.at.xy)
        if not c.done and d <= radius and (not gap or d < gap) then best, gap, wrong = i, d, pos.z < low and 1 or pos.z > high and -1 or 0 end
    end
    return best, wrong
end

---------------------------------------------------------------- the tour
local function panel(key, ...)
    local list, done
    if tour.stage ~= 'heli' then
        list, done = {}, 0
        for i, c in ipairs(tour.list) do
            if c.done then done = done + 1 end
            list[i] = { n = i, done = c.done == true, text = (c.done and (c.right and '✓ ' or '✕ ') or '') .. L('place_' .. Tours[tour.tour].places[i].key) }
        end
    end
    C.hud('tour', { title = L('tour_' .. Tours[tour.tour].key), text = L(key, ...), count = list and L('tour_count', done, #list) or nil, list = list })
end

local function loop(id)
    local settled, tries, nextSlow, nextTry, shown, working = false, 0, 0, 0, nil, false
    while tour and tour.id == id do
        local wait, now, ped = 250, GetGameTimer(), PlayerPedId()
        local heli = entity(tour.net)
        local driver = heli and GetPedInVehicleSeat(heli, -1) == ped
        local T = Tours[tour.tour]
        local pos = heli and GetEntityCoords(heli) or GetEntityCoords(ped)
        if now >= nextSlow then
            nextSlow = now + 250
            if heli and not settled then settled = settle(heli) end
            local done = 0
            for i, c in ipairs(tour.list) do
                if tour.stage == 'tour' and not c.done then mark('p' .. i, T.places[i].at, L('place_' .. T.places[i].key), i) else dropBlip('p' .. i) end
                if c.done then done = done + 1 end
            end
            local roof = not tour.guest and (tour.stage == 'pickup' or tour.stage == 'drop')
            if roof then mark('roof', T.pickup, L('blip_roof')) else dropBlip('roof') end
            if tour.stage == 'back' then mark('back', Places.pads[tour.spot], L('company_name')) else dropBlip('back') end
            if heli and not driver then
                mark('heli', pos, L('blip_heli'), nil, 64)
                SetBlipCoords(blips.heli, pos.x, pos.y, pos.z)
            else dropBlip('heli') end
            if roof and tour.stage == 'pickup' and #people == 0 and not working and #(pos - T.pickup) < 160.0 and now >= nextTry then
                nextTry, working = now + 3000, true
                CreateThread(function() addPeople(id) working = false end)
            end
            local key, args = nil, {}
            if tour.stage == 'heli' then key = heli and 'step_get_in' or 'step_go_out'
            elseif not driver then key = 'step_get_in'
            elseif tour.stage == 'pickup' then
                if tour.guest then key, args = 'step_guest', { tour.guest } else key = 'step_roof' end
            elseif tour.stage == 'tour' then key = 'step_tour'
            elseif tour.stage == 'drop' then key = 'step_drop'
            else key = tour.guest and 'step_back_guest' or 'step_back' end
            local line = key .. done .. tour.stage
            if line ~= shown then
                shown = line
                panel(key, table.unpack(args))
            end
            if driver then
                if GetIsVehicleEngineRunning(heli) then tries = 15 -- from now on the pilot may switch it off
                elseif tries < 15 or IsControlPressed(0, 87) then tries = tries + 1 startEngine(heli) end
            end
        end
        if heli and not driver and not C.inside and #(GetEntityCoords(ped) - pos) < 80.0 then
            wait = 0
            DrawMarker(2, pos.x, pos.y, pos.z + 3.0, 0.0, 0.0, 0.0, 180.0, 0.0, 0.0, 0.8, 0.8, 0.8, 45, 212, 191, 190, true, false, 2, false, nil, nil, false)
        elseif driver and not tour.guest and (tour.stage == 'pickup' or tour.stage == 'drop') and #(pos - T.pickup) < 300.0 then
            wait = 0
            local at, near = T.pickup, #(pos.xy - T.pickup.xy) < J.land and math.abs(pos.z - T.pickup.z) < J.height
            DrawMarker(2, at.x, at.y, at.z + 4.0, 0.0, 0.0, 0.0, 180.0, 0.0, 0.0, 1.5, 1.5, 1.5, 45, 212, 191, 190, true, false, 2, false, nil, nil, false)
            if near and not landed(heli) then C.help(working and 'help_boarding' or 'help_land')
            elseif near and working then C.help('help_boarding')
            elseif near and now >= nextTry then
                nextTry, working = now + 3000, true
                CreateThread(function()
                    if tour.stage == 'pickup' then
                        if #people == 0 then addPeople(id) end
                        if #people > 0 and board(id, heli) then
                            Wait(300)
                            if tour and tour.id == id then C.request('boarded', id) end
                        end
                    else
                        Wait(500) -- the server has to see where the helicopter stands
                        if tour and tour.id == id and C.request('dropped', id) then sendAway(heli) end
                    end
                    working = false
                end)
            end
        elseif driver and tour.stage == 'tour' then
            local i, wrong = nearest(pos)
            if i then
                wait = 0
                if looking then C.help('help_looking')
                elseif wrong ~= 0 then C.help(wrong == 1 and 'help_higher' or 'help_lower', L('place_' .. T.places[i].key))
                elseif IsEntityInAir(heli) then
                    C.help('help_look', L('place_' .. T.places[i].key))
                    if IsControlJustPressed(0, 51) then CreateThread(function() show(id, i, heli) end) end
                end
            end
        elseif driver and tour.stage == 'back' then
            local at = Places.pads[tour.spot]
            if #(pos.xy - at.xy) < 200.0 then
                wait = 0
                DrawMarker(1, at.x, at.y, at.z - 0.5, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 9.0, 9.0, 0.8, 45, 212, 191, 110, false, false, 2, false, nil, nil, false)
                if #(pos.xy - at.xy) < J.back then
                    if not landed(heli) then C.help('help_land')
                    elseif now >= nextTry then
                        nextTry = now + 3000
                        CreateThread(function()
                            Wait(500)
                            if tour and tour.id == id then C.request('heliBack', id) end
                        end)
                    end
                end
            end
        end
        Wait(wait)
    end
end

-- The tour is over. Tourists who still sit in the helicopter stay until it stands.
local function stop()
    local heli, list = tour and entity(tour.net), people
    tour, people = nil, {}
    dropBlips()
    C.hud('tour', nil)
    if #list == 0 then return end
    CreateThread(function()
        local limit = GetGameTimer() + 120000
        while heli and DoesEntityExist(heli) and not landed(heli) and GetGameTimer() < limit do Wait(500) end
        for _, ped in ipairs(list) do if DoesEntityExist(ped) then DeleteEntity(ped) end end
    end)
end
RegisterNetEvent('rsg-helitours:client:tour', function(new)
    if not new then if tour then stop() end return end
    local fresh = not tour or tour.id ~= new.id
    if fresh and tour then stop() end
    tour = new
    if fresh then CreateThread(function() loop(new.id) end) end
end)

-- The helicopter is taken away: everybody gets out, but only when it stands. It is never taken from under somebody in the air.
RegisterNetEvent('rsg-helitours:client:getOut', function(net, early)
    local heli = entity(net)
    if not heli then return end
    local told, nextLeave = false, 0
    while DoesEntityExist(heli) and IsPedInVehicle(PlayerPedId(), heli, false) do
        if landed(heli) then
            if GetGameTimer() >= nextLeave then
                nextLeave = GetGameTimer() + 4000
                TaskLeaveVehicle(PlayerPedId(), heli, 0)
            end
        elseif early and not told then
            told = true
            C.notify('land_now', 'warn')
        end
        Wait(300)
    end
end)

-- Back at the character screen.
AddEventHandler('rsg-core:client:dataChanged', function(data) if not data and tour then stop() end end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    dropBlips()
    removePeople()
    if looking then StopGameplayHint(true) end
end)
