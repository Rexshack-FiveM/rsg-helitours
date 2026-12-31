Config = {}

Config.AutoDatabase = true   -- create the tables on start (false: import sql/rsg-helitours.sql yourself)
Config.UseTarget = true      -- rsg-target; without it a marker and the E key are used
Config.DoorDistance = 2.5    -- metres from the door
Config.Reach = 2.2           -- metres from the things inside

-- The business. There is one. Prices are in dollars, before rsg-economy's multipliers and tax. Everything it earns is clean money.
Config.Price = 200000
Config.SellBack = 0.5        -- part of the price somebody gets back when selling it (upgrades and fuel are not paid back)
Config.MaxTeam = 8           -- pilots the owner can hire
Config.BlockedJobs = { 'police', 'ambulance' } -- whoever is working one of these cannot buy the company or fly for it. They can book a tour
Config.LeaveCommand = 'toursleave' -- walks out of the office when the door does not work (false for none)
Config.Upgrades = {
    sign = { price = 40000, more = 0.25 },    -- so many more tourists who come by themselves
    tank = { price = 40000, add = 600 },      -- room for so many more litres
    luxury = { price = 120000, more = 0.25 }, -- a better helicopter: tourists on a flown tour pay so much more
}

-- The fuel tank of the company, in litres. No fuel, no tours. The helicopter itself always starts with a full tank.
Config.Tank = { room = 600, start = 200 }
Config.Order = { count = 200, price = 2.5, minutes = 20 } -- litres in one delivery, dollars for one litre, how long it takes

-- Tourists who come by themselves and fly with the company's own pilots, whom nobody sees. How many depends on the good name (0 to 100).
Config.Trade = { minutes = 10, low = 1, high = 4, price = 40, litres = 10, safe = 50000 } -- tourists each time at 0 and at 100; dollars and litres for one; they stop when the safe holds this much
Config.Name = { start = 20, right = 1.0, wrong = 1.0, lose = 0.5, lost = 10 } -- a landmark shown with calm and with rough flying; what is lost each time (Trade.minutes) and for a crash

-- A tour flown by a player. Tourists wait on a roof, or players book it and get in at the heliport.
Config.Round = {
    tourists = 3,                      -- how many wait on the roof (the helicopter has three seats for them)
    base = 25, perKm = 6, tip = 4,     -- for the pilot: for the tour, for each km of the shortest way, and for each landmark after calm flying. Paid when the helicopter is back
    litres = 30,                       -- out of the company's tank
    max = 3,                           -- tours at the same time
    wait = 30, lostWait = 600,         -- seconds until the same pilot gets another tour; the same after losing the helicopter
    timeout = 2400, alone = 240,       -- seconds until the tour ends by itself; the same when the pilot is offline
    land = 25.0, height = 12.0,        -- metres from the place where the tourists wait, and metres higher or lower
    look = 6,                          -- seconds to show a landmark
    radius = 250.0, low = 15.0, high = 170.0, -- how close to a landmark, and how far above it at least and at most. A landmark can have its own (shared/places.lua)
    rough = 15,                        -- so much damage (of 1000) since the last landmark is rough flying: no tip for the next one
    back = 14.0,                       -- metres from the landing pad at the end
    maxSpeed = 95.0,                   -- metres a second; faster is refused and reported to rsg-anticheat
    model = 'maverick2', luxury = 'swift2', -- the game's own Higgins helicopter (Money Fronts); and the one of the upgrade
    plate = 'TOUR', fuel = 100,
    leftover = 600,                    -- a tour that ended in the air: seconds to land before the fuel runs out
}

-- Tours for players: booked at the reception or at the door. The price is taken when the guest sits in the helicopter; friends fly along for free.
Config.Booking = { enabled = true, price = 250, max = 5, minutes = 15, again = 60, board = 300 } -- open bookings; how long one waits for a pilot; seconds between two bookings of one player; seconds to get in

-- Needs rsg-reputation. false for none
Config.Reputation = { round = { citizen = 2 } }

Config.Blip = { sprite = 64, colour = 46, scale = 0.8 } -- everybody sees it. false for none
Config.BlipOwner = '%s (%s)' -- name on the map once it has an owner: the business, then the owner. false leaves the owner out

Config.LogRows = 30          -- lines of history on the page
Config.LogKeepDays = 30
Config.Ace = 'rsg.admin'
Config.TestCommand = 'helitours' -- staff: fuel, name, tour or release (false for none)

-- Discord (channel helitours of rsg-core)
Config.LogOwner = true       -- buying, selling, upgrades and team
Config.LogMoney = true       -- the safe and fuel
Config.LogRounds = true      -- flown tours
Config.LogBookings = true    -- tours that players book
Config.LogAdmin = true
