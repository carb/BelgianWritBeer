local _, addon = ...

local function positive(value)
    return type(value) == "number" and value > 0 and value < math.huge
end

-- Multiply cached unit prices here. Providers return total copper for the requested quantity and age in days.
local function unitProvider(name, getPrice)
    return {
        name = name,
        quote = function(itemID, quantity)
            local unit, age = getPrice(itemID)
            if positive(unit) then
                return math.ceil(unit * quantity), age
            end
        end,
    }
end

function addon.auctionatorProvider(getAPI)
    return unitProvider("Auctionator", function(itemID)
        local api = getAPI()
        if not api or not api.GetAuctionPriceByItemID then return end
        local unit = api.GetAuctionPriceByItemID("BelgianWritBeer", itemID)
        local age
        if positive(unit) and api.GetAuctionAgeByItemID then
            age = api.GetAuctionAgeByItemID("BelgianWritBeer", itemID)
        end
        return unit, age
    end)
end

function addon.snapPriceProvider(getScan, now)
    return unitProvider("SnapPrice", function(itemID)
        local scan = getScan()
        if not scan or type(scan.prices) ~= "table" then return end
        local age
        if positive(scan.lastScan) then age = math.max(0, now() - scan.lastScan) / 86400 end
        return scan.prices[itemID], age
    end)
end

-- Reuse quotes for the same item and quantity during a refresh. When no fresh quote exists, keep the first priced quote for display.
function addon.priceSnapshot(providers, maxAge, logError)
    local quotes = {}
    return function(itemID, quantity)
        local key = itemID .. ":" .. quantity
        if quotes[key] ~= nil then return quotes[key] or nil end

        local best
        for _, provider in ipairs(providers) do
            local ok, total, age = pcall(provider.quote, itemID, quantity)
            if not ok then
                if not quotes[provider] then
                    logError(provider.name, total)
                    quotes[provider] = true
                end
            elseif positive(total) then
                local fresh = type(age) == "number" and age >= 0 and age <= maxAge
                local quote = { total = total, age = age, fresh = fresh, source = provider.name }
                best = best or quote
                if fresh then
                    best = quote
                    break
                end
            end
        end

        quotes[key] = best or false
        return best
    end
end
