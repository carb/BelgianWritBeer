local name, addon = ...
local events = CreateFrame("Frame")

local POLICY = { townRadius = 240, nearbyRadius = 700, maxAge = 3, maximumNet = 2500, limit = 5 }
local prefix = "|cffffc85a" .. name .. "|r "
local regions = {}
for _, writ in ipairs(addon.catalog) do
    if writ.destination then regions[writ.destination.map] = true end
end
for map in pairs(addon.towns) do regions[map] = true end

local wow = addon.wowAdapter(_G, regions)
local settings, character, alerts, view
local mailbox, pending
local providers = {
    addon.auctionatorProvider(wow.auctionatorAPI),
    addon.snapPriceProvider(wow.snapScan, GetServerTime),
}

local function say(message)
    DEFAULT_CHAT_FRAME:AddMessage(prefix .. message)
end

local function log(message)
    if not settings then return end
    local entries = settings.log
    entries[#entries + 1] = date("!%Y-%m-%d %H:%M:%S", GetServerTime()) .. " UTC  " .. tostring(message):sub(1, 450)
    if #entries > 60 then table.remove(entries, 1) end
end

local function trace(message)
    if settings.debug then log(message) end
end

local function guarded(stage, func, ...)
    local ok, errorMessage = pcall(func, ...)
    if not ok then log(stage .. ": " .. tostring(errorMessage)) end
end

local function priceSnapshot()
    return addon.priceSnapshot(providers, POLICY.maxAge, function(source, errorMessage)
        log(source .. ": " .. tostring(errorMessage))
    end)
end

local function dailyCompleted(questID, now)
    local expiry = character.completed[questID]
    return (expiry ~= nil and now < expiry) or wow.questCompleted(questID)
end

local function refresh(notify)
    if not character then return end
    local position = wow.position()
    local nearest = addon.nearestMailbox(addon.towns, position, wow.distance)
    local town = nearest and nearest.yards <= POLICY.townRadius and nearest or nil
    if mailbox and position and position.map == mailbox.map then
        mailbox.yards = wow.distance(position, mailbox)
        if not town then town = mailbox end
        if mailbox.yards and (not nearest or mailbox.yards < nearest.yards) then nearest = mailbox end
    end
    local now, rows = GetServerTime()
    local function regionalRows()
        if not rows then
            rows = addon.regionalRows(addon.catalog, position, town, {
                quote = priceSnapshot(),
                completed = function(questID) return dailyCompleted(questID, now) end,
                distance = wow.distance,
                nearbyRadius = POLICY.nearbyRadius,
            })
        end
        return rows
    end

    if notify then
        local canStop = not UnitOnTaxi("player") and not IsFlying()
        local picked, aboveLimit = alerts.check(canStop and town or nil, regionalRows, now, wow.resetAt(now))
        if town and rows then trace(town.name .. ": " .. #rows .. " regional, " .. #picked .. " announced") end
        for _, row in ipairs(picked) do
            local writ, price = row.writ, row.price
            local place = writ.destination
            local rate = price.net > 0 and (addon.efficiency(price) .. " rep/g") or addon.efficiency(price)
            local note = aboveLimit and (" (None below " .. math.floor(POLICY.maximumNet / 100) .. "s)") or ""
            say(string.format("%s ×%d → %s (%.1f, %.1f) · %s · %s%s",
                writ.name, writ.quantity, place.name, place.x * 100, place.y * 100, addon.netGold(price.net), rate, note))
        end
    end

    if view and view.visible() then
        view.render(position and position.name, regionalRows(),
            wow.auctionatorAPI() ~= nil or wow.snapScan() ~= nil, nearest)
    end
end

local function queueRefresh()
    if pending then return end
    pending = true
    C_Timer.After(1, function()
        pending = false
        guarded("refresh", refresh, true)
    end)
end

local function onSlash(input)
    local command, argument = input:lower():match("^%s*(%S*)%s*(.-)%s*$")
    if command == "" then
        view.toggle()
    elseif command == "debug" then
        settings.debug = not settings.debug
        say("Debug logging " .. (settings.debug and "on" or "off") .. ". Use /bwb log to read it.")
    elseif command == "log" then
        local entries = settings.log
        if #entries == 0 then say("No diagnostic entries.") end
        for i = math.max(1, #entries - 14), #entries do
            say((entries[i]:gsub("|", "||")))
        end
    elseif command == "price" and argument:match("^%d+$") and #argument <= 9 then
        local itemID = tonumber(argument)
        local quote = priceSnapshot()(itemID, 1)
        if quote then
            local age = type(quote.age) == "number" and string.format("%.1f days old", quote.age) or "age unknown"
            say(string.format("Item %d · %s · %s · %s", itemID, addon.money(quote.total), quote.source, age))
        else
            say("No cached price for item " .. argument .. ".")
        end
    else
        say("/bwb opens regional writs. /bwb debug, /bwb log, /bwb price <itemID> diagnose estimates.")
    end
end

local function initialize()
    BelgianWritBeerDB = BelgianWritBeerDB or {}
    BelgianWritBeerCharacterDB = BelgianWritBeerCharacterDB or {}
    settings, character = BelgianWritBeerDB, BelgianWritBeerCharacterDB
    settings.log = settings.log or {}
    character.completed = character.completed or {}
    character.notified = character.notified or {}
    local now = GetServerTime()
    for _, history in ipairs({ character.completed, character.notified }) do
        for questID, expires in pairs(history) do
            if expires <= now then history[questID] = nil end
        end
    end

    alerts = addon.newAlerts({
        maximumNet = POLICY.maximumNet, limit = POLICY.limit, notified = character.notified,
    })
    SLASH_BELGIANWRITBEER1 = "/bwb"
    SLASH_BELGIANWRITBEER2 = "/belgianwritbeer"
    SlashCmdList.BELGIANWRITBEER = function(input) guarded("slash command", onSlash, input) end
    view = addon.newView({
        settings = settings,
        refresh = function() guarded("panel refresh", refresh, false) end,
    })
    for _, event in ipairs({
        "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA",
        "QUEST_TURNED_IN", "QUEST_LOG_UPDATE", "MAIL_SHOW", "MAIL_CLOSED",
    }) do
        events:RegisterEvent(event)
    end
    C_Timer.NewTicker(4, function() guarded("location poll", refresh, true) end)
    trace("Initialized interface " .. tostring(select(4, GetBuildInfo())))
    queueRefresh()
end

local function onEvent(event, value)
    if event == "PLAYER_LOGIN" then
        initialize()
    elseif event == "QUEST_TURNED_IN" and addon.questIDs[value] then
        local now = GetServerTime()
        character.completed[value] = wow.resetAt(now)
        queueRefresh()
    elseif event == "MAIL_SHOW" then
        mailbox = wow.position()
        if mailbox then
            local subzone = GetSubZoneText()
            mailbox.name = subzone and subzone ~= "" and subzone or "Mailbox"
        end
        queueRefresh()
    elseif event == "MAIL_CLOSED" then
        mailbox = nil
        queueRefresh()
    elseif event ~= "QUEST_TURNED_IN" then
        queueRefresh()
    end
end

events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event, ...) guarded(event, onEvent, event, ...) end)
