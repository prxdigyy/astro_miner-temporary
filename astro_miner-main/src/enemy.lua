-- src/enemy.lua
local Animation = require("src.animation")

local Enemy = {}
Enemy.__index = Enemy

-- FRAME: the crab sheet is 128x128 with 4x4 frames -> each frame = 32x32
local SPRITE_W, SPRITE_H = 32, 32
-- display scale: change this if you want the enemy larger/smaller on-screen
local SCALE = 4
local DRAW_W = SPRITE_W * SCALE
local DRAW_H = SPRITE_H * SCALE

-- If your crab sheet filename is different, replace the path below.
-- This example expects a single sheet with 16 frames (4x4 layout).
local crab_sheet = "assets/enemy/crab_128_16.png"

local anims = {
    idle = {file = crab_sheet, frames = 16, speed = 0.12},
    walk = {file = crab_sheet, frames = 16, speed = 0.08},
    attack = {file = crab_sheet, frames = 16, speed = 0.06},
    hurt = {file = crab_sheet, frames = 16, speed = 0.12},
    dead = {file = crab_sheet, frames = 16, speed = 0.12},
}

function Enemy.new(x, y, options)
    local self = setmetatable({}, Enemy)
    self.x = x
    self.y = y
    self.vx = 0
    self.vy = 0
    self.w = DRAW_W * 0.6
    self.h = DRAW_H * 0.8

    self.patrolMin = options and options.patrolMin or x - 150
    self.patrolMax = options and options.patrolMax or x + 150
    self.speed = options and options.speed or 80
    self.hp = options and options.hp or 3

    self.facingRight = true
    self.dead = false
    self.state = "idle"
    self.stateTimer = 0

    self.chaseRange = options and options.chaseRange or 220
    self.attackRange = options and options.attackRange or 48
    self.attackCooldown = options and options.attackCooldown or 1.0
    self._attackTimer = 0

    self.anim = {}
    for name, v in pairs(anims) do
        local ok, img = pcall(love.graphics.newImage, v.file)
        if not ok then
            img = love.graphics.newCanvas(SPRITE_W, SPRITE_H)
        end
        self.anim[name] = Animation.new(img, SPRITE_W, SPRITE_H, v.frames, v.speed)
    end

    return self
end

function Enemy:getRect()
    return { x = self.x, y = self.y, w = self.w, h = self.h }
end

function Enemy:takeDamage(amount)
    if self.dead then return end
    self.hp = self.hp - (amount or 1)
    self.state = "hurt"
    self.stateTimer = 0.3
    if self.hp <= 0 then
        self.dead = true
        self.state = "dead"
        self.stateTimer = 0
    end
end

local function rectsOverlap(a, b)
    return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

function Enemy:update(dt, player, groundY)
    if self.dead then
        self.anim.dead:update(dt)
        return
    end

    self._attackTimer = math.max(0, self._attackTimer - dt)
    self.stateTimer = math.max(0, self.stateTimer - dt)

    local px = player.x
    local py = player.y
    local dx = (px + player.w/2) - (self.x + self.w/2)
    local absdx = math.abs(dx)

    if self.state ~= "hurt" and self.state ~= "attack" then
        if absdx <= self.attackRange and math.abs(player.y - self.y) < 40 then
            self.state = "attack"
            self._attackTimer = 0
            self.vx = 0
        elseif absdx <= self.chaseRange then
            self.state = "chase"
        else
            self.state = "patrol"
        end
    end

    if self.state == "patrol" then
        if not self.vx or self.vx == 0 then
            self.vx = self.speed
            self.facingRight = true
        end
        if self.x < self.patrolMin then
            self.vx = self.speed
            self.facingRight = true
        elseif self.x > self.patrolMax then
            self.vx = -self.speed
            self.facingRight = false
        end

    elseif self.state == "chase" then
        if dx > 3 then
            self.vx = self.speed
            self.facingRight = true
        elseif dx < -3 then
            self.vx = -self.speed
            self.facingRight = false
        else
            self.vx = 0
        end

    elseif self.state == "attack" then
        self.vx = 0
        if self._attackTimer == 0 then
            self._attackTimer = self.attackCooldown
            local attackBox = {
                x = self.x + (self.facingRight and self.w or -40),
                y = self.y + self.h * 0.2,
                w = 40,
                h = self.h * 0.6
            }
            if rectsOverlap(attackBox, player:getRect()) then
                if player.takeDamage then
                    player:takeDamage(1)
                end
            end
        end

    elseif self.state == "hurt" then
        self.vx = 0
        if self.stateTimer <= 0 then
            self.state = "idle"
        end
    end

    self.x = self.x + (self.vx or 0) * dt

    if self.state == "patrol" or self.state == "chase" then
        self.anim.walk:update(dt)
    elseif self.state == "attack" then
        self.anim.attack:update(dt)
    elseif self.state == "hurt" then
        self.anim.hurt:update(dt)
    else
        self.anim.idle:update(dt)
    end
end

function Enemy:draw()
    local drawX = self.x
    local drawY = self.y - (DRAW_H - self.h)
    local flip = not self.facingRight
    local animToDraw = self.anim.idle
    if self.dead then
        animToDraw = self.anim.dead
    else
        if self.state == "patrol" or self.state == "chase" then
            animToDraw = self.anim.walk
        elseif self.state == "attack" then
            animToDraw = self.anim.attack
        elseif self.state == "hurt" then
            animToDraw = self.anim.hurt
        else
            animToDraw = self.anim.idle
        end
    end
    animToDraw:draw(drawX, drawY, SCALE, SCALE, flip)
end

return Enemy