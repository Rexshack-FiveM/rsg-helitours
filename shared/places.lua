-- From the game's own scripts am_mp_sb_heli_tours.c and fm_content_helitours_tour.c (Money Fronts), except where it says estimate.
Places = {
    door = vector3(-751.05, -1510.79, 3.99),              -- the door of Higgins Helitours
    outside = vector4(-752.75, -1510.71, 4.01, 358.6),    -- where somebody who comes out stands
    pads = { -- landing pads of the heliport
        vector4(-746.11, -1469.46, 4.5, 316.7), vector4(-724.73, -1444.46, 4.5, 141.1), vector4(-762.13, -1453.87, 4.5, 273.7), vector4(-721.42, -1473.29, 4.5, 97.6),
        vector4(-746.04, -1433.33, 4.5, 273.7), vector4(-700.74, -1447.70, 4.5, 97.6),
    },
}
-- The office inside. It comes with the game; rsg-ipl loads it (its module money_fronts). rsg-weedshop uses the same room with other furniture.
Room = {
    centre = vector3(-1160.49, -1538.93, -50.0), size = 14.0, -- metres from the centre that still are the office
    exit = vector3(-1164.40, -1541.34, -50.0), entry = 259.2, -- the way in and out
    seller = vector4(-1162.48, -1538.33, -50.0, 270.0),       -- who takes bookings
    sellerModels = { 's_f_y_airhostess_01', 's_m_m_pilot_01' }, -- the first one that exists
    laptop = 'm51_laptop_01c',                                -- the owner's laptop: found in the room by its model
    desk = vector3(-1158.10, -1540.50, -49.2),                -- where it is used when it is not found (estimate)
    sets = { on = { 'set_heli', 'set_heli_tint' }, off = { 'set_smoke', 'set_smoke_tint' } },
}
-- The five tours. pickup: the roof where the tourists of a tour wait, from the game. The landmarks are mostly the game's, but their places are
-- not in its scripts: at is an estimate of the middle of each. low and high (metres above at) and radius: instead of those in Config.Round.
-- key: the name in the locales (tour_<key>, place_<key>).
Tours = {
    { key = 'classic', pickup = vector3(584.04, 191.95, 136.21), places = {
        { key = 'ulsa', at = vector3(-1640.0, 195.0, 65.0) }, { key = 'dam', at = vector3(1662.0, -10.0, 172.0) }, { key = 'sisyphus', at = vector3(205.0, 1180.0, 227.0) },
        { key = 'backlot', at = vector3(-1120.0, -510.0, 38.0) }, { key = 'legion', at = vector3(195.0, -935.0, 32.0), high = 260.0 } } }, -- between tall buildings
    { key = 'coast', pickup = vector3(-427.33, -439.74, 50.58), places = {
        { key = 'pier', at = vector3(-1665.0, -1120.0, 20.0) }, { key = 'observatory', at = vector3(-430.0, 1110.0, 330.0) }, { key = 'bowl', at = vector3(685.0, 575.0, 132.0) },
        { key = 'golf', at = vector3(-1270.0, 75.0, 55.0) }, { key = 'vineyard', at = vector3(-1885.0, 2050.0, 142.0) } } },
    { key = 'stars', pickup = vector3(-1253.49, -842.93, 64.33), places = {
        { key = 'gym', at = vector3(-1205.0, -1570.0, 6.0) }, { key = 'casino', at = vector3(925.0, 45.0, 90.0) }, { key = 'tower', at = vector3(-75.0, -818.0, 310.0), low = -120.0 },
        { key = 'mansion', at = vector3(-1540.0, 110.0, 60.0) }, { key = 'sign', at = vector3(711.0, 1198.0, 345.0), low = -20.0 } } },
    { key = 'desert', pickup = vector3(-621.91, 168.77, 79.74), places = {
        { key = 'wind', at = vector3(2200.0, 1900.0, 110.0), high = 200.0 }, { key = 'palmer', at = vector3(2760.0, 1530.0, 40.0), low = 40.0, high = 220.0 }, { key = 'track', at = vector3(1080.0, 2380.0, 48.0) },
        { key = 'mine', at = vector3(-595.0, 2090.0, 132.0) }, { key = 'alamo', at = vector3(1300.0, 4200.0, 31.0), radius = 400.0 } } },
    { key = 'harbour', pickup = vector3(148.13, -1095.67, 48.16), places = {
        { key = 'jetsam', at = vector3(880.0, -3000.0, 10.0), low = 40.0 }, { key = 'arena', at = vector3(-320.0, -1960.0, 45.0), low = 30.0 }, { key = 'cityhall', at = vector3(-545.0, -205.0, 45.0), low = 20.0 },
        { key = 'kortz', at = vector3(-2250.0, 270.0, 178.0), low = 25.0 }, { key = 'mirror', at = vector3(1080.0, -650.0, 57.0) } } },
}
TouristModels = { 'a_m_m_tourist_01', 'a_f_m_tourist_01', 'a_f_y_tourist_01', 'a_f_y_tourist_02', 'a_m_y_hipster_01', 'a_f_y_hipster_02' }

-- How far and how high the helicopter has to be to show a landmark: radius, lowest and highest z.
function Window(p)
    local R = Config.Round
    return p.radius or R.radius, p.at.z + (p.low or R.low), p.at.z + (p.high or R.high)
end
