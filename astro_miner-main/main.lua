-- main.lua (partial — integrate into your file where appropriate)

local Player = require("src.player")
local Crystal = require("src.crystal")
local Level = require("src.level")
local Enemy = require("src.enemy")   -- NEW

local currentLevelIndex = 1
local levelConfig = Level.get(currentLevelIndex)
local player
local crystals = {}
local enemies = {}   -- NEW
local background
local score = 0
local crystalsCollected = 0
local font

local lavaY = nil
local lavaSpeed = 0

function love.load()
    love.graphics.setDefaultFilter("nearest", "nearest")
    font = love.graphics.newFont(18)

    loadLevel(currentLevelIndex)
end

function loadLevel(index)
    levelConfig = Level.get(index)
    background = love.graphics.newImage(levelConfig.bg)
    player = Player.new(80, levelConfig.groundY - 128)
    player:setDrawOffset(8)
    player:setLevelGravity(levelConfig.gravity)

    -- crystals
    crystals = {}
    for _, pos in ipairs(levelConfig.crystalPositions or {}) do
        table.insert(crystals, Crystal.new(pos[1], pos[2], "assets/crystals/crystal_5_32x32_12f_20d_no_border.png"))
    end
    crystalsCollected = 0

    -- lava setup
    if levelConfig.lava and levelConfig.lava.enabled then
        lavaY = love.graphics.getHeight()
        lavaSpeed = levelConfig.lava.speed * 10
    else
        lavaY = nil
    end

    -- ENEMIES: spawn from levelConfig.enemies if present
    enemies = {}
    if levelConfig.enemies then
        for _, econf in ipairs(levelConfig.enemies) do
            -- econf.x is the spawn x; compute spawn y based on groundY and enemy height
            local enemyVisualHeight = 32 * 4  -- if enemy SCALE=4 and frame height 32 -> adjust if different
            local spawnY = (levelConfig.groundY or 445) - enemyVisualHeight * 0.8
            -- allow per-enemy override of y
            if econf.y then spawnY = econf.y - (enemyVisualHeight * 0.8) end
            table.insert(enemies, Enemy.new(econf.x, spawnY, econf.opts or {}))
        end
    else
        -- optional: spawn a default enemy for testing
        -- local spawnY = levelConfig.groundY - (32*4*0.8)
        -- table.insert(enemies, Enemy.new(520, spawnY, {patrolMin = 420, patrolMax = 700}))
    end
end

function love.update(dt)
    player:update(dt, levelConfig.groundY)

    -- crystals
    for _, c in ipairs(crystals) do
        c:update(dt)
        if c:checkCollect(player:getRect()) then
            score = score + c.points
            crystalsCollected = crystalsCollected + 1
        end
    end
    for i = #crystals, 1, -1 do
        if crystals[i].collected then table.remove(crystals, i) end
    end

    -- lava update (Level 3)
    if lavaY then
        lavaY = lavaY - lavaSpeed * dt
        local pr = player:getRect()
        if pr.y + pr.h >= lavaY then
            player.hearts = player.hearts - 1
            player.x = 80
            player.y = levelConfig.groundY - 128
            player.vx = 0
            player.vy = 0
            if player.hearts <= 0 then
                loadLevel(1)
                score = 0
            end
        end
    end

    -- ENEMIES: update and player-enemy interactions
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        e:update(dt, player, levelConfig.groundY)

        -- let player damage enemy when attacking (tryHitEnemy handles attack state)
        if player.tryHitEnemy then
            player:tryHitEnemy(e)
        end

        -- remove dead enemies (optional: keep for corpse animation)
        if e.dead then
            table.remove(enemies, i)
        end
    end

    -- check level completion
    if crystalsCollected >= levelConfig.crystalsRequired then
        local pr = player:getRect()
        if pr.x > (love.graphics.getWidth() - 140) then
            currentLevelIndex = currentLevelIndex + 1
            if currentLevelIndex > #Level.data then
                print("Game Complete! Final score:", score)
                loadLevel(1)
                score = 0
            else
                loadLevel(currentLevelIndex)
            end
        end
    end
end

function love.draw()
    -- draw background first
    if background then
        love.graphics.draw(background, 0, 0)
    else
        -- black background fallback
        love.graphics.clear(0, 0, 0)
    end

    -- draw crystals
    for _, c in ipairs(crystals) do
        c:draw()
    end

    -- draw player (ensure player exists)
    if player and player.draw then
        player:draw()
    else
        love.graphics.setColor(1,0,0,1)
        love.graphics.printf("Player missing or player:draw not defined", 10, 10, love.graphics.getWidth())
        love.graphics.setColor(1,1,1,1)
    end

    -- draw enemies
    for _, e in ipairs(enemies) do
        e:draw()
    end

    -- lava (if present) — simple red rect so you can see it
    if lavaY then
        love.graphics.setColor(1,0.3,0.1,0.9)
        love.graphics.rectangle("fill", 0, lavaY, love.graphics.getWidth(), love.graphics.getHeight() - lavaY)
        love.graphics.setColor(1,1,1,1)
    end

    -- HUD / debug info
    love.graphics.setFont(font)
    love.graphics.setColor(1,1,1,1)
    love.graphics.print("Score: "..tostring(score), 8, 8)
    love.graphics.print("Crystals: "..tostring(crystalsCollected).."/"..tostring(levelConfig.crystalsRequired), 8, 28)
    if player then
        love.graphics.print(string.format("Player x: %.1f y: %.1f vx: %.1f vy: %.1f hearts:%d",
            player.x or 0, player.y or 0, player.vx or 0, player.vy or 0, player.hearts or 0),
            8, 48)
    end
    love.graphics.print("Enemies: "..tostring(#enemies), 8, 80)

    -- Debug: draw collision boxes (toggle or leave temporarily)
    local DEBUG_DRAW = true
    if DEBUG_DRAW then
        love.graphics.setColor(1,0,0,0.5)
        if player and player.getRect then
            local pr = player:getRect()
            love.graphics.rectangle("line", pr.x, pr.y, pr.w, pr.h)
        end
        love.graphics.setColor(0,1,0,0.5)
        for _, e in ipairs(enemies) do
            local er = e:getRect()
            love.graphics.rectangle("line", er.x, er.y, er.w, er.h)
        end
        love.graphics.setColor(1,1,1,1)
    end
end