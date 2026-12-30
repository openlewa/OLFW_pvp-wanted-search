Config = {}

-- Outer search: short unseen escape, chase resumes only within 3 m of a cop or emergency vehicle.
Config.OuterEscapeSeconds = {
    [1] = 30,
    [2] = 45,
    [3] = 60,
    [4] = 75,
    [5] = 90,
}

-- Inner search around the last seen position: longer hide times.
Config.InnerEscapeSeconds = {
    [1] = 60,
    [2] = 80,
    [3] = 100,
    [4] = 150,
    [5] = 180,
}

-- GTA Online multiplayer wanted radii, used as the inner circle.
Config.InnerRadiusMetres = {
    [1] = 217.5,
    [2] = 341.25,
    [3] = 450.0,
    [4] = 645.0,
    [5] = 1275.0,
}

Config.OuterRadiusScale = 1.5
Config.OuterRespotMetres = 3.0
Config.SeeDistance = 150.0
Config.HeliSeeDistance = 750.0
Config.TickMs = 250
Config.GreyFlashMs = 1000
Config.EnableSearchHints = false
Config.SearchHintIntervalMs = 30000
Config.SearchHintOffsetMetres = 40.0
