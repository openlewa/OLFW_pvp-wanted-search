local lastSeen = nil
local unseenSince = nil
local lastFlashAt = 0
local greyFlash = false

local function isCopPed(ped)
    if not DoesEntityExist(ped) or IsPedAPlayer(ped) or IsPedDeadOrDying(ped, true) then
        return false
    end
    local pedType = GetPedType(ped)
    return pedType == 6 or pedType == 27 or IsPedInAnyPoliceVehicle(ped)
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
            local seen = copsSeePlayer(ped, coords)

            if seen then
                lastSeen = coords
                unseenSince = nil
                greyFlash = false
                SetFakeWantedLevel(0)
                LocalPlayer.state:set('pvpWantedSearchAnchor', nil, false)
                pinSearch(coords)
            else
                if not lastSeen then
                    lastSeen = anchorCoords() or coords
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

                local escape = (Config.EscapeSeconds and Config.EscapeSeconds[math.min(stars, 5)]) or 90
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
