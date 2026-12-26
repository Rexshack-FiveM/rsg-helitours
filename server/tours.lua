-- A tour flown by somebody of the team. With tourists: from the heliport to a roof where they wait, past five landmarks in any order, back to the
-- roof, and home. With a guest who booked: they get in at the heliport, and get out there. The server makes the helicopter and knows every step:
-- heli, pickup, tour, drop (only tourists), back. The pilot is paid when the helicopter is back.
local core, fail, J = H.core, H.fail, Config.Round
local tours, making, waits = {}, {}, {} -- tours[citizenid of the pilot]; making[citizenid]: the helicopter is being made; waits[citizenid]: when they get another tour
local left = {}                         -- [helicopter] = when its tour ended. It is removed as soon as nobody sits in it, never under somebody in the air
local nextId, lastTour = 0, 0

local function remove(ent) if ent and DoesEntityExist(ent) then DeleteEntity(ent) end end
local function pay(base) return math.max(0, math.floor(Economy.Price('fare', base))) end
function H.tourCount() local n = 0 for _ in pairs(tours) do n = n + 1 end return n end
function H.myTour(cid) return tours[cid] end
function H.guestOf(cid) for _, j in pairs(tours) do if j.guest and j.guest.cid == cid and not j.guest.gone then return j end end end

