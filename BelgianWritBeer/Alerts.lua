local _, addon = ...

function addon.newAlerts(config)
    local previousTown
    local episodeReset
    local alerts = {}

    function alerts.check(town, rows, now, resetAt)
        if not resetAt then return {} end
        local townKey = town and (town.map .. ":" .. town.name)
        if townKey == previousTown and episodeReset and now < episodeReset then return {} end
        previousTown, episodeReset = townKey, resetAt
        if not town then return {} end

        local picked = {}
        local hasCheap, fallback
        for _, row in ipairs(rows()) do
            local questID = row.writ.questID
            local notifiedUntil = config.notified[questID]
            if row.nearby and row.reachable and not row.done and row.price and row.price.fresh then
                local canNotify = not notifiedUntil or now >= notifiedUntil
                if row.price.net < config.maximumNet then
                    hasCheap = true
                    if canNotify then
                        picked[#picked + 1] = row
                        config.notified[questID] = resetAt
                        if #picked == config.limit then break end
                    end
                elseif canNotify and not fallback then
                    fallback = row
                end
            end
        end
        if not hasCheap and fallback then
            config.notified[fallback.writ.questID] = resetAt
            return { fallback }, true
        end
        return picked
    end

    return alerts
end
