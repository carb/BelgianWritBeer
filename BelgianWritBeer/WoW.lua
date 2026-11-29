local _, addon = ...

function addon.wowAdapter(api, regionMaps)
    local wow = {}

    function wow.position()
        local map = api.C_Map.GetBestMapForUnit("player")
        local fallback = map
        for _ = 1, 8 do
            if not map or map == 0 or regionMaps[map] then break end
            local info = api.C_Map.GetMapInfo(map)
            if not info then break end
            if info.mapType == 3 then fallback = map end
            map = info.parentMapID
        end
        if not regionMaps[map] then map = fallback end
        if not map then return end
        local vector = api.C_Map.GetPlayerMapPosition(map, "player")
        local info = api.C_Map.GetMapInfo(map)
        return {
            map = map, name = info and info.name,
            x = vector and vector.x, y = vector and vector.y,
            faction = api.UnitFactionGroup("player"),
        }
    end

    function wow.distance(a, b)
        if a.map ~= b.map or not (a.x and a.y and b.x and b.y) then return end
        local project = api.C_Map.GetWorldPosFromMapPos
        if not project or not api.CreateVector2D then return end
        local instanceA, p = project(a.map, api.CreateVector2D(a.x, a.y))
        local instanceB, q = project(b.map, api.CreateVector2D(b.x, b.y))
        if not p or not q or instanceA ~= instanceB then return end
        local dx, dy = p.x - q.x, p.y - q.y
        return math.sqrt(dx * dx + dy * dy)
    end

    function wow.resetAt(now)
        local calendar = api.C_DateAndTime
        local seconds = calendar and calendar.GetSecondsUntilDailyReset and calendar.GetSecondsUntilDailyReset()
        if (not seconds or seconds <= 0) and api.GetQuestResetTime then seconds = api.GetQuestResetTime() end
        if seconds and seconds > 0 then return now + seconds end
    end

    function wow.questCompleted(questID)
        return api.C_QuestLog.IsQuestFlaggedCompleted(questID) == true
    end

    function wow.auctionatorAPI()
        local auctionator = api.Auctionator
        return auctionator and auctionator.API and auctionator.API.v1
    end

    function wow.snapScan()
        local db = api.SnapPriceDB
        local realm, faction = api.GetRealmName(), api.UnitFactionGroup("player")
        if not realm or not faction or type(db) ~= "table" or type(db.realms) ~= "table" then return end
        return db.realms[realm .. " - " .. faction]
    end

    return wow
end