-- Everybody who sits in a helicopter.
local function aboard(heli)
    local out = {}
    for _, id in ipairs(GetPlayers()) do
        local ped = GetPlayerPed(id)
        if ped and ped ~= 0 and GetVehiclePedIsIn(ped, false) == heli then out[#out + 1] = tonumber(id) end
    end
    return out
end
local function sits(src, heli)
    local ped = src and GetPlayerPed(src)
    return ped ~= nil and ped ~= 0 and GetVehiclePedIsIn(ped, false) == heli
end

local function picture(j)
    if not j then return nil end
    return { id = j.id, net = j.net, stage = j.stage, spot = j.spot, tour = j.tour, list = j.list, guest = j.guest and j.guest.name or nil, tourists = not j.guest and J.tourists or nil }
end
function H.sendTour(src) TriggerClientEvent('rsg-helitours:client:tour', src, picture(tours[core:GetCitizenId(src) or ''])) end
local function send(j) local src = H.srcOf[j.cid] if src then TriggerClientEvent('rsg-helitours:client:tour', src, picture(j)) end end
local function count(j) local n = 0 for _, c in ipairs(j.list) do if c.done then n = n + 1 end end return n end

-- The guest gets the money back when it was not their fault.
local function refund(j)
    local g = j.guest
    if not g or not g.paid then return end
    g.paid = false
    local src = H.srcOf[g.cid]
    if src and core:AddMoney(src, 'bank', g.price, 'refund:helitours') then return H.notify(src, 'guest_refund', 'info', g.price) end
    CreateThread(function()
        local ok = H.guard(function() assert(exports['rsg-core']:OfflineMoney(g.cid, 'bank', g.price, 'refund:helitours')) end)
        if not ok then print(('^1[rsg-helitours] $%d for %s could not be paid back^0'):format(g.price, g.cid)) end
    end)
end

-- lost: the helicopter is gone.
local function endTour(j, reason, lost)
    if tours[j.cid] ~= j then return end
    tours[j.cid] = nil
    waits[j.cid] = os.time() + (lost and J.lostWait or J.wait)
    if H.owned() then
        if lost then H.addName(-Config.Name.lost)
        elseif j.stage == 'heli' or j.stage == 'pickup' then H.d.fuel = math.min(H.d.fuel + J.litres, H.tankRoom()) end -- not flown
        H.save()
    end
    if not j.paidOut then
        local g = j.guest
        if g and not g.paid and not g.gone then H.notify(H.srcOf[g.cid], 'booking_dropped', 'warn') end
        refund(j)
    end
    local src = H.srcOf[j.cid]
    if src then
        TriggerClientEvent('rsg-helitours:client:tour', src, nil)
        if reason then H.notify(src, reason, 'warn') end
    end
    if j.heli and DoesEntityExist(j.heli) then
        left[j.heli] = os.time()
        for _, id in ipairs(aboard(j.heli)) do TriggerClientEvent('rsg-helitours:client:getOut', id, j.net, j.stage ~= 'done') end
    end
end
function H.endTourOf(cid) if tours[cid] then endTour(tours[cid], 'tour_cancelled') end end
function H.endTours()
    local list = {}
    for cid in pairs(tours) do list[#list + 1] = cid end
    for _, cid in ipairs(list) do H.endTourOf(cid) end
end

---------------------------------------------------------------- the helicopter
-- Parked traffic is moved off a pad. False when a player's or a script's vehicle stands there.
local function clearSpot(at, radius)
    local parked = {}
    for _, v in ipairs(GetAllVehicles()) do
        if #(GetEntityCoords(v) - at.xyz) < radius then
            local kind = GetEntityPopulationType(v) -- 2 to 5: made by the game itself
            if kind < 2 or kind > 5 or GetPedInVehicleSeat(v, -1) ~= 0 then return false end
            parked[#parked + 1] = v
        end
    end
    for _, v in ipairs(parked) do DeleteEntity(v) end
    return true
end
local function makeHeli(at)
    local v = CreateVehicleServerSetter(joaat(H.d.luxury > 0 and J.luxury or J.model), 'heli', at.x, at.y, at.z + 0.6, at.w)
    local tries = 0
    while (not v or v == 0 or not DoesEntityExist(v)) and tries < 40 do Wait(50) tries = tries + 1 end
    if not v or v == 0 or not DoesEntityExist(v) then return end
    SetVehicleNumberPlateText(v, ('%s%03d'):format(J.plate:sub(1, 5), math.random(0, 999)))
    SetVehicleDoorsLocked(v, 1)
    if GetResourceState('rsg-fuel') == 'started' then exports['rsg-fuel']:SetFuel(v, J.fuel) else Entity(v).state:set('fuel', J.fuel, true) end
    return v
end
-- The pilot is outside: the helicopter is made now, on the first free pad.
local function bringOut(j, src)
    if making[j.cid] or GetPlayerRoutingBucket(src) ~= 0 or not H.near(src, Places.door, 140.0) then return end
    local spot
    for i, at in ipairs(Places.pads) do if clearSpot(at, 9.0) then spot = i break end end
    if not spot then
        if os.time() - (j.told or 0) > 20 then
            j.told = os.time()
            H.notify(src, 'err_spot', 'warn')
        end
        return
    end
    making[j.cid] = true
    CreateThread(function()
        local ok, made = pcall(makeHeli, Places.pads[spot])
        making[j.cid] = nil
        if tours[j.cid] ~= j then return remove(ok and made or nil) end
        if not ok or not made then return endTour(j, 'err_generic') end
        j.heli, j.net, j.spot = made, NetworkGetNetworkIdFromEntity(made), spot
        j.from, j.fromAt, j.madeAt = GetEntityCoords(made), os.time(), os.time()
        send(j)
        if j.guest then H.notify(H.srcOf[j.guest.cid], 'guest_ready', 'info', spot) end
    end)
end

---------------------------------------------------------------- the start
-- The way from the heliport past everything and back, always to the next nearest landmark, in km.
local function way(tour, guest)
    local T, at, metres, seen = Tours[tour], Places.pads[1], 0.0, {}
    if not guest then metres, at = H.flat(at, T.pickup), T.pickup end
    for _ = 1, #T.places do
        local best, gap
        for i, p in ipairs(T.places) do
            local d = H.flat(at, p.at)
            if not seen[i] and (not gap or d < gap) then best, gap = i, d end
        end
        seen[best], metres, at = true, metres + gap, T.places[best].at
    end
    if not guest then metres, at = metres + H.flat(at, T.pickup), T.pickup end
    return (metres + H.flat(at, Places.pads[1])) / 1000
end

-- booking: the id of a booking, or nil for tourists. test: a tour for staff who test, or nil.
function H.startTour(src, booking, test)
    local cid, err = H.who(src)
    if not cid then return fail(err) end
    if not H.role(cid) then return fail('err_access') end
    if H.blocked(src) then return fail('err_job') end
    if tours[cid] or making[cid] then return fail('err_tour_busy') end
    if H.tourCount() >= J.max then return fail('err_tours_max') end
    if H.guestOf(cid) then return fail('err_tour_busy') end
    local wait = (waits[cid] or 0) - os.time()
    if wait > 0 and not test then return fail('err_tour_wait', wait) end
    if H.d.fuel < J.litres then return fail('err_fuel') end
    local tour, guest = test, nil
    if booking then
        local b = H.getBooking(booking)
        if not b or not H.srcOf[b.cid] then return fail('err_booking_gone') end
        if b.cid == cid then return fail('err_own_booking') end
        H.takeBooking(booking)
        tour, guest = b.tour, { cid = b.cid, name = b.name, price = b.price, paid = false }
    elseif not tour then
        tour = math.random(#Tours)
        if tour == lastTour then tour = tour % #Tours + 1 end
        lastTour = tour
    end
    H.d.fuel = H.d.fuel - J.litres
    H.save()
    nextId = nextId + 1
    local j = { id = nextId, cid = cid, name = H.nameOf(src), stage = 'heli', tour = tour, guest = guest, list = {}, km = way(tour, guest), right = 0, started = os.time() }
    for i in ipairs(Tours[tour].places) do j.list[i] = { done = false } end
    tours[cid] = j
    send(j)
    return { ok = true, close = true, msg = 'tour_started' }
end
H.on('work', function(src, booking)
    local cid, err = H.mine(src)
    if not cid then return fail(err) end
    if booking ~= nil then
        booking = H.int(booking, 1, 2 ^ 31)
        if not booking then return fail('err_generic') end
    end
    return H.startTour(src, booking)
end)
H.on('tourCancel', function(src)
    local cid = core:GetCitizenId(src)
    if not cid or not tours[cid] then return fail('err_no_tour') end
    endTour(tours[cid], 'tour_cancelled')
    return { ok = true }
end)

---------------------------------------------------------------- the steps
-- The tour of a pilot who sits at the controls, in the right stage.
local function mineNow(src, id, stage)
    local cid, err = H.who(src)
    if not cid then return nil, err end
    local j = tours[cid]
    if not j or j.id ~= id or j.stage ~= stage or not j.heli or not DoesEntityExist(j.heli) then return nil, 'err_no_tour' end
    if H.blocked(src) then return nil, 'err_job' end
    if GetPedInVehicleSeat(j.heli, -1) ~= GetPlayerPed(src) then return nil, 'err_no_tour' end
    return j, GetEntityCoords(j.heli)
end
local function tooFast(src, j, pos)
    local dist, took = H.flat(j.from, pos), os.time() - j.fromAt
    if took + 1 >= dist / J.maxSpeed then return false end
    H.flag(src, ('helicopter %dm in %ds'):format(math.floor(dist), took), 4)
    return true
end
local function step(j, pos) j.from, j.fromAt = pos, os.time() end
local function onRoof(j, pos)
    local at = Tours[j.tour].pickup
    return H.flat(pos, at) <= J.land + 3.0 and math.abs(pos.z - at.z) <= J.height + 3.0 and GetEntitySpeed(j.heli) < 1.5
end

-- The tourists sit in the helicopter.
H.on('boarded', function(src, id)
    local j, pos = mineNow(src, id, 'pickup')
    if not j then return fail(pos) end
    if j.guest or not onRoof(j, pos) then return fail('err_far') end
    if tooFast(src, j, pos) then return fail('err_generic') end
    step(j, pos)
    j.stage, j.body = 'tour', GetVehicleBodyHealth(j.heli)
    send(j)
    return { ok = true }
end)

local function sees(p, pos, more)
    local radius, low, high = Window(p)
    return H.flat(pos, p.at) <= radius * more and pos.z >= low - 10.0 * more and pos.z <= high + 10.0 * more
end
-- Showing a landmark: the beginning, and the end some seconds later.
H.on('look', function(src, id, i)
    local j, pos = mineNow(src, id, 'tour')
    if not j then return fail(pos) end
    i = H.int(i, 1, #j.list)
    if not i or j.list[i].done then return fail('err_generic') end
    if not sees(Tours[j.tour].places[i], pos, 1.1) then return fail('err_far') end
    if j.guest and not sits(H.srcOf[j.guest.cid], j.heli) then return fail('err_guest') end
    if tooFast(src, j, pos) then return fail('err_generic') end
    j.look = { i = i, at = GetGameTimer() }
    for _, p in ipairs(aboard(j.heli)) do if p ~= src then TriggerClientEvent('rsg-helitours:client:look', p, j.net, j.tour, i, J.look) end end
    return { ok = true, seconds = J.look }
end)
H.on('lookDone', function(src, id, i)
    local j, pos = mineNow(src, id, 'tour')
    if not j then return fail(pos) end
    local look = j.look
    j.look = nil
    local took = look and GetGameTimer() - look.at or 0
    if not look or look.i ~= i or took < J.look * 1000 - 400 or took > J.look * 1000 + 10000 then return fail('err_generic') end
    if not sees(Tours[j.tour].places[i], pos, 1.4) then return fail('err_far') end
    step(j, pos)
    local body, c = GetVehicleBodyHealth(j.heli), j.list[i]
    c.done, c.right = true, j.body - body <= J.rough
    j.body = body
    if c.right then
        j.right = j.right + 1
        H.addName(Config.Name.right)
    else H.addName(-Config.Name.wrong) end
    H.save()
    if count(j) == #j.list then j.stage = j.guest and 'back' or 'drop' end
    send(j)
    return { ok = true, right = c.right }
end)

-- The tourists are back on their roof.
H.on('dropped', function(src, id)
    local j, pos = mineNow(src, id, 'drop')
    if not j then return fail(pos) end
    if not onRoof(j, pos) then return fail('err_far') end
    if tooFast(src, j, pos) then return fail('err_generic') end
    step(j, pos)
    j.stage = 'back'
    send(j)
    return { ok = true }
end)

H.on('heliBack', function(src, id)
    local j, pos = mineNow(src, id, 'back')
    if not j then return fail(pos) end
    local pad = Places.pads[j.spot]
    if H.flat(pos, pad) > J.back + 3.0 or math.abs(pos.z - pad.z) > 6.0 or GetEntitySpeed(j.heli) > 1.5 then return fail('err_far') end
    if tooFast(src, j, pos) then return fail('err_generic') end
    local part = count(j) / #j.list -- less than 1 only when a guest left early
    local earned = 0
    if j.guest then
        if j.guest.paid then earned = j.guest.price - Economy.Collect(j.guest.price, 'sales tax: helicopter tours') end
    else earned = math.floor(H.ticketPrice() * J.tourists * (H.d.luxury > 0 and 1 + Config.Upgrades.luxury.more or 1)) end
    H.d.safe = H.d.safe + earned
    j.stage, j.paidOut = 'done', true
    endTour(j)
    local wage, tip = pay(math.floor((J.base + J.perKm * j.km) * part + 0.5)), j.right > 0 and pay(J.tip * j.right) or 0
    H.note(j.name, 'tour', earned)
    if wage + tip > 0 and core:AddMoney(src, 'cash', wage + tip, 'job:helitours') then H.notify(src, 'tour_paid', 'success', wage, tip, j.right, #j.list) end
    if Config.Reputation and part == 1 then H.reputation(src, Config.Reputation.round, 'job_helitours') end
    H.log(Config.LogRounds, 'tour', src, 'Helicopter tour finished', 'success', { { name = 'Tour', value = Tours[j.tour].key }, { name = 'Guest', value = j.guest and j.guest.name or 'Tourists' },
        { name = 'Pay and tip', value = ('$%d + $%d'):format(wage, tip) }, { name = 'Calm', value = ('%d of %d'):format(j.right, #j.list) }, { name = 'For the safe', value = '$' .. earned } })
    return { ok = true }
end)

---------------------------------------------------------------- the clock
-- A guest who booked: pays when they and the pilot sit in the helicopter, and has to stay in it.
local function tickGuest(j, src, now)
    local g = j.guest
    local gsrc = H.srcOf[g.cid]
    if j.stage == 'heli' or j.stage == 'pickup' then
        if now - j.madeAt > Config.Booking.board then return endTour(j, 'guest_late') end
        if j.stage ~= 'pickup' or not sits(gsrc, j.heli) or GetPedInVehicleSeat(j.heli, -1) ~= GetPlayerPed(src) then return end
        if not core:RemoveMoney(gsrc, 'bank', g.price, 'service:helitours') then
            H.notify(gsrc, 'err_bank', 'error')
            return endTour(j, 'guest_poor')
        end
        g.paid, j.stage, j.body = true, 'tour', GetVehicleBodyHealth(j.heli)
        step(j, GetEntityCoords(j.heli))
        H.notify(gsrc, 'guest_paid', 'success', g.price)
        H.log(Config.LogBookings, 'guest', gsrc, 'Guest paid for a helicopter tour', 'info', { { name = 'Price', value = '$' .. g.price }, { name = 'Pilot', value = j.name } })
        send(j)
    elseif j.stage == 'tour' then
        if sits(gsrc, j.heli) then j.missing = nil return end
        j.missing = j.missing or now
        if now - j.missing > 60 then -- they do not come back: the price stays with the company
            g.gone, j.stage, j.look = true, 'back', nil
            H.notify(src, 'guest_gone', 'warn')
            send(j)
        end
    end
end
local function tick(j, now)
    if now - j.started > J.timeout then return endTour(j, 'tour_late') end
    local src = H.srcOf[j.cid]
    if src then j.alone = nil else
        j.alone = j.alone or now
        if now - j.alone > J.alone then endTour(j) end
        return
    end
    if not j.heli then return bringOut(j, src) end
    if not DoesEntityExist(j.heli) then return endTour(j, 'tour_lost', j.stage ~= 'heli') end
    if now - j.madeAt > 10 and GetVehicleEngineHealth(j.heli) <= 0 then return endTour(j, 'tour_lost', true) end
    if j.stage == 'heli' and GetPedInVehicleSeat(j.heli, -1) == GetPlayerPed(src) then
        j.stage = 'pickup'
        step(j, GetEntityCoords(j.heli))
        send(j)
    end
    if j.guest then tickGuest(j, src, now) end
end
CreateThread(function()
    while true do
        Wait(1000)
        local list, now = {}, os.time()
        for _, j in pairs(tours) do list[#list + 1] = j end
        for _, j in ipairs(list) do H.guard(tick, j, now) end
        for heli, since in pairs(left) do
            if not DoesEntityExist(heli) then left[heli] = nil
            elseif now - since > 5 and #aboard(heli) == 0 then
                left[heli] = nil
                remove(heli)
            elseif now - since > J.leftover then
                if GetResourceState('rsg-fuel') == 'started' then exports['rsg-fuel']:SetFuel(heli, 0) else Entity(heli).state:set('fuel', 0, true) end
            end
        end
    end
end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, j in pairs(tours) do
        if j.heli then left[j.heli] = 0 end
        refund(j)
        if j.stage == 'heli' or j.stage == 'pickup' then H.d.fuel = math.min(H.d.fuel + J.litres, H.tankRoom()) end
    end
    if next(tours) then H.save() end
    for heli in pairs(left) do if DoesEntityExist(heli) and #aboard(heli) == 0 then remove(heli) end end -- nobody falls out of the sky
end)
