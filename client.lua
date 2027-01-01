local lastSeen = nil
local unseenSince = nil
local lastFlashAt = 0
local lastHintAt = 0
local greyFlash = false

local function starIndex(stars)
    return math.min(math.max(stars, 1), 5)
end

local function isCopPed(ped)
    if not DoesEntityExist(ped) or IsPedAPlayer(ped) or IsPedDeadOrDying(ped, true) then
        return false
    end
    local pedType = GetPedType(ped)
    return pedType == 6 or pedType == 27 or IsPedInAnyPoliceVehicle(ped)
end

local function isEmergencyVehicle(vehicle)
    if vehicle == 0 or not DoesEntityExist(vehicle) then
        return false
    end
    if GetVehicleClass(vehicle) == 18 then
        return true
    end
    local driver = GetPedInVehicleSeat(vehicle, -1)
    return driver ~= 0 and isCopPed(driver)
end

local function copsSeePlayer(playerPed, playerCoords)
    local handle, ped = FindFirstPed()
    local success = true
    local seen = false

    while success do
        if isCopPed(ped) then
            local copCoords = GetEntityCoords(ped)
            local dist = #(playerCoords - copCoords)
            local limit = Config.SeeDistance
            if IsPedInAnyHeli(ped) or (IsPedInAnyVehicle(ped, false) and IsThisModelAHeli(GetEntityModel(GetVehiclePedIsIn(ped, false)))) then
                limit = Config.HeliSeeDistance
            end
            if dist <= limit and HasEntityClearLosToEntity(ped, playerPed, 17) then
                seen = true
                break
            end
        end
        success, ped = FindNextPed(handle)
    end
    EndFindPed(handle)
    return seen
end

local function passedCopOrEmergencyVehicle(playerCoords)
    local limit = Config.OuterRespotMetres or 3.0
    local handle, ped = FindFirstPed()
    local success = true

    while success do
        if isCopPed(ped) and #(playerCoords - GetEntityCoords(ped)) <= limit then
            EndFindPed(handle)
            return true
        end
        success, ped = FindNextPed(handle)
    end
    EndFindPed(handle)

    local vehicles = GetGamePool('CVehicle')
    for i = 1, #vehicles do
        local vehicle = vehicles[i]
        if isEmergencyVehicle(vehicle) and #(playerCoords - GetEntityCoords(vehicle)) <= limit then
            return true
        end
    end
    return false
end

local function pinSearch(coords)
    SetPlayerWantedCentrePosition(PlayerId(), coords.x, coords.y, coords.z, false, false)
end

local function anchorCoords()
    local anchor = LocalPlayer.state.pvpWantedSearchAnchor
    if type(anchor) ~= 'table' or not anchor.x then
        return nil
    end
    return vec3(anchor.x + 0.0, anchor.y + 0.0, anchor.z + 0.0)
end

local function clearSearchState()
    lastSeen = nil
    unseenSince = nil
    greyFlash = false
    SetFakeWantedLevel(0)
    LocalPlayer.state:set('pvpWantedSearchAnchor', nil, false)
end

local function searchBand(stars, playerCoords)
    if not lastSeen then
        return 'inner'
    end
    local inner = (Config.InnerRadiusMetres and Config.InnerRadiusMetres[starIndex(stars)]) or 217.5
    local outer = inner * (Config.OuterRadiusScale or 1.5)
    local dist = #(playerCoords - lastSeen)
    if dist <= inner then
        return 'inner'
    end
    if dist <= outer then
        return 'outer'
    end
    return 'beyond'
end

local function escapeSeconds(stars, insideInner)
    local index = starIndex(stars)
    if insideInner then
        return (Config.InnerEscapeSeconds and Config.InnerEscapeSeconds[index]) or 180
    end
    return (Config.OuterEscapeSeconds and Config.OuterEscapeSeconds[index]) or 90
end

CreateThread(function()
    while true do
        local playerId = PlayerId()
        local stars = GetPlayerWantedLevel(playerId)
        local now = GetGameTimer()

        if LocalPlayer.state.pvpStoreRobberyHold then
            Wait(250)
        elseif stars <= 0 then
            clearSearchState()
            Wait(500)
        else
            LocalPlayer.state:set('pvpWantedSearchEscaped', false, false)
            local ped = PlayerPedId()
            local coords = GetEntityCoords(ped)
            if not lastSeen then
                lastSeen = anchorCoords() or coords
            end

            local band = searchBand(stars, coords)
            local insideInner = band == 'inner'
            local spotted = false
            if insideInner then
                spotted = copsSeePlayer(ped, coords)
            else
                spotted = passedCopOrEmergencyVehicle(coords)
            end

            if spotted then
                lastSeen = coords
                unseenSince = nil
                greyFlash = false
                SetFakeWantedLevel(0)
                LocalPlayer.state:set('pvpWantedSearchAnchor', nil, false)
                pinSearch(coords)
            else
                if Config.EnableSearchHints and lastSeen and (now - lastHintAt) >= (Config.SearchHintIntervalMs or 30000) then
                    lastHintAt = now
                    -- math.random braucht ganzzahlige Grenzen (Lua 5.4/5.5): Nachkommastellen abschneiden
                    local offset = math.floor(Config.SearchHintOffsetMetres or 40.0)
                    lastSeen = vec3(
                        lastSeen.x + math.random(-offset, offset),
                        lastSeen.y + math.random(-offset, offset),
                        lastSeen.z
                    )
                end
                pinSearch(lastSeen)
                if not unseenSince then
                    unseenSince = now
                end
                if now - lastFlashAt >= (Config.GreyFlashMs or 1000) then
                    greyFlash = not greyFlash
                    lastFlashAt = now
                    if greyFlash then
                        SetFakeWantedLevel(stars)
                    else
                        SetFakeWantedLevel(0)
                    end
                end

                local escape = escapeSeconds(stars, insideInner)
                if (now - unseenSince) >= (escape * 1000) then
                    ClearPlayerWantedLevel(playerId)
                    LocalPlayer.state:set('pvpWantedSearchEscaped', true, false)
                    clearSearchState()
                end
            end

            Wait(Config.TickMs or 250)
        end
    end
end)
