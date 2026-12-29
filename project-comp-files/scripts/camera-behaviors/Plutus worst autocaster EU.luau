-- Plutus worst auto caster EU

local Box = {}
Box.__index = Box
function Box.new(p, s, r)
    local self = setmetatable({}, Box)
    self.position = p; self.size = s; self.rotation = r
    self.vertexLocations = {}
    self.locals = {
        x = {position = Vec3.zeroVector, normal = Vec3.zeroVector, length = 0},
        y = {position = Vec3.zeroVector, normal = Vec3.zeroVector, length = 0},
        z = {position = Vec3.zeroVector, normal = Vec3.zeroVector, length = 0},
    }
    self:gen()
    return self
end
function Box:setPosition(p) self.position = p; self:gen() end
function Box:setSize(s) self.size = s; self:gen() end
function Box:setRotation(r) self.rotation = r; self:gen() end
function Box:gen()
    local sx, sy, sz = self.size.x / 2, self.size.y / 2, self.size.z / 2
    local v = {
        Vec3.new(sx, sy, sz), Vec3.new(sx, sy, -sz), Vec3.new(sx, -sy, sz), Vec3.new(sx, -sy, -sz),
        Vec3.new(-sx, sy, sz), Vec3.new(-sx, sy, -sz), Vec3.new(-sx, -sy, sz), Vec3.new(-sx, -sy, -sz),
    }
    for i = 1, #v do v[i] = self.rotation:rotateVector(v[i]) end
    for i = 1, #v do v[i] = Vec3.new(v[i].x + self.position.x, v[i].y + self.position.y, v[i].z + self.position.z) end
    self.vertexLocations = v
    self.locals.x.position = v[5] - v[1]
    self.locals.y.position = v[3] - v[1]
    self.locals.z.position = v[2] - v[1]
    for _, l in self.locals do l.normal = l.position:getSafeNormal(); l.length = l.position:length() end
end
function Box:checkPointIntersect(point)
    if not point then return false end
    local cp = (self.vertexLocations[1] + self.vertexLocations[8]) / 2
    local pv = point - cp
    return 2 * math.abs(Vec3.dot(pv, self.locals.x.normal)) <= self.locals.x.length
        and 2 * math.abs(Vec3.dot(pv, self.locals.y.normal)) <= self.locals.y.length
        and 2 * math.abs(Vec3.dot(pv, self.locals.z.normal)) <= self.locals.z.length
end
Box.empty = Box.new(Vec3.zeroVector, Vec3.zeroVector, Quat.identity)

local Util = {}
Util.TeamIndex = {NoTeam = -1, HomeTeam = 0, AwayTeam = 1}
function Util.getDist(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) end
function Util.getFrame(readLoc)
    local frames = getAllGameData()
    local idx = (readLoc or 0) + 1
    if idx >= 1 and idx <= #frames then return frames[idx] end
    return frames[1]
end
function Util.getFrameCount()
    local c = 1
    pcall(function() c = #getAllGameData() end)
    return c
end
function Util.isArenaBall(b)
    local j = b:toJson()
    local c1 = j:match('"color1"%s*:%s*(%b{})'); local c2 = j:match('"color2"%s*:%s*(%b{})')
    if not c1 or not c2 then return false end
    local function ok(s) for _, k in {"r","g","b","a"} do if tonumber(s:match('"'..k..'"%s*:%s*(%d+)')) ~= 255 then return false end end return true end
    return ok(c1) and ok(c2)
end
function Util.linearColorNormalized(c) return LinearColor.new(c.R / 255, c.G / 255, c.B / 255, 1) end
function Util.getDictSize(d) local i = 0; if not d then return 0 end; for _ in d do i = i + 1 end; return i end
function Util.getForward(a, b) return (b - a):normalize() end
function Util.lerp(a, b, t) if not a then return b end; if not b then return a end; return a * (1 - t) + b * t end
function Util.smoothstep(t) t = math.clamp(t, 0, 1); return t * t * (3 - 2 * t) end
function Util.easeOutCubic(t) t = math.clamp(t, 0, 1); return 1 - (1 - t) ^ 3 end
function Util.damp(cur, tgt, speed, dt) return cur + (tgt - cur) * (1 - math.exp(-speed * dt)) end
function Util.dampVec3(cur, tgt, speed, dt) return Vec3.lerp(cur, tgt, 1 - math.exp(-speed * dt)) end
function Util.dampQuat(cur, tgt, speed, dt) return Quat.slerp(cur, tgt, 1 - math.exp(-speed * dt)) end
function Util.removeRoll(rotation, upDir)
    local fwd = rotation:getForwardVector()
    local proj = fwd - upDir * fwd:dot(upDir)
    if proj:length() < 0.001 then return rotation end
    return Quat.fromXZ(proj:getSafeNormal(), upDir)
end
function Util.lookAt(from, to, up)
    local dir = (to - from):getSafeNormal()
    if dir:length() < 0.001 then return Quat.identity end
    return Quat.fromXZ(dir, up)
end
function Util.isDriftballHeld(b, br, players)
    local cd, cp = math.huge, nil
    for _, p in players do
        local root = p.root; local hp = p.head.position
        local lp = root.rotation:rotateVector(p.leftHand.position) + root.position
        local rp = root.rotation:rotateVector(p.rightHand.position) + root.position
        local d = math.min(Util.getDist(b.transform.position, hp), Util.getDist(b.transform.position, lp), Util.getDist(b.transform.position, rp))
        if d < cd then cd = d; cp = p end
    end
    return cd < br + 10 and cp or nil
end
function Util.deepStructureCopy(st, nt)
    local a = false; if typeof(st) ~= "table" then return a end
    for k, v in st do
        if nt[k] == nil then a = true; nt[k] = v
        elseif typeof(nt[k]) ~= typeof(v) then a = true; nt[k] = v
        elseif typeof(v) == "table" then if Util.deepStructureCopy(v, nt[k]) then a = true end end
    end; return a
end
function Util.deepStructureClean(st, nt)
    local a = false; if typeof(nt) ~= "table" then return a end
    for k in nt do if st[k] == nil then a = true; nt[k] = nil
    elseif typeof(nt[k]) == "table" then if Util.deepStructureClean(st[k], nt[k]) then a = true end end end; return a
end
function Util.initializeConfig(dc)
    local s = false
    if Util.deepStructureCopy(dc, config) then s = true end
    if Util.deepStructureClean(dc, config) then s = true end
    if s then saveConfig() end
end

local ParticleSystem = {vibrance = 1, particles = {}, replay = nil, speed = 1,
    Variant = {Embers = "embers", Rings = "rings", GoalRing = "goalring", Rocket = "rocket"}}
function ParticleSystem:create(pos, rot, sc, vel, col, var, life)
    local ok = false; for _, v in pairs(self.Variant) do if v == var then ok = true end end; if not ok then return end
    col = LinearColor.new(math.min(col.R * self.vibrance, 1), math.min(col.G * self.vibrance, 1), math.min(col.B * self.vibrance, 1), 1)
    table.insert(self.particles, {position = pos, rotation = rot, scale = sc, velocity = vel, color = col, variant = var, lifespan = life, aliveTime = life})
end
function ParticleSystem:tick()
    local i = 1
    while i <= #self.particles do
        local p = self.particles[i]; local playing = not self.replay or self.replay.isPlaying
        if playing then p.aliveTime = p.aliveTime - self.speed end
        if p.aliveTime < 0 then table.remove(self.particles, i)
        elseif p.scale < 0.01 then table.remove(self.particles, i)
        else
            if playing then
                if p.variant == self.Variant.Embers or p.variant == self.Variant.Rocket then
                    p.velocity = p.velocity - gravity.upDirection * 0.8 * self.speed
                    if p.variant ~= self.Variant.Rocket then p.velocity = p.velocity * (0.95 ^ self.speed) end
                end
                if p.variant == self.Variant.Embers then
                    local hit = camera:castRay(p.position, p.velocity + p.position)
                    if hit.successful then p.velocity = p.velocity - hit.normal * (2 * p.velocity:dot(hit.normal)) end
                end
                p.position = p.position + p.velocity * self.speed
                if p.variant == self.Variant.Embers or p.variant == self.Variant.Rings or p.variant == self.Variant.GoalRing then
                    p.scale = p.scale * ((p.aliveTime / p.lifespan) ^ self.speed)
                end
            end
            if p.variant == self.Variant.Embers or p.variant == self.Variant.Rocket then
                WorldDraw.drawLine(p.position, p.position - p.velocity, p.color.R, p.color.G, p.color.B, p.scale * 20, 0)
            end
            if p.variant == self.Variant.Rings then
                local r = (1 - p.aliveTime / p.lifespan) * 6000; local res = 90; local th = 2 * math.pi / res
                local prev = Vec3.new(r, 0, -40)
                for j = 1, res do
                    local curr = Vec3.new(r * math.cos(j * th), r * math.sin(j * th), -40)
                    WorldDraw.drawLine(p.rotation:rotateVector(prev) + p.position, p.rotation:rotateVector(curr) + p.position, p.color.R, p.color.G, p.color.B, p.scale * 90, 0)
                    prev = curr
                end
            end
            if p.variant == self.Variant.GoalRing then
                local ol = {Vec3.new(0,-248.905,-52.404),Vec3.new(0,-248.905,109.223),Vec3.new(0,-188.979,172.762),Vec3.new(0,188.979,172.762),Vec3.new(0,248.905,109.223),Vec3.new(0,248.905,-52.404)}
                for j = 1, 5 do WorldDraw.drawLine(p.rotation:rotateVector(ol[j])+p.position, p.rotation:rotateVector(ol[j+1])+p.position, p.color.R, p.color.G, p.color.B, p.scale*15, 0) end
            end
            i = i + 1
        end
    end
end

local Arena = {}; Arena.__index = Arena
function Arena.new(gm, readLoc)
    local self = setmetatable({}, Arena)
    self.readLocation = readLoc or 0; self.slotId = gm:getSlotId(); self.gamemode = gm; self.transform = gm.transform; self.players = {}
    local function mt(ti) return {teamIndex=ti, color=LinearColor.White, previousScore=0, score=0, scoreIncrease=false, previousRoundsWon=0, roundsWon=0, roundsWonIncrease=false, goal={position=Vec3.zeroVector, rotation=Quat.identity, box=Box.empty}, players={}, sizeChange=false, data={}} end
    self.home = mt(Util.TeamIndex.HomeTeam); self.away = mt(Util.TeamIndex.AwayTeam)
    self.playerSizeChange=false; self.instantUpdate=false; self.gracePeriodStartTime=0
    self.isOvertime=false; self.isKickoff=false; self.isGracePeriod=false
    self.lastIsGameActive=false; self.isGameActive=false
    self.gameTimeSeconds=0; self.lastGameTimeSeconds=0; self.actionTimerSeconds=0
    self.bestOfAmount=0; self.matchLengthSeconds=0; self.lastActionTimerSeconds=0
    return self
end
function Arena:getArenaBall()
    local frame = Util.getFrame(self.readLocation)
    local balls = frame.balls; local cd, cb = math.huge, nil
    for i in balls do local b = balls[i]; if not Util.isArenaBall(b) then continue end
        if not self.box:checkPointIntersect(b.transform.position) then continue end
        local d = Util.getDist(self.transform.position, b.transform.position); if d < cd then cd = d; cb = b end
    end; return cb
end
function Arena:getTeamColors()
    local tc = self.gamemode:getTeamColorsArray()
    if tc[1] and tc[1].primary then self.home.color = tc[1].primary end
    if tc[2] and tc[2].primary then self.away.color = tc[2].primary end
end
function Arena:tick()
    self.frame = Util.getFrame(self.readLocation); self:getTeamColors(); self.ball = self:getArenaBall()
    local now = os.clock()
    self.lastIsGameActive = self.isGameActive; self.isGameActive = self.gamemode:getIsGameRunning()
    if self.instantUpdate then self.lastIsGameActive = self.isGameActive end
    if not self.isKickoff and not self.lastIsGameActive and self.isGameActive then self.isKickoff = true end
    local isStarting = self.isGameActive and not self.lastIsGameActive
    if isStarting and self.home.roundsWon == 0 and self.away.roundsWon == 0 then self:onGameStart()
    elseif isStarting then self:onRoundStart() end
    local gtc = self.gamemode:getGameTimeComponent()
    self.matchLengthSeconds = self.gamemode:getNumberConfigVariable("matchlengthseconds")
    if gtc then
        if self.gameTimeSeconds and self.isGameActive then self.lastGameTimeSeconds = self.gameTimeSeconds
        elseif self.matchLengthSeconds then self.lastGameTimeSeconds = self.matchLengthSeconds else self.lastGameTimeSeconds = 0 end
        self.gameTimeSeconds = gtc:getTimeSeconds()
        self.lastActionTimerSeconds = self.actionTimerSeconds; self.actionTimerSeconds = gtc:getSecondaryTimeSeconds()
    else self.gameTimeSeconds = 0; self.lastGameTimeSeconds = 0; self.actionTimerSeconds = 0; self.lastActionTimerSeconds = 0 end
    if self.isGracePeriod and ((now - self.gracePeriodStartTime > 6 and self.actionTimerSeconds == 0) or not self.isGameActive) then self.isGracePeriod = false end
    if not isStarting and self.gameTimeSeconds > self.lastGameTimeSeconds and not self.isOvertime then self.isOvertime = true end
    self.home.previousRoundsWon = self.home.roundsWon; self.home.roundsWon = self.gamemode:getTeamRoundsWon(Util.TeamIndex.HomeTeam)
    self.away.previousRoundsWon = self.away.roundsWon; self.away.roundsWon = self.gamemode:getTeamRoundsWon(Util.TeamIndex.AwayTeam)
    if self.instantUpdate then self.home.previousRoundsWon = self.home.roundsWon; self.away.previousRoundsWon = self.away.roundsWon end
    self.home.roundsWonIncrease = self.home.roundsWon > self.home.previousRoundsWon; self.away.roundsWonIncrease = self.away.roundsWon > self.away.previousRoundsWon
    self.bestOfAmount = self.gamemode:getBoolConfigVariable("busebestof") and self.gamemode:getNumberConfigVariable("roundspermatch") or 0
    self.home.previousScore = self.home.score; self.home.score = self.gamemode:getTeamScore(Util.TeamIndex.HomeTeam)
    self.away.previousScore = self.away.score; self.away.score = self.gamemode:getTeamScore(Util.TeamIndex.AwayTeam)
    if self.instantUpdate or isStarting then self.home.previousScore = self.home.score; self.away.previousScore = self.away.score; self.lastGameTimeSeconds = self.gameTimeSeconds end
    self.home.scoreIncrease = self.home.score > self.home.previousScore; self.away.scoreIncrease = self.away.score > self.away.previousScore
    if self.home.scoreIncrease or self.away.scoreIncrease then self.gracePeriodStartTime = os.clock(); self.isGracePeriod = true end
    if not self.isGameActive and self.lastIsGameActive then self:onRoundEnd() end
    self:setTeams(); if self.instantUpdate then self.instantUpdate = false end
end
function Arena:onGameStart() self:onRoundStart() end
function Arena:onRoundStart() self.isOvertime = false; self.home.score = 0; self.home.previousScore = 0; self.away.score = 0; self.away.previousScore = 0 end
function Arena:onRoundEnd() end
function Arena:setTeams()
    local frame = Util.getFrame(self.readLocation)
    local th, ta = {}, {}
    for _, p in frame.players do if p.teamIndex == Util.TeamIndex.NoTeam then continue end
        if not self.box:checkPointIntersect(p.root.position) then continue end
        if p.teamIndex == Util.TeamIndex.HomeTeam then table.insert(th, p) elseif p.teamIndex == Util.TeamIndex.AwayTeam then table.insert(ta, p) end
    end
    self.home.sizeChange = #self.home.players ~= #th; self.away.sizeChange = #self.away.players ~= #ta
    self.playerSizeChange = self.home.sizeChange or self.away.sizeChange; self.home.players = th; self.away.players = ta
    local all = {}; for _, p in th do table.insert(all, p) end; for _, p in ta do table.insert(all, p) end; self.players = all
end

local InputSystem = {}
function InputSystem.decodeKeybinds(str)
    local kb = {}; if not str or str == "" then return kb end
    for fe in str:gmatch("{(.-:{.-}})}") do local key, content = fe:match("(.-):{(.*)}"); if not key or not content then continue end
        local entry = {}; entry.primary = Input.Key[content:match('primary:"([^"]+)"')]
        if not entry.primary then entry.primary = Input.Gamepad[content:match('primary:"([^"]+)"')] end
        local mc = content:match("modifiers:{(.-)}") or ""; entry.modifiers = {}
        for mod in mc:gmatch('"([^"]+)"') do local mk = Input.Key[mod] or Input.Gamepad[mod]; if mk then table.insert(entry.modifiers, mk) end end
        kb[key] = entry end; return kb
end
function InputSystem.ci(n, b, e)
    if not b then return {name = n, hotkey = Input.Key.F1, modifiers = {}, editable = e ~= false} end
    return {name = n, hotkey = b.primary, modifiers = b.modifiers or {}, editable = e ~= false}
end
function InputSystem.getKey(key)
    local r = {down = false, held = false, up = false}; if not key or not key.hotkey then return r end
    if key.modifiers and #key.modifiers > 0 then for _, k in key.modifiers do if not Input.getKeyDown(k) and not Input.getKey(k) then return r end end end
    r.down = Input.getKeyDown(key.hotkey); r.held = Input.getKey(key.hotkey); r.up = Input.getKeyUp(key.hotkey); return r
end
function InputSystem.getAnalog(key)
    if not key or not key.hotkey then return 0 end
    if key.modifiers then for _, k in key.modifiers do if not Input.getKeyDown(k) and not Input.getKey(k) then return 0 end end end
    return Input.getAnalog(key.hotkey)
end

Util.initializeConfig({
    baseFOV = 90, camSmoothSpeed = 8, camDistBase = 220, camHeightBase = 120,
    camDistMin = 0, camDistMax = 1500,
    camHeightMin = 0, camHeightMax = 1000,
    camDistSpeedBonus = 120, camHeightSpeedBonus = 60,
    camDistSpreadBonus = 80, camHeightSpreadBonus = 45,
    camDistGoalPenalty = 60, camHeightGoalBonus = 30,
    orbitBias = 0.6, leadAmount = 0.4,
    collisionAvoidEnabled = true,
    collisionAvoidStrength = 1.0,
    collisionAvoidRadius = 80,
    playerRayEnabled = true,
    playerRayStrength = 1.2,
    playerRayOffsetUp = 25.0,
    firstPersonFOV = 110, thirdPersonRadius = 80, thirdPersonHeight = 35,
    dribbleFirstPerson = true, dribbleHoldTime = 1.0, dribbleLookDirection = 1,
    goalExplosionStyle = 1, goalExplosionEmbers = 250,
    goalCamEnabled = true, goalCamDuration = 2.8,
    goalCamDistance = 280, goalCamHeight = 90,
    blackHoleDuration = 6.0,
    ballTrailEnabled = true, ballOutlineEnabled = true,
    possessionMarkerEnabled = true,
    ballImpactEnabled = true,
    cameraShakeEnabled = true,
    predictorEnabled = true,
    vibrance = 2, particleSimSpeed = 1,
    startAnimDuration = 4.0,
    followFOV = 100, followPositionSmoothing = 0.1, followRadius = 20,
    overviewOffsets = {
        _3v3 = {{position=Vec3.new(1300,-2200,950), rotation=Quat.fromEuler(0,-20,60)},{position=Vec3.new(1000,0,1000), rotation=Quat.fromEuler(0,-35,0)},{position=Vec3.new(1300,2200,950), rotation=Quat.fromEuler(0,-20,-60)}},
        _4v4 = {{position=Vec3.new(1055,-2600,540), rotation=Quat.fromEuler(0,-7.5,30)},{position=Vec3.new(2935,0,65), rotation=Quat.fromEuler(0,5,0)},{position=Vec3.new(3390,2595,215), rotation=Quat.fromEuler(0,-7.5,-105)}},
        _driftblitz = {{position=Vec3.new(795,-3565,1140), rotation=Quat.fromEuler(0,-20,60)},{position=Vec3.new(3585,-1670,40), rotation=Quat.fromEuler(0,0,50)},{position=Vec3.new(4500,3135,620), rotation=Quat.fromEuler(0,-15,-90)}},
        _zdrift = {{position=Vec3.new(5425,-3355,1445), rotation=Quat.fromEuler(0,-15,75)},{position=Vec3.new(8845,0,630), rotation=Quat.fromEuler(0,5,-180)},{position=Vec3.new(4915,1560,1640), rotation=Quat.fromEuler(0,-8.5,-170)}},
    },
    dataSource = 0,
    keyboardKeybinds = "", gamepadKeybinds = "",
    showDebug = false,
    clipHomeGoals = false, clipAwayGoals = false, goalCount = 0,
    replaySpeedOffset = 0.0,
})

local GOAL_STYLES = {"Classic", "Supernova", "Electric", "Confetti", "Black Hole"}
local LOOK_DIR_NAMES = {"Head", "Body Forward", "Ball Direction"}

local CameraMode = {AutoCast = 1, FreeCam = 2, FirstPerson = 3, ThirdPerson = 4}
local MODE_NAMES = {[1]="AUTO-CAST",[2]="FREE-CAM",[3]="FIRST-PERSON",[4]="THIRD-PERSON"}
local centerBoxSize = Vec3.new(50, 50, 125)
local deltaTime, totalTime, readLocation, loadTime = 0, 0, 0, 0

local camPos = Vec3.new(0,0,500); local camRot = Quat.fromEuler(0,-30,0); local camFOV = config.baseFOV
local camShake = Vec3.zeroVector; local shakeIntensity, shakeTimer = 0, 0
local rotEuler = Vec3.zeroVector; local gravChaser = gravity.upRotation; local persGravUp = gravity.upRotation
local curMode = CameraMode.AutoCast
local curTarget, lockedPlayer = nil, nil; local isLocked = false; local switchTimer = 0; local switchCooldown = 1.2; local curPlayerIdx = 1
local ball = nil; local prevBallVel, prevBallPos = Vec3.zeroVector, Vec3.zeroVector
local smoothBallPos = Vec3.zeroVector; local smoothBallVel = Vec3.zeroVector
local ballTrail, trailTimer = {}, 0
local possession = {player = nil, timer = 0, team = -1}
local dribbleTimer = 0; local isDribbling = false; local dribbleCommentShown = false
local goalCamTimer = 0; local goalCamTarget = nil; local goalCamPos = Vec3.zeroVector; local goalCamRot = Quat.identity
local preGoalMode = nil; local goalFlashTimer, goalFlashColor = 0, LinearColor.White
local blackHoleEffects = {}

local startAnimActive = false; local startAnimTimer = 0; local startAnimFirstFrame = true
local startAnimAngleStart = 0; local startAnimDone = false
local kickoffParticlePending = false; local kickoffParticleFired = false
local kickoffConfirmed = false; local kickoffConfirmTimer = 0; local kickoffConfirmRequired = 0.8
local kickoffBallInCenterFrames = 0; local kickoffBallInCenterRequired = 5
local postStartOrbitActive = false; local postStartOrbitTimer = 0
local postStartOrbitDuration = 3.0; local postStartOrbitAngleStart = 0
local START_ORBIT_SPEED = 0.5
local lastGoalTime = -99; local roundStartCooldownRequired = 3.5

local autoDist, autoHeight = config.camDistBase, config.camHeightBase
local orbitAngle = 0; local orbitAngleVel = 0; local lastImpactTime = 0
local lastShotPlayer = nil; local lastShotTime = 0
local lastBallHolder = nil; local lastBallHolderTeam = -1; local lastBallHolderTime = 0
local speedIdx = 2; local speedGears = {5, 12, 25, 50}
local arenas, selectedArena, arenaIdx, arenaKeys = nil, nil, 0, {}
local cachedGMCount = 0
local followCam = nil; local followId = "dennssen.followpluss"; local followTick = nil
local playerFollow = false; local followPlussVersion = ""

local collisionOffset   = Vec3.zeroVector
local collisionVelocity = Vec3.zeroVector
local collisionDebugHit = false
local collisionDebugDist = 0

local playerRayDebugHit    = false
local playerRayDebugDist   = 0
local playerRayOffset      = Vec3.zeroVector
local playerRayVelocity    = Vec3.zeroVector

local finalCamPos = Vec3.zeroVector; local finalCamRot = Quat.identity; local finalCamFOV = 90
local goalCount = config.goalCount or 0

local defKB = {
    mode1={primary=Input.Key.One,modifiers={}}, mode2={primary=Input.Key.Two,modifiers={}},
    mode3={primary=Input.Key.Three,modifiers={}}, mode4={primary=Input.Key.Four,modifiers={}},
    nextP={primary=Input.Key.D,modifiers={}}, prevP={primary=Input.Key.A,modifiers={}},
    lock={primary=Input.Key.L,modifiers={}},
    trail={primary=Input.Key.T,modifiers={}}, outline={primary=Input.Key.B,modifiers={}},
    marker={primary=Input.Key.J,modifiers={}}, debug={primary=Input.Key.X,modifiers={}},
    arena={primary=Input.Key.Enter,modifiers={}},
    nxtA={primary=Input.Key.E,modifiers={}}, prvA={primary=Input.Key.Q,modifiers={}},
    ov1={primary=Input.Key.Seven,modifiers={}}, ov2={primary=Input.Key.Eight,modifiers={}}, ov3={primary=Input.Key.Nine,modifiers={}},
    fwd={primary=Input.Key.W,modifiers={}}, bwd={primary=Input.Key.S,modifiers={}},
    lft={primary=Input.Key.A,modifiers={}}, rgt={primary=Input.Key.D,modifiers={}},
    up={primary=Input.Key.R,modifiers={}}, dn={primary=Input.Key.F,modifiers={}},
    look={primary=Input.Key.RightMouseButton,modifiers={}},
    spdUp={primary=Input.Key.LeftShift,modifiers={}}, spdDn={primary=Input.Key.LeftControl,modifiers={}},
    fovR={primary=Input.Key.MiddleMouseButton,modifiers={}},
}
local defGP = {
    mY={primary=Input.Gamepad.LeftY,modifiers={}}, mX={primary=Input.Gamepad.LeftX,modifiers={}},
    lY={primary=Input.Gamepad.RightY,modifiers={}}, lX={primary=Input.Gamepad.RightX,modifiers={}},
    nxtP={primary=Input.Gamepad.RightShoulder,modifiers={}}, prvP={primary=Input.Gamepad.LeftShoulder,modifiers={}},
    up={primary=Input.Gamepad.RightTrigger,modifiers={}}, dn={primary=Input.Gamepad.LeftTrigger,modifiers={}},
    arena={primary=Input.Gamepad.Special_Right,modifiers={}},
    nxtA={primary=Input.Gamepad.DPad_Right,modifiers={}}, prvA={primary=Input.Gamepad.DPad_Left,modifiers={}},
    zIn={primary=Input.Gamepad.DPad_Up,modifiers={}}, zOut={primary=Input.Gamepad.DPad_Down,modifiers={}},
}
local kbB = InputSystem.decodeKeybinds(config.keyboardKeybinds); if Util.getDictSize(kbB)==0 then kbB=defKB end
local gpB = InputSystem.decodeKeybinds(config.gamepadKeybinds); if Util.getDictSize(gpB)==0 then gpB=defGP end
local KB, GP = {}, {}
for k,v in defKB do KB[k]=InputSystem.ci(k, kbB[k] or v) end
for k,v in defGP do GP[k]=InputSystem.ci(k, gpB[k] or v, k=="mY" or k=="mX" or k=="lY" or k=="lX") end

local function gUp() if gravity.strength > 0 then persGravUp = gravity.upRotation end; return persGravUp end
local function upDir() if selectedArena then return selectedArena.transform.rotation:getUpVector() end; return Vec3.new(0,0,1) end

local function closestPlayer(players, pos, maxD)
    local cd, cp = maxD or math.huge, nil
    for _, p in players do
        local root = p.root; local hp = p.head.position
        local lp = root.rotation:rotateVector(p.leftHand.position) + root.position
        local rp = root.rotation:rotateVector(p.rightHand.position) + root.position
        local d = math.min(Util.getDist(pos,hp), Util.getDist(pos,lp), Util.getDist(pos,rp))
        if d < cd then cd = d; cp = p end
    end; return cp, cd
end

local function refreshPlayer(target)
    if not target or not selectedArena then return target end
    for _, p in selectedArena.players do if p.playerId == target.playerId then return p end end; return nil
end

local function getEffectiveAutoCastDt(dt)
    if readLocation > 0 then return dt * math.max(0.05, 1.0 + (config.replaySpeedOffset or 0.0)) end
    return dt
end
local function getEffectiveParticleSpeed()
    if readLocation > 0 then return math.max(0.05, config.particleSimSpeed + (config.replaySpeedOffset or 0.0)) end
    return config.particleSimSpeed
end

local function fullKickoffReset()
    kickoffConfirmed=false; kickoffConfirmTimer=0; kickoffBallInCenterFrames=0
    kickoffParticlePending=false; kickoffParticleFired=false
    startAnimActive=false; startAnimTimer=0; startAnimFirstFrame=true; startAnimDone=false
    postStartOrbitActive=false; postStartOrbitTimer=0
    if selectedArena then selectedArena.isKickoff=false end
end

local setupOV
local function makeAT(tn, hR, aR, bS, bO, cO, gS, gO, ovK)
    local AT = {}; AT.__index = AT; setmetatable(AT, {__index = Arena}); AT.hRO=hR; AT.aRO=aR; AT.bS=bS; AT.bO=bO; AT.cO=cO; AT.gS=gS; AT.gO=gO
    function AT.new(gm) local self=Arena.new(gm, readLocation); setmetatable(self, AT); self.type=tn; local n=self.slotId; if n:find("TKB") then n=n:gsub("TKB","") end; self.name=n; self.home.data={overview={}}; self.away.data={overview={}}; self:setupDim(); setupOV(self, ovK); return self end
    function AT:isPointOnHomeSide(pt) return (self.transform.rotation * AT.hRO):getForwardVector():dot(Util.getForward(self.transform.position, pt)) >= 0 end
    function AT:setupDim()
        self.box = Box.new(self.transform.position + self.transform.rotation:rotateVector(AT.bO), AT.bS, self.transform.rotation)
        self.centerBox = Box.new(self.transform.position + self.transform.rotation:rotateVector(AT.cO), centerBoxSize, self.transform.rotation)
        for _, ti in {Util.TeamIndex.HomeTeam, Util.TeamIndex.AwayTeam} do
            local rOff = ti==Util.TeamIndex.HomeTeam and AT.hRO or AT.aRO
            local tRot = self.transform.rotation * rOff
            local gPos = self.transform.position + tRot:rotateVector(AT.gO)
            local gRot = self.transform.rotation * rOff:inverse()
            local team = ti==Util.TeamIndex.HomeTeam and self.home or self.away
            team.goal = {position=gPos, rotation=gRot, box=Box.new(gPos, AT.gS, gRot)}
        end
    end
    function AT:getTeamRotation(ti) if ti==Util.TeamIndex.HomeTeam then return self.transform.rotation*AT.hRO elseif ti==Util.TeamIndex.AwayTeam then return self.transform.rotation*AT.aRO end; return Quat.identity end
    return AT
end
local A3 = makeAT("3v3", Quat.fromEuler(0,0,90), Quat.fromEuler(0,0,-90), Vec3.new(5100,6750,1440), Vec3.new(0,0,650), Vec3.new(0,0,300), Vec3.new(150,500,225), Vec3.new(3250,0,175), "_3v3")
local A4 = makeAT("4v4", Quat.fromEuler(0,0,90), Quat.fromEuler(0,0,-90), Vec3.new(6110,8400,1490), Vec3.new(0,0,600), Vec3.new(0,0,250), Vec3.new(220,450,225), Vec3.new(4050,0,175), "_4v4")
local DB = makeAT("driftblitz", Quat.fromEuler(0,0,90), Quat.fromEuler(0,0,-90), Vec3.new(7270,11825,1440), Vec3.new(0,0,740), Vec3.new(0,0,100), Vec3.new(100,890,300), Vec3.new(5295,0,175), "_driftblitz")
local ZD = makeAT("zdrift", Quat.fromEuler(0,0,90), Quat.fromEuler(0,0,-90), Vec3.new(7180,17800,1710), Vec3.new(0,0,880), Vec3.new(0,0,500), Vec3.new(600,600,600), Vec3.new(8200,0,585), "_zdrift")

setupOV = function(arena, key)
    arena.home.data.overview={}; arena.away.data.overview={}
    local of = config.overviewOffsets[key]; if not of then return end
    for _, ov2 in of do
        local hR = arena:getTeamRotation(Util.TeamIndex.HomeTeam); local aR = arena:getTeamRotation(Util.TeamIndex.AwayTeam)
        table.insert(arena.home.data.overview, {position=arena.transform.position+hR:rotateVector(ov2.position), rotation=hR*ov2.rotation})
        table.insert(arena.away.data.overview, {position=arena.transform.position+aR:rotateVector(ov2.position), rotation=aR*ov2.rotation})
    end
end

local function getArenas()
    local r = {}
    for _, gm in SpectatorGamemodes.listGamemodes() do
        local id = gm:getSlotId(); local a = nil
        if id:find("TKB") and not id:find("Driftplex") and not id:find("Full") and not id:find("Playground") then a=A3.new(gm)
        elseif id:find("Soccer") then a=DB.new(gm)
        elseif (id:find("Jakeball") or id:find("Driftball")) or (id:find("TKB") and id:find("Driftplex") and not id:find("Full")) or (id:find("Beta") or id:find("Gamma") or id:find("Alpha")) then a=A4.new(gm)
        elseif id:find("ZDrift") then a=ZD.new(gm) end
        if a then r[a.name]=a end
    end; return r
end

local function getClosest(pos)
    if not arenas then return nil end
    for _,a in arenas do if a.box and a.box:checkPointIntersect(pos) then return a end end
    local best,bd=nil,math.huge
    for _,a in arenas do local d=Util.getDist(pos,a.transform.position); if d<bd then bd=d; best=a end end; return best
end

local function selectArena(a)
    if not a then return end
    if selectedArena and a.name~=selectedArena.name then
        curTarget=nil; possession.player=nil; ballTrail={}; goalCamTimer=0
        isDribbling=false; dribbleTimer=0; dribbleCommentShown=false
        orbitAngle=0; orbitAngleVel=0; lastBallHolder=nil; lastShotPlayer=nil
        blackHoleEffects={}
        collisionOffset=Vec3.zeroVector; collisionVelocity=Vec3.zeroVector
        playerRayOffset=Vec3.zeroVector; playerRayVelocity=Vec3.zeroVector
        lastGoalTime=-99; fullKickoffReset()
    end
    a.instantUpdate=true; selectedArena=a
    for i,k in ipairs(arenaKeys) do if k==a.name then arenaIdx=i; break end end
end

local function cycleArena(dir)
    if not arenas or #arenaKeys==0 then return end
    arenaIdx=arenaIdx+dir
    if arenaIdx<1 then arenaIdx=#arenaKeys end; if arenaIdx>#arenaKeys then arenaIdx=1 end
    local k=arenaKeys[arenaIdx]; if k and arenas[k] then selectArena(arenas[k]) end
end

local function updatePossession(players, bp, dt)
    if not ball then possession.player=nil; dribbleTimer=0; isDribbling=false; dribbleCommentShown=false; return end
    local h = Util.isDriftballHeld(ball, 17, players)
    if not h then local cp = closestPlayer(players, bp, 70); if cp then h = cp end end
    if h then
        lastShotPlayer=h; lastShotTime=totalTime
        if lastBallHolder and lastBallHolder.playerId~=h.playerId and lastBallHolderTeam==h.teamIndex then lastBallHolder=h; lastBallHolderTeam=h.teamIndex; lastBallHolderTime=totalTime end
        if not lastBallHolder or lastBallHolder.playerId~=h.playerId then lastBallHolder=h; lastBallHolderTeam=h.teamIndex; lastBallHolderTime=totalTime end
        if possession.player and possession.player.playerId==h.playerId then possession.timer=possession.timer+dt; dribbleTimer=dribbleTimer+dt
        else possession.player=h; possession.timer=0; possession.team=h.teamIndex; dribbleTimer=0; dribbleCommentShown=false end
    else
        possession.timer=math.max(0, possession.timer-dt*3); dribbleTimer=math.max(0, dribbleTimer-dt*4)
        if possession.timer<=0 then possession.player=nil end
    end
    if dribbleTimer>=config.dribbleHoldTime and possession.player then isDribbling=true
    elseif dribbleTimer<0.2 then isDribbling=false; dribbleCommentShown=false end
end

local function checkImpact(bp, bv)
    if not config.ballImpactEnabled or not ball or totalTime-lastImpactTime<0.5 then return end
    local vc=Util.getDist(bv, prevBallVel); if vc<700 then return end
    if bv:length()<100 and prevBallVel:length()<100 then return end
    local hit=camera:castRay(prevBallPos, bp); local ip, inorm=bp, Vec3.new(0,0,1)
    if hit.successful then ip=hit.position; inorm=hit.normal end
    local tangent=Vec3.new(1,0,0); if math.abs(inorm:dot(tangent))>0.95 then tangent=Vec3.new(0,1,0) end
    local right=inorm:cross(tangent):getSafeNormal(); local fwd=right:cross(inorm):getSafeNormal()
    local surfRot=Quat.fromXZ(fwd, inorm); local intensity=math.clamp(vc/3000, 0, 1)
    local col=LinearColor.new(Util.lerp(0.5,1,intensity), Util.lerp(0.7,0.9,intensity), Util.lerp(1,0.4,intensity), 1)
    ParticleSystem:create(ip+inorm*2, surfRot, 0.1*intensity, Vec3.zeroVector, col, ParticleSystem.Variant.Rings, 30+intensity*50)
    for _=1, 5 do
        local spread=30+intensity*40; local sv=right*(math.random()-0.5)*spread+fwd*(math.random()-0.5)*spread+inorm*(3+math.random()*15*intensity)
        ParticleSystem:create(ip, Quat.identity, 0.02+math.random()*0.03, sv, col, ParticleSystem.Variant.Embers, math.random(40,150))
    end
    if config.cameraShakeEnabled then shakeIntensity=math.max(shakeIntensity, intensity*0.4); shakeTimer=math.max(shakeTimer, 0.08) end
    lastImpactTime=totalTime
end

local function findTarget(players, bp, bv)
    local best, bestS = nil, -999
    for _, p in players do
        local s = 0; local dist = Util.getDist(p.root.position, bp)
        s = s + math.max(0, 1-dist/1800)*140
        local toBall = (bp-p.root.position):getSafeNormal(); local approach = Vec3.dot(p.velocity:getSafeNormal(), toBall)
        if approach>0 then s = s + approach*70 end
        if bv:length()>150 then local btp=Vec3.dot(bv:getSafeNormal(), (p.root.position-bp):getSafeNormal()); if btp>0.5 then s=s+btp*80 end end
        if possession.player and possession.player.playerId==p.playerId then s=s+60 end
        if selectedArena then local gd=math.min(Util.getDist(p.root.position, selectedArena.home.goal.position), Util.getDist(p.root.position, selectedArena.away.goal.position)); if gd<500 then s=s+(1-gd/500)*50 end end
        if curTarget and curTarget.playerId==p.playerId then s=s+25 end
        if s>bestS then bestS=s; best=p end
    end; return best, bestS
end

local function updateTrail(bp, bv, dt)
    if not config.ballTrailEnabled or not ball then return end; trailTimer=trailTimer+dt; if trailTimer<0.035 then return end; trailTimer=0
    local spd=bv:length(); local t=math.clamp(spd/1500, 0, 1); local r,g,b
    if t<0.5 then local s=t*2; r=Util.lerp(0.3,1,s); g=Util.lerp(0.6,1,s); b=1 else local s=(t-0.5)*2; r=1; g=Util.lerp(1,0.3,s); b=Util.lerp(1,0.1,s) end
    table.insert(ballTrail, {position=bp, time=totalTime, r=r, g=g, b=b}); while #ballTrail>30 do table.remove(ballTrail,1) end
end
local function drawTrail() if not config.ballTrailEnabled or #ballTrail<2 then return end; for i=2,#ballTrail do local p1,p2=ballTrail[i-1],ballTrail[i]; local fade=math.max(0,1-(totalTime-p2.time)/0.6); if fade<=0.01 then continue end; WorldDraw.drawLine(p1.position,p2.position, p2.r*fade,p2.g*fade,p2.b*fade, 2*fade*(i/#ballTrail), 0) end end

local function drawOutline()
    if not config.ballOutlineEnabled or not ball then return end
    local bp=ball.transform.position; local d=Util.getDist(finalCamPos, bp); local br=17.5; if d<br*6 then return end
    local segs=32; local step=(2*math.pi)/segs
    local ctb=(bp-finalCamPos):getSafeNormal()
    local rv=ctb:cross(finalCamRot:getUpVector()):getSafeNormal(); if rv:length()<0.01 then rv=ctb:cross(Vec3.new(0,1,0)):getSafeNormal() end
    local uv=rv:cross(ctb):getSafeNormal(); local thick=math.clamp(3*(300/math.max(d,1)), 0.4, 4)
    local prev=bp+rv*(br*math.cos(0))+uv*(br*math.sin(0))
    for i=1,segs do local a=i*step; local curr=bp+rv*(br*math.cos(a))+uv*(br*math.sin(a)); WorldDraw.drawLine(prev,curr, 1,1,1, thick, 0); prev=curr end
end

local function drawMarker()
    if not config.possessionMarkerEnabled or not possession.player then return end
    local p=refreshPlayer(possession.player); if not p then return end
    local hp=p.head.position; local d=Util.getDist(finalCamPos, hp); if d<15 or d>4000 then return end
    local r,g,b=1,0.85,0.15
    if selectedArena then local c=p.teamIndex==Util.TeamIndex.HomeTeam and selectedArena.home.color or selectedArena.away.color; r=math.min(c.R/255*1.4,1); g=math.min(c.G/255*1.4,1); b=math.min(c.B/255*1.4,1) end
    local uv=p.root.rotation:getUpVector(); local rv=p.root.rotation:getRightVector()
    local sz=math.clamp(10*(200/d), 3, 15); local th=math.clamp(2*(200/d), 0.5, 3)
    local fl=math.sin(totalTime*3)*3; local ctr=hp+uv*(25+fl); local pulse=0.8+0.2*math.sin(totalTime*5)
    r=r*pulse; g=g*pulse; b=b*pulse
    local top=ctr+uv*sz; local bot=ctr-uv*sz*0.8; local lt=ctr-rv*sz*0.55; local rt2=ctr+rv*sz*0.55
    WorldDraw.drawLine(top,rt2, r,g,b, th, 0); WorldDraw.drawLine(rt2,bot, r,g,b, th, 0)
    WorldDraw.drawLine(bot,lt, r,g,b, th, 0); WorldDraw.drawLine(lt,top, r,g,b, th, 0)
end

local function goalClassic(gp,gr,nc) for _=1,config.goalExplosionEmbers do local vel=Vec3.new(math.random(-180,180),math.random(-180,180),math.random(20,250))+gr:getForwardVector()*math.random(40,250); ParticleSystem:create(gp+Vec3.new(math.random(-30,30),math.random(-30,30),math.random(-10,30)),Quat.identity,math.random()*0.3+0.05,vel,LinearColor.new(math.min(nc.R+math.random()*0.2,1),math.min(nc.G+math.random()*0.1,1),nc.B,1),ParticleSystem.Variant.Embers,math.random(400,1500)) end; for _=1,40 do ParticleSystem:create(gp,Quat.identity,math.random()*0.15+0.04,Vec3.new(math.random(-250,250),math.random(-250,250),math.random(-250,250)),LinearColor.new(1,1,1,1),ParticleSystem.Variant.Embers,math.random(80,300)) end; for i=1,3 do local s=0.3+i*0.18; ParticleSystem:create(gp,gr,s,Vec3.zeroVector,LinearColor.new(1,1,1,1),ParticleSystem.Variant.Rings,50+i*55); ParticleSystem:create(gp,gr,s*1.4,Vec3.zeroVector,nc,ParticleSystem.Variant.Rings,70+i*65) end end
local function goalSupernova(gp,gr,nc) for _=1,math.floor(config.goalExplosionEmbers*1.3) do ParticleSystem:create(gp,Quat.identity,math.random()*0.4+0.05,Vec3.new(math.random(-300,300),math.random(-300,300),math.random(-80,350)),LinearColor.new(1,math.random()*0.4+0.5,math.random()*0.2,1),ParticleSystem.Variant.Embers,math.random(500,2000)) end; for i=1,6 do ParticleSystem:create(gp,gr,0.2+i*0.22,Vec3.zeroVector,LinearColor.new(1,0.9-i*0.06,0.3,1),ParticleSystem.Variant.Rings,40+i*50) end end
local function goalElectric(gp,gr,nc) for _=1,config.goalExplosionEmbers do local c=math.random()>0.5 and LinearColor.new(0.3,0.5,1,1) or nc; ParticleSystem:create(gp+Vec3.new(math.random(-20,20),math.random(-20,20),0),Quat.identity,math.random()*0.15+0.03,Vec3.new(math.random(-180,180),math.random(-180,180),math.random(-40,250)),c,ParticleSystem.Variant.Embers,math.random(150,1000)) end; for i=1,15 do local a=(i/15)*math.pi*2; local dir=gr:getRightVector()*math.cos(a)+gr:getUpVector()*math.sin(a); ParticleSystem:create(gp,Quat.identity,0.12,dir*math.random(100,300),LinearColor.new(0.4,0.6,1,1),ParticleSystem.Variant.Rocket,math.random(150,500)) end end
local function goalConfetti(gp,gr,nc) local cls={LinearColor.new(1,0.2,0.2,1),LinearColor.new(0.2,1,0.2,1),LinearColor.new(0.2,0.2,1,1),LinearColor.new(1,1,0.2,1),LinearColor.new(1,0.2,1,1),nc,LinearColor.new(1,1,1,1)}; for _=1,math.floor(config.goalExplosionEmbers*1.1) do ParticleSystem:create(gp+Vec3.new(math.random(-40,40),math.random(-40,40),math.random(-15,25)),Quat.identity,math.random()*0.1+0.02,Vec3.new(math.random(-220,220),math.random(-220,220),math.random(40,300)),cls[math.random(1,#cls)],ParticleSystem.Variant.Embers,math.random(700,2200)) end; for i=1,3 do ParticleSystem:create(gp,gr,0.4+i*0.18,Vec3.zeroVector,cls[math.random(1,#cls)],ParticleSystem.Variant.Rings,70+i*75) end end
local function goalBlackHole(gp,gr,nc) for _=1,200 do local off=Vec3.new(math.random(-1200,1200),math.random(-1200,1200),math.random(-600,600)); local sp=gp+off; local vel=(gp-sp):getSafeNormal()*math.random(300,800); ParticleSystem:create(sp,Quat.identity,0.08+math.random()*0.06,vel,LinearColor.new(nc.R*0.3,nc.G*0.3,nc.B*0.5,1),ParticleSystem.Variant.Rocket,math.random(60,200)) end; table.insert(blackHoleEffects,{pos=gp,rot=gr,color=nc,timer=0,duration=config.blackHoleDuration}); shakeIntensity=math.max(shakeIntensity,2); shakeTimer=math.max(shakeTimer,0.5) end
local function tickBlackHoleEffects(dt) local i=1; while i<=#blackHoleEffects do blackHoleEffects[i].timer=blackHoleEffects[i].timer+dt; if blackHoleEffects[i].timer>=blackHoleEffects[i].duration then table.remove(blackHoleEffects,i) else i=i+1 end end end

local function applyPlayerRay(desiredPos, playerPos, ballPos, worldUp, dt)
    playerRayDebugHit  = false
    playerRayDebugDist = 999

    if not config.playerRayEnabled then
        playerRayOffset   = Util.dampVec3(playerRayOffset,   Vec3.zeroVector, 12, dt)
        playerRayVelocity = Vec3.zeroVector
        return desiredPos + playerRayOffset
    end

    local strength  = config.playerRayStrength or 1.2
    local upOff     = config.playerRayOffsetUp or 25.0

    local targets = {}
    if playerPos then
        table.insert(targets, playerPos)
        table.insert(targets, playerPos - worldUp * 20)
    end
    if ballPos then
        table.insert(targets, ballPos)
    end

    local totalForce = Vec3.zeroVector
    local anyHit     = false

    for _, tgt in ipairs(targets) do
        local mainHit = camera:castRay(desiredPos, tgt)
        if mainHit.successful then
            local dCam = Util.getDist(desiredPos, tgt)
            local dHit = Util.getDist(desiredPos, mainHit.position)
            if dHit < dCam - 10 then
                anyHit             = true
                playerRayDebugHit  = true
                playerRayDebugDist = math.min(playerRayDebugDist, dHit)

                local hitNormal   = mainHit.normal:getSafeNormal()
                local normalUpDot = Vec3.dot(hitNormal, worldUp)

                local overStart = desiredPos + worldUp * upOff
                local overHit   = camera:castRay(overStart, tgt + worldUp * upOff)
                local overClear = not overHit.successful or
                                  Util.getDist(overStart, overHit.position) > Util.getDist(overStart, tgt + worldUp * upOff) - 5

                local underStart = desiredPos - worldUp * (upOff * 0.5)
                local underHit   = camera:castRay(underStart, tgt - worldUp * (upOff * 0.5))
                local underClear = not underHit.successful or
                                   Util.getDist(underStart, underHit.position) > Util.getDist(underStart, tgt - worldUp * (upOff * 0.5)) - 5

                local pushDir
                local remaining = dCam - dHit

                if overClear and (normalUpDot >= -0.1 or not underClear) then
                    pushDir = worldUp
                elseif underClear then
                    pushDir = worldUp * (-1)
                else
                    pushDir = (hitNormal + worldUp * 0.5):getSafeNormal()
                end

                local t        = math.clamp(remaining / math.max(dCam, 1), 0, 1)
                local forceMag = t * t * upOff * 4.0 * strength
                totalForce     = totalForce + pushDir * forceMag
            end
        end

        local backHit = camera:castRay(tgt, desiredPos)
        if backHit.successful then
            local dTotal = Util.getDist(tgt, desiredPos)
            local dBack  = Util.getDist(tgt, backHit.position)
            if dBack < dTotal - 10 then
                anyHit             = true
                playerRayDebugHit  = true
                playerRayDebugDist = math.min(playerRayDebugDist, dBack)

                local hitNormal   = backHit.normal:getSafeNormal()
                local normalUpDot = Vec3.dot(hitNormal, worldUp)

                local pushDir
                if normalUpDot >= 0 then
                    pushDir = worldUp
                else
                    pushDir = worldUp * (-1)
                end

                local t        = math.clamp(1 - dBack / math.max(dTotal, 1), 0, 1)
                local forceMag = t * t * upOff * 3.0 * strength
                totalForce     = totalForce + pushDir * forceMag
            end
        end
    end

    local maxOff = upOff * strength * 2.5
    if totalForce:length() > maxOff then
        totalForce = totalForce:getSafeNormal() * maxOff
    end

    local kSpring = anyHit and (22.0 * strength) or 0.0
    local kDamp   = anyHit and 5.0 or 14.0

    local springForce  = (totalForce - playerRayOffset) * kSpring
    playerRayVelocity  = playerRayVelocity + springForce * dt
    playerRayVelocity  = playerRayVelocity * math.max(0.0, 1.0 - kDamp * dt)
    playerRayOffset    = playerRayOffset + playerRayVelocity * dt

    if not anyHit then
        playerRayOffset   = Util.dampVec3(playerRayOffset,   Vec3.zeroVector, 9, dt)
        playerRayVelocity = Util.dampVec3(playerRayVelocity, Vec3.zeroVector, 9, dt)
    end

    return desiredPos + playerRayOffset
end

local function avoidCollision(desiredPos, lookTarget, up, dt)
    collisionDebugHit = false
    collisionDebugDist = 999

    if not config.collisionAvoidEnabled then
        collisionOffset   = Util.dampVec3(collisionOffset, Vec3.zeroVector, 15, dt)
        collisionVelocity = Vec3.zeroVector
        return desiredPos + collisionOffset
    end

    local strength    = config.collisionAvoidStrength or 1.0
    local avoidRadius = config.collisionAvoidRadius or 80

    local camToTarget = (lookTarget - desiredPos):getSafeNormal()
    local worldUp     = up:getSafeNormal()
    local right       = camToTarget:cross(worldUp):getSafeNormal()
    if right:length() < 0.01 then right = Vec3.new(1,0,0) end
    local upPerp = right:cross(camToTarget):getSafeNormal()

    local dirs = {
        right, right*(-1),
        upPerp, upPerp*(-1),
        (right + upPerp):getSafeNormal(),
        (right - upPerp):getSafeNormal(),
        (right*(-1) + upPerp):getSafeNormal(),
        (right*(-1) - upPerp):getSafeNormal(),
        worldUp, worldUp*(-1),
        camToTarget, camToTarget*(-1),
        (right*0.5 + worldUp):getSafeNormal(),
        (right*(-0.5) + worldUp):getSafeNormal(),
    }

    local totalForce = Vec3.zeroVector
    local anyHit     = false
    local minDist    = avoidRadius

    for _, dir in ipairs(dirs) do
        local rayEnd = desiredPos + dir * avoidRadius
        local hit    = camera:castRay(desiredPos, rayEnd)
        if hit.successful then
            local dist = Util.getDist(desiredPos, hit.position)
            if dist < avoidRadius then
                anyHit = true
                if dist < minDist then minDist = dist end
                collisionDebugHit  = true
                collisionDebugDist = math.min(collisionDebugDist, dist)

                local t        = 1.0 - math.clamp(dist / avoidRadius, 0, 1)
                local forceMag = t * t * t * avoidRadius * 3.5 * strength
                local pushDir  = hit.normal:getSafeNormal()
                totalForce     = totalForce + pushDir * forceMag
            end
        end
    end

    local losHit = camera:castRay(lookTarget + worldUp * 12, desiredPos)
    if losHit.successful then
        local dHit  = Util.getDist(lookTarget, losHit.position)
        local dCam  = Util.getDist(lookTarget, desiredPos)
        if dHit < dCam - 8 then
            collisionDebugHit = true
            local pull    = (lookTarget - desiredPos):getSafeNormal()
            local pullMag = (dCam - dHit + 40) * strength * 2.5
            totalForce    = totalForce + pull * pullMag
            anyHit        = true
        end
    end

    local targetOffset = Vec3.zeroVector
    if anyHit then
        targetOffset = totalForce
        local maxOff = avoidRadius * strength * 1.5
        if targetOffset:length() > maxOff then
            targetOffset = targetOffset:getSafeNormal() * maxOff
        end
    end

    local kSpring = anyHit and (30.0 * strength) or 0.0
    local kDamp   = anyHit and  6.0 or 18.0

    local springForce  = (targetOffset - collisionOffset) * kSpring
    collisionVelocity  = collisionVelocity + springForce * dt
    collisionVelocity  = collisionVelocity * math.max(0.0, 1.0 - kDamp * dt)
    collisionOffset    = collisionOffset + collisionVelocity * dt

    if not anyHit then
        collisionOffset   = Util.dampVec3(collisionOffset, Vec3.zeroVector, 10, dt)
        collisionVelocity = Util.dampVec3(collisionVelocity, Vec3.zeroVector, 10, dt)
    end

    local finalPos = desiredPos + collisionOffset

    local finalLosHit = camera:castRay(lookTarget + worldUp * 8, finalPos)
    if finalLosHit.successful then
        local dFinalHit = Util.getDist(lookTarget, finalLosHit.position)
        local dFinal    = Util.getDist(lookTarget, finalPos)
        if dFinalHit < dFinal - 5 then
            local safeDir = (finalPos - lookTarget):getSafeNormal()
            finalPos          = lookTarget + safeDir * math.max(dFinalHit - 15, 10)
            collisionOffset   = finalPos - desiredPos
            collisionVelocity = Vec3.zeroVector
        end
    end

    return finalPos
end

local function startGoalCam(goalPos)
    if not config.goalCamEnabled or not selectedArena then return end
    local up=upDir(); local fieldDir=(selectedArena.transform.position-goalPos):getSafeNormal()
    fieldDir=Vec3.new(fieldDir.x,fieldDir.y,0):getSafeNormal(); if fieldDir:length()<0.01 then fieldDir=Vec3.new(1,0,0) end
    goalCamPos=goalPos+fieldDir*config.goalCamDistance+up*config.goalCamHeight
    goalCamRot=Quat.fromXZ((goalPos+up*10-goalCamPos):getSafeNormal(), up)
    goalCamTarget=goalPos; goalCamTimer=config.goalCamDuration; preGoalMode=curMode
end

local function updateGoalCam(dt)
    if goalCamTimer<=0 then return false end; goalCamTimer=goalCamTimer-dt
    if goalCamTimer<=0 then if preGoalMode then curMode=preGoalMode; preGoalMode=nil end; return false end
    if not goalCamTarget or not selectedArena then goalCamTimer=0; return false end
    camPos=Util.dampVec3(camPos, goalCamPos, 6, dt); camRot=Util.dampQuat(camRot, goalCamRot, 6, dt)
    camFOV=Util.damp(camFOV, config.baseFOV, 4, dt); return true
end

local function fireGoalExplosion(goalPos, goalRot, teamColor, scoringTeamIndex)
    local nc=Util.linearColorNormalized(teamColor); local st=config.goalExplosionStyle
    if st==1 then goalClassic(goalPos,goalRot,nc) elseif st==2 then goalSupernova(goalPos,goalRot,nc) elseif st==3 then goalElectric(goalPos,goalRot,nc) elseif st==4 then goalConfetti(goalPos,goalRot,nc) elseif st==5 then goalBlackHole(goalPos,goalRot,nc) end
    if st~=5 then shakeTimer=1; shakeIntensity=3 end
    goalFlashTimer=math.max(goalFlashTimer, 0.25); goalFlashColor=LinearColor.new(nc.R,nc.G,nc.B,1)
    lastGoalTime=totalTime; fullKickoffReset(); startGoalCam(goalPos)
    local shouldClip = false
    if scoringTeamIndex==Util.TeamIndex.HomeTeam and config.clipHomeGoals then shouldClip=true end
    if scoringTeamIndex==Util.TeamIndex.AwayTeam and config.clipAwayGoals then shouldClip=true end
    if shouldClip then goalCount=goalCount+1; config.goalCount=goalCount; saveConfig() end
end

local function fireGameStartParticles()
    if not selectedArena then return end
    local pp=selectedArena.centerBox.position
    local nhc=Util.linearColorNormalized(selectedArena.home.color); local nac=Util.linearColorNormalized(selectedArena.away.color)
    local avg=LinearColor.new((nhc.R+nac.R)/2,(nhc.G+nac.G)/2,(nhc.B+nac.B)/2,1)
    ParticleSystem:create(pp, selectedArena.transform.rotation, 0.9, Vec3.zeroVector, avg, ParticleSystem.Variant.Rings, 150)
    ParticleSystem:create(pp, selectedArena.transform.rotation, 0.7, selectedArena.transform.rotation:rotateVector(Vec3.new(0,0,10)), avg, ParticleSystem.Variant.Rings, 600)
    local cols={nhc, nac}
    for _=1,300 do local ev=Vec3.new(math.random(-30,30),math.random(-30,30),math.random(20,80)); ParticleSystem:create(pp, selectedArena.transform.rotation, 0.5, selectedArena.transform.rotation:rotateVector(ev), cols[math.random(1,2)], ParticleSystem.Variant.Embers, math.random(800,1300)) end
    if config.cameraShakeEnabled then shakeIntensity=math.max(shakeIntensity,1.5); shakeTimer=math.max(shakeTimer,0.3) end
end

local function updateStartAnim(dt)
    if not startAnimActive or not selectedArena then startAnimActive=false; return false end
    local up=upDir(); local cp=selectedArena.centerBox.position
    local aR=selectedArena.transform.rotation:getRightVector(); local aF=selectedArena.transform.rotation:getForwardVector()
    if startAnimFirstFrame then
        local toC=camPos-cp; local lx=Vec3.dot(toC,aR); local ly=Vec3.dot(toC,aF)
        startAnimAngleStart=(math.abs(lx)+math.abs(ly)>1) and math.atan2(ly,lx) or 0
        orbitAngle=startAnimAngleStart; orbitAngleVel=0; startAnimFirstFrame=false
    end
    startAnimTimer=startAnimTimer+dt
    local t=math.clamp(startAnimTimer/config.startAnimDuration, 0, 1)
    local angle=startAnimAngleStart+startAnimTimer*START_ORBIT_SPEED
    local off=aR*(math.cos(angle)*config.camDistBase)+aF*(math.sin(angle)*config.camDistBase)
    local tPos=cp+off+up*config.camHeightBase
    local tRot=Quat.fromXZ((cp+up*10-tPos):getSafeNormal(), up)
    local ss=t<0.15 and 12 or 4
    camPos=Util.dampVec3(camPos,tPos,ss,dt); camRot=Util.dampQuat(camRot,tRot,ss,dt); camFOV=Util.damp(camFOV,config.baseFOV,4,dt)
    camera.hideNearestHead=false
    if t>=1 then
        startAnimActive=false; startAnimFirstFrame=true; startAnimDone=true
        postStartOrbitActive=true; postStartOrbitTimer=0; postStartOrbitAngleStart=angle; orbitAngle=angle; orbitAngleVel=START_ORBIT_SPEED
    end
    return true
end

local function updatePostStartOrbit(dt)
    if not postStartOrbitActive or not selectedArena or not ball then postStartOrbitActive=false; return false end
    postStartOrbitTimer=postStartOrbitTimer+dt
    local t=math.clamp(postStartOrbitTimer/postStartOrbitDuration, 0, 1)
    local up=upDir(); local bp=ball.transform.position
    local aR=selectedArena.transform.rotation:getRightVector(); local aF=selectedArena.transform.rotation:getForwardVector()
    local angle=postStartOrbitAngleStart+postStartOrbitTimer*START_ORBIT_SPEED
    local off=aR*(math.cos(angle)*config.camDistBase)+aF*(math.sin(angle)*config.camDistBase)
    local tPos=bp+off+up*config.camHeightBase
    local tRot=Quat.fromXZ((bp+up*10-tPos):getSafeNormal(), up)
    camPos=Util.dampVec3(camPos,tPos,6,dt); camRot=Util.dampQuat(camRot,tRot,6,dt); camFOV=Util.damp(camFOV,config.baseFOV,4,dt)
    camera.hideNearestHead=false
    if t>=1 then postStartOrbitActive=false; orbitAngle=angle; orbitAngleVel=START_ORBIT_SPEED end
    return true
end

local function checkKickoffParticles()
    if not selectedArena then return end
    if selectedArena.isKickoff then kickoffParticlePending=true end
    if kickoffParticlePending and not kickoffParticleFired and selectedArena.actionTimerSeconds==0
        and ball and selectedArena.centerBox and selectedArena.centerBox:checkPointIntersect(ball.transform.position)
    then
        fireGameStartParticles(); kickoffParticleFired=true; kickoffParticlePending=false; selectedArena.isKickoff=false
    end
end

local function checkKickoffCamera()
    if not selectedArena then return end
    if curMode~=CameraMode.AutoCast then
        if selectedArena.isKickoff and not kickoffParticlePending then selectedArena.isKickoff=false end; return
    end
    if goalCamTimer>0 then kickoffConfirmTimer=0; kickoffBallInCenterFrames=0; return end
    if totalTime-lastGoalTime<roundStartCooldownRequired then kickoffConfirmTimer=0; kickoffBallInCenterFrames=0; return end
    if startAnimActive or postStartOrbitActive then return end
    if not selectedArena.isKickoff then kickoffConfirmTimer=0; kickoffBallInCenterFrames=0; kickoffConfirmed=false; return end
    if kickoffConfirmed then return end
    if not ball then kickoffConfirmTimer=0; kickoffBallInCenterFrames=0; return end
    if selectedArena.centerBox and selectedArena.centerBox:checkPointIntersect(ball.transform.position) then
        kickoffBallInCenterFrames=kickoffBallInCenterFrames+1; kickoffConfirmTimer=kickoffConfirmTimer+deltaTime
    else kickoffBallInCenterFrames=0; kickoffConfirmTimer=0; return end
    local gameIsLive=selectedArena.actionTimerSeconds==0 or selectedArena.isGameActive
    if not gameIsLive then return end
    if kickoffConfirmTimer>=kickoffConfirmRequired and kickoffBallInCenterFrames>=kickoffBallInCenterRequired then
        kickoffConfirmed=true; startAnimActive=true; startAnimTimer=0; startAnimFirstFrame=true
        startAnimDone=false; postStartOrbitActive=false; postStartOrbitTimer=0
    end
end

local function updateShake(dt)
    if not config.cameraShakeEnabled then camShake=Vec3.zeroVector; shakeIntensity=0; return end
    if shakeTimer>0 then shakeTimer=shakeTimer-dt end
    shakeIntensity=math.max(0, shakeIntensity-dt*6)
    if shakeTimer>0 then shakeIntensity=math.max(shakeIntensity, 2.5*math.max(0,shakeTimer)) end
    if shakeIntensity>0.02 then camShake=Vec3.new((math.random()-0.5)*shakeIntensity*1.5,(math.random()-0.5)*shakeIntensity,(math.random()-0.5)*shakeIntensity*1.5)
    else camShake=Vec3.zeroVector end
end

local function drawFlash()
    if goalFlashTimer<=0 then return end; goalFlashTimer=goalFlashTimer-deltaTime
    local a=math.max(0,goalFlashTimer/0.25); local fwd=finalCamRot:getForwardVector(); local rt=finalCamRot:getRightVector(); local up2=finalCamRot:getUpVector()
    local ctr=finalCamPos+fwd*5; for i=-10,10 do WorldDraw.drawLine(ctr+rt*(-3)+up2*(i*0.3),ctr+rt*(3)+up2*(i*0.3),goalFlashColor.R*a,goalFlashColor.G*a,goalFlashColor.B*a,8,0) end
end

local function followPlayer(tp)
    if not followCam or not tp then return end; playerFollow=true
    sendMessage(followCam, {readLocation=readLocation,showNameTags=true,muteSelf=false,isBallOutlineEnabled=true,targetPlayer=tp,cameraFOV=config.firstPersonFOV,cameraMode=1,radius=config.followRadius,threshold=5,positionSmoothing=config.followPositionSmoothing,cameraPositionOffset=Vec3.zeroVector,cameraRotationOffset=Quat.identity,gestureControls=false,autoBall=false,autoGoalCam=false,showQuests=false,autoRecordReplays=false,mouseSensitivity=1,controllerSensitivity=1,controllerDeadzone=0.1})
end

local function stopFollow()
    if not playerFollow then return end; playerFollow=false
    if followCam then camPos=followCam:getSmoothedPosition(); camRot=followCam:getSmoothedRotation() end
    local e=camRot:euler(); rotEuler=Vec3.new(0,e.y,e.z); camera.fieldOfView=camFOV; camera.hideNearestHead=false
end

local function computeAuto(players, bp, bv, dt)
    local td, th = config.camDistBase, config.camHeightBase
    if ball then
        local spd=bv:length(); local sf=math.clamp(spd/1500,0,1)
        td=td+sf*(config.camDistSpeedBonus or 120); th=th+sf*(config.camHeightSpeedBonus or 60)
        if #players>0 then
            local tot=0; for _,p in players do tot=tot+Util.getDist(p.root.position,bp) end
            local spread=math.clamp((tot/#players)/1000,0,1)
            td=td+spread*(config.camDistSpreadBonus or 80); th=th+spread*(config.camHeightSpreadBonus or 45)
        end
        if selectedArena then
            local gd=math.min(Util.getDist(bp,selectedArena.home.goal.position),Util.getDist(bp,selectedArena.away.goal.position))
            if gd<400 then local gf=1-gd/400; td=td-gf*(config.camDistGoalPenalty or 60); th=th+gf*(config.camHeightGoalBonus or 30) end
        end
    end
    td=math.max(config.camDistMin or 0, math.min(config.camDistMax or 1500, td))
    th=math.max(config.camHeightMin or 0, math.min(config.camHeightMax or 1000, th))
    autoDist=Util.damp(autoDist,td,3,dt); autoHeight=Util.damp(autoHeight,th,3,dt)
    return autoDist, autoHeight
end

local function fpCam(dt)
    if not curTarget then if selectedArena and #selectedArena.players>0 then curTarget=selectedArena.players[1]; curPlayerIdx=1 else return false end end
    curTarget=refreshPlayer(curTarget); if not curTarget then return false end
    if followCam then followPlayer(curTarget); if followTick then followTick(dt,camera) end; camera:followCamera(followCam); camera.hideNearestHead=true; camFOV=config.firstPersonFOV; camPos=camera.position; camRot=camera.rotation; return true end
    local rot=curTarget.head.rotation; local off=rot:rotateVector(Vec3.new(0.01,0,0))
    camPos=curTarget.head.position+off; camRot=Util.dampQuat(camRot,rot,18,dt)
    camFOV=Util.damp(camFOV,config.firstPersonFOV,10,dt); camera.hideNearestHead=true; return true
end

local function tpCam(dt)
    if not curTarget then if selectedArena and #selectedArena.players>0 then curTarget=selectedArena.players[1]; curPlayerIdx=1 else return false end end
    curTarget=refreshPlayer(curTarget); if not curTarget then return false end
    local up=upDir(); local hp=curTarget.head.position; local hr=curTarget.head.rotation
    local levelRot=Util.removeRoll(hr,up); local pf=levelRot:getForwardVector()
    local bp2=hp-pf*config.thirdPersonRadius+up*config.thirdPersonHeight
    local hit=camera:castRay(hp,bp2); if hit.successful then bp2=hit.position+hit.normal*15 end
    local lt=hp+pf*50+up*5; local dr=Quat.fromXZ((lt-bp2):getSafeNormal(),up)
    camPos=Util.dampVec3(camPos,bp2,10,dt); camRot=Util.dampQuat(camRot,dr,10,dt)
    camFOV=Util.damp(camFOV,config.baseFOV,5,dt); camera.hideNearestHead=false; return true
end

local function autoCam(dt, players, bp, bv)
    if #players==0 then return end
    local effectiveDt=getEffectiveAutoCastDt(dt)
    smoothBallPos=Util.dampVec3(smoothBallPos,bp,12,effectiveDt); smoothBallVel=Util.dampVec3(smoothBallVel,bv,8,effectiveDt)
    local best,bestS=findTarget(players,bp,bv); switchTimer=switchTimer+effectiveDt
    if best and (not curTarget or best.playerId~=curTarget.playerId) then
        local cS=0; if curTarget then local d=Util.getDist(curTarget.root.position,bp); cS=math.max(0,1-d/1800)*140; if possession.player and possession.player.playerId==curTarget.playerId then cS=cS+60 end; cS=cS+25 end
        if switchTimer>=switchCooldown and bestS>cS+15 then curTarget=best; switchTimer=0 end
    end
    if not curTarget then curTarget=best; switchTimer=0 end
    if isLocked and lockedPlayer then curTarget=refreshPlayer(lockedPlayer) or curTarget end
    curTarget=refreshPlayer(curTarget); if not curTarget then return end
    if isDribbling and possession.player and config.dribbleFirstPerson then
        local dribbler=refreshPlayer(possession.player)
        if dribbler then
            local ballDist=Util.getDist(dribbler.root.position,bp); local ballSpeed=bv:length()
            local isStillHeld=ball and Util.isDriftballHeld(ball,17,players); local isStillClose=closestPlayer(players,bp,70)
            local dribblerIsHolder=isStillHeld and isStillHeld.playerId==dribbler.playerId
            local dribblerIsClosest=isStillClose and isStillClose.playerId==dribbler.playerId
            local shouldExit=false
            if not dribblerIsHolder and not dribblerIsClosest then
                if ballDist>200 then shouldExit=true
                elseif ballDist>100 and ballSpeed>500 then if Vec3.dot(bv:getSafeNormal(),(bp-dribbler.root.position):getSafeNormal())>0.5 then shouldExit=true end end
            end
            if shouldExit then isDribbling=false; dribbleTimer=0; dribbleCommentShown=false; camera.hideNearestHead=false
            else
                local hp=dribbler.head.position; local baseRot=dribbler.head.rotation; local targetRot
                local ld=config.dribbleLookDirection or 1
                if ld==2 then targetRot=dribbler.root.rotation
                elseif ld==3 and ball then local tb=(ball.transform.position-hp):getSafeNormal(); targetRot=tb:length()>0.01 and Quat.fromXZ(tb,dribbler.root.rotation:getUpVector()) or baseRot
                else targetRot=baseRot end
                camPos=hp; camRot=Util.dampQuat(camRot,targetRot,18,effectiveDt)
                camFOV=Util.damp(camFOV,config.firstPersonFOV,10,effectiveDt); camera.hideNearestHead=true; return
            end
        end
    end
    if playerFollow then stopFollow() end; camera.hideNearestHead=false
    local up=upDir(); local spd=smoothBallVel:length()
    local leadDist=spd*config.leadAmount*0.15; local leadOffset=smoothBallVel:getSafeNormal()*math.min(leadDist,150)
    local lookTarget=smoothBallPos+leadOffset
    local ballDir=smoothBallVel:getSafeNormal()
    if spd<80 then ballDir=selectedArena and selectedArena.transform.rotation:getRightVector() or Vec3.new(1,0,0) end
    local fbd=Vec3.new(ballDir.x,ballDir.y,0):getSafeNormal(); if fbd:length()<0.01 then fbd=Vec3.new(1,0,0) end
    local da=math.atan2(fbd.y,fbd.x)+math.pi; local ad=da-orbitAngle
    while ad>math.pi do ad=ad-2*math.pi end; while ad<-math.pi do ad=ad+2*math.pi end
    orbitAngleVel=Util.damp(orbitAngleVel,ad*config.orbitBias*2,4,effectiveDt)
    orbitAngle=orbitAngle+orbitAngleVel*effectiveDt
    local wD,wH=computeAuto(players,bp,bv,effectiveDt)
    local od=Vec3.new(math.cos(orbitAngle),math.sin(orbitAngle),0)
    local rawPos=lookTarget+od*wD+up*wH

    local afterCollision = avoidCollision(rawPos, lookTarget, up, effectiveDt)

    local playerPos = curTarget and curTarget.head.position or nil
    local autoPos   = applyPlayerRay(afterCollision, playerPos, lookTarget, up, effectiveDt)

    local autoRot=Quat.fromXZ((lookTarget+up*10-autoPos):getSafeNormal(),up)
    local autoFOV=math.clamp(config.baseFOV+math.clamp(spd/2000,0,1)*15,65,120)
    camPos=Util.dampVec3(camPos,autoPos,config.camSmoothSpeed,effectiveDt)
    camRot=Util.dampQuat(camRot,autoRot,config.camSmoothSpeed*1.2,effectiveDt)
    camFOV=Util.damp(camFOV,autoFOV,3,effectiveDt)
end

local function freeCam(dt)
    if playerFollow then stopFollow() end
    local spd=speedGears[speedIdx]*100*dt; local fwd=camera.rotation:getForwardVector(); local right=camera.rotation:getRightVector(); local up=camera.rotation:getUpVector()
    local mv=Vec3.zeroVector
    if InputSystem.getKey(KB.fwd).held then mv=mv+fwd*spd end; if InputSystem.getKey(KB.bwd).held then mv=mv-fwd*spd end
    if InputSystem.getKey(KB.rgt).held then mv=mv+right*spd end; if InputSystem.getKey(KB.lft).held then mv=mv-right*spd end
    if InputSystem.getKey(KB.up).held then mv=mv+up*spd end; if InputSystem.getKey(KB.dn).held then mv=mv-up*spd end
    local gmy=InputSystem.getAnalog(GP.mY); local gmx=InputSystem.getAnalog(GP.mX)
    if math.abs(gmy)+math.abs(gmx)>0.1 then mv=mv+fwd*gmy*spd+right*gmx*spd end
    if InputSystem.getKey(GP.up).held then mv=mv+up*spd end; if InputSystem.getKey(GP.dn).held then mv=mv-up*spd end
    camPos=camPos+mv
    if InputSystem.getKey(KB.look).held then local m=Input.getMouseDelta(); rotEuler=Vec3.new(rotEuler.x,math.clamp(rotEuler.y+m.y*10,-89.99,89.99),rotEuler.z+m.x*10) end
    local glx=InputSystem.getAnalog(GP.lX); local gly=InputSystem.getAnalog(GP.lY)
    if math.abs(glx)+math.abs(gly)>0.1 then rotEuler=Vec3.new(rotEuler.x,math.clamp(rotEuler.y+gly*2,-89.99,89.99),rotEuler.z+glx*2) end
    gravChaser=Quat.slerp(gravChaser,gUp(),math.min(dt*5,1))
    camRot=gravChaser*Quat.fromEuler(rotEuler.x,rotEuler.y,rotEuler.z)
    camFOV=Util.damp(camFOV,config.baseFOV,3,dt); camera.hideNearestHead=false
end

local function checkGoals()
    if not selectedArena then return end
    local function doGoal(scoring,defending,sti)
        local gp
        if selectedArena.type=="driftblitz" or selectedArena.type=="zdrift" then gp=ball and ball.transform.position or defending.goal.position
        else local tc=(selectedArena.transform.position-defending.goal.position):getSafeNormal(); gp=defending.goal.position+tc*60 end
        fireGoalExplosion(gp,defending.goal.rotation*Quat.fromEuler(0,0,180),scoring.color,sti)
    end
    if selectedArena.home.scoreIncrease then doGoal(selectedArena.home,selectedArena.away,Util.TeamIndex.HomeTeam) end
    if selectedArena.away.scoreIncrease then doGoal(selectedArena.away,selectedArena.home,Util.TeamIndex.AwayTeam) end
end

BallPredictor = {
    points={},bounceMarkers={},landingPoint=nil,fadeAlpha=0,
    smoothPoints={},smoothBounces={},smoothLanding=nil,
    lastSimTime=0,simInterval=0.04,
    colRots={Quat.identity,Quat.fromEuler(0,0,90),Quat.fromEuler(0,0,-90),Quat.fromEuler(90,0,0),Quat.fromEuler(-90,0,0)},
}
function BallPredictor:checkHeld(ballObj,bp,bv,pls)
    if not ballObj or not pls or #pls==0 then return false end
    if isDribbling then return true end
    if possession and possession.player and possession.timer and possession.timer>0.2 then return true end
    local ballSpd=bv:length()
    for _,p in pls do
        if not p.root then continue end
        local rPos=p.root.position; local rRot=p.root.rotation
        local hp=(p.head and p.head.position) or rPos
        local lh=rRot:rotateVector((p.leftHand and p.leftHand.position) or Vec3.zeroVector)+rPos
        local rh=rRot:rotateVector((p.rightHand and p.rightHand.position) or Vec3.zeroVector)+rPos
        local dMin=math.min(Util.getDist(bp,hp),Util.getDist(bp,lh),Util.getDist(bp,rh),Util.getDist(bp,rPos))
        if dMin<35 then return true end
        if dMin<80 and ballSpd<300 then return true end
        if dMin<130 and ballSpd<100 then return true end
    end
    if Util.isDriftballHeld(ballObj,17,pls) then return true end
    return false
end
function BallPredictor:castCollision(prevVel,prevPos,curPos,dt,ballRadius)
    local result={collision=false,collisionPosition=curPos,hitNormal=Vec3.zeroVector,remainingDt=dt}
    local ballDirection=prevVel:getSafeNormal()
    if ballDirection:length()<0.01 then ballDirection=(curPos-prevPos):getSafeNormal() end
    local bestHitDist=math.huge; local bestHitPos=Vec3.zeroVector
    for _,colRot in ipairs(self.colRots) do
        local offset=colRot:rotateVector(ballDirection)*ballRadius
        local rayStart=prevPos+offset; local rayEnd=curPos+offset
        local hit=camera:castRay(rayStart,rayEnd)
        if hit.successful then
            local hitDistFromStart=Util.getDist(hit.position,rayStart)
            if bestHitPos~=Vec3.zeroVector and hitDistFromStart>bestHitDist then
            else
                bestHitDist=hitDistFromStart; bestHitPos=hit.position
                result.collision=true; result.hitNormal=hit.normal:getSafeNormal()
                local totalTravelDist=Util.getDist(prevPos,curPos)
                if totalTravelDist>0.001 then result.remainingDt=dt*(1-Util.getDist(hit.position,curPos)/totalTravelDist)
                else result.remainingDt=0 end
                result.collisionPosition=hit.position+result.hitNormal*ballRadius
            end
        end
    end
    return result
end
function BallPredictor:calcBounce(normal,vel,restitution,rollingFriction)
    local nc=normal*Vec3.dot(vel,normal); return nc*(-restitution)+(vel-nc)*(1-rollingFriction)
end
function BallPredictor:simulate(bPos,bVel)
    self.points={}; self.bounceMarkers={}; self.landingPoint=nil
    local spd=bVel:length(); if spd<10 then return end
    local gravScale=0.7; local dragCoeff=0.125; local maxDragAccel=115
    local restitution=0.375; local rollingFriction=0.2; local maxBallVel=1900; local ballRadius=17
    local steps,ts,maxB
    if spd>1500 then steps=200;ts=0.02;maxB=6 elseif spd>800 then steps=160;ts=0.022;maxB=5 elseif spd>400 then steps=120;ts=0.025;maxB=4 else steps=90;ts=0.028;maxB=3 end
    local pos=Vec3.new(bPos.x,bPos.y,bPos.z); local vel=Vec3.new(bVel.x,bVel.y,bVel.z)
    local grav=gravity.gravity; local bc,n2=0,1; self.points[1]={position=pos}
    for i=1,steps do
        local pv=Vec3.new(vel.x,vel.y,vel.z)
        local da=vel*(-dragCoeff); local dl=da:length(); if dl>maxDragAccel then da=da*(maxDragAccel/dl) end
        vel=vel+grav*gravScale*ts+da*ts
        local vl=vel:length(); if vl>maxBallVel then vel=vel*(maxBallVel/vl) end
        local np=pos+vel*ts; local lp=self.points[n2].position
        if bc<maxB then
            local ci=self:castCollision(pv,lp,np,ts,ballRadius)
            if ci.collision then
                np=ci.collisionPosition; vel=self:calcBounce(ci.hitNormal,vel,restitution,rollingFriction)
                np=np+vel*ci.remainingDt; bc=bc+1
                self.bounceMarkers[#self.bounceMarkers+1]={position=ci.collisionPosition,normal=ci.hitNormal}
                if vel:length()<15 then self.landingPoint=ci.collisionPosition; n2=n2+1; self.points[n2]={position=np}; break end
            end
        end
        pos=np; n2=n2+1; self.points[n2]={position=pos}
        if vel:length()<3 then self.landingPoint=pos; break end
    end
end
function BallPredictor:updateSmooth(dt)
    local blend=math.min(1,dt*14)
    while #self.smoothPoints>#self.points do self.smoothPoints[#self.smoothPoints]=nil end
    for i=1,#self.points do
        if self.smoothPoints[i] then self.smoothPoints[i]={position=Vec3.lerp(self.smoothPoints[i].position,self.points[i].position,blend)}
        else self.smoothPoints[i]={position=self.points[i].position} end
    end
    while #self.smoothBounces>#self.bounceMarkers do self.smoothBounces[#self.smoothBounces]=nil end
    for i=1,#self.bounceMarkers do
        if self.smoothBounces[i] then self.smoothBounces[i]={position=Vec3.lerp(self.smoothBounces[i].position,self.bounceMarkers[i].position,blend),normal=self.bounceMarkers[i].normal}
        else self.smoothBounces[i]={position=self.bounceMarkers[i].position,normal=self.bounceMarkers[i].normal} end
    end
    if self.landingPoint then
        if self.smoothLanding then self.smoothLanding=Vec3.lerp(self.smoothLanding,self.landingPoint,blend)
        else self.smoothLanding=self.landingPoint end
    else self.smoothLanding=nil end
end
function BallPredictor:draw(cPos,cRot,alpha)
    local pts=self.smoothPoints; local total=#pts
    if total<2 or alpha<0.02 then return end
    for i=2,total do
        local p1,p2=pts[i-1],pts[i]; local t=(i-1)/total
        local la=(1-t*0.8)*alpha; if la<0.02 then continue end
        if i>10 and i%4==0 then continue end
        local r,g,b
        if t<0.35 then local s=t/0.35; r=Util.lerp(0.1,1,s);g=Util.lerp(0.8,0.95,s);b=Util.lerp(1,0.2,s)
        elseif t<0.7 then local s=(t-0.35)/0.35; r=1;g=Util.lerp(0.95,0.5,s);b=Util.lerp(0.2,0.05,s)
        else local s=(t-0.7)/0.3; r=1;g=Util.lerp(0.5,0.15,s);b=0.05 end
        WorldDraw.drawLine(p1.position,p2.position,r*la,g*la,b*la,2.2*math.max(1-t*0.55,0.25),0)
    end
    for _,bm in ipairs(self.smoothBounces) do
        local dd=Util.getDist(cPos,bm.position); if dd<10 or dd>8000 then continue end
        local sz=math.clamp(12*(300/dd),2,18); local rv,uv=cRot:getRightVector(),cRot:getUpVector(); local ba=alpha*0.9
        WorldDraw.drawLine(bm.position-rv*sz-uv*sz,bm.position+rv*sz+uv*sz,ba,0.6*ba,0,2.5,0)
        WorldDraw.drawLine(bm.position+rv*sz-uv*sz,bm.position-rv*sz+uv*sz,ba,0.6*ba,0,2.5,0)
    end
    local lp=self.smoothLanding
    if lp then
        local dd=Util.getDist(cPos,lp)
        if dd>10 and dd<8000 then
            local sz=math.clamp(22*(300/dd),5,30); local segs=16; local step=(2*math.pi)/segs
            local upD=gravity.upDirection or Vec3.new(0,0,1); local tang=Vec3.new(1,0,0)
            if math.abs(upD:dot(tang))>0.9 then tang=Vec3.new(0,1,0) end
            local rr=upD:cross(tang):getSafeNormal(); local fu=rr:cross(upD):getSafeNormal()
            local prev=lp+rr*sz; local ca=alpha*0.85
            for j=1,segs do local ang=j*step; local curr=lp+rr*(sz*math.cos(ang))+fu*(sz*math.sin(ang)); WorldDraw.drawLine(prev,curr,ca,0.25*ca,0.1*ca,2.5,0); prev=curr end
        end
    end
end
function BallPredictor:update(dt,ballObj,bv2,bp2,pls)
    local shouldHide=false
    if not config.predictorEnabled then shouldHide=true end
    if not ballObj then shouldHide=true end
    if goalCamTimer and goalCamTimer>0 then shouldHide=true end
    if startAnimActive then shouldHide=true end
    if postStartOrbitActive then shouldHide=true end
    if not shouldHide and self:checkHeld(ballObj,bp2,bv2,pls) then shouldHide=true end
    if not shouldHide and bv2:length()<40 then shouldHide=true end
    if shouldHide then self.fadeAlpha=math.max(0,self.fadeAlpha-dt*8)
    else self.fadeAlpha=math.min(1,self.fadeAlpha+dt*6) end
    if self.fadeAlpha>0.01 and ballObj then
        self.lastSimTime=self.lastSimTime+dt; local needResim=false
        if self.lastSimTime>=self.simInterval then needResim=true end
        if prevBallVel and Util.getDist(bv2,prevBallVel)>200 then needResim=true end
        if #self.points<2 then needResim=true end
        if needResim then self.lastSimTime=0; self:simulate(bp2,bv2) end
        self:updateSmooth(dt); self:draw(finalCamPos,finalCamRot,self.fadeAlpha)
    else
        if #self.points>0 then self.points={}; self.bounceMarkers={}; self.landingPoint=nil; self.smoothPoints={}; self.smoothBounces={}; self.smoothLanding=nil end
    end
end

local function handleInput()
    local function sw(m)
        if playerFollow then stopFollow() end
        curMode=m; goalCamTimer=0; camera.hideNearestHead=false
        isDribbling=false; dribbleTimer=0; dribbleCommentShown=false; fullKickoffReset()
    end
    if InputSystem.getKey(KB.mode1).down then sw(CameraMode.AutoCast) end
    if InputSystem.getKey(KB.mode2).down then sw(CameraMode.FreeCam) end
    if InputSystem.getKey(KB.mode3).down then sw(CameraMode.FirstPerson) end
    if InputSystem.getKey(KB.mode4).down then sw(CameraMode.ThirdPerson) end
    if InputSystem.getKey(KB.lock).down then isLocked=not isLocked; lockedPlayer=isLocked and curTarget or nil end
    if selectedArena and #selectedArena.players>0 and curMode~=CameraMode.FreeCam then
        if InputSystem.getKey(KB.nextP).down or InputSystem.getKey(GP.nxtP).down then
            curPlayerIdx=curPlayerIdx+1; if curPlayerIdx>#selectedArena.players then curPlayerIdx=1 end
            curTarget=selectedArena.players[curPlayerIdx]; lockedPlayer=curTarget; isLocked=true; switchTimer=0
        end
        if InputSystem.getKey(KB.prevP).down or InputSystem.getKey(GP.prvP).down then
            curPlayerIdx=curPlayerIdx-1; if curPlayerIdx<1 then curPlayerIdx=#selectedArena.players end
            curTarget=selectedArena.players[curPlayerIdx]; lockedPlayer=curTarget; isLocked=true; switchTimer=0
        end
    end
    if InputSystem.getKey(KB.nxtA).down or InputSystem.getKey(GP.nxtA).down then cycleArena(1) end
    if InputSystem.getKey(KB.prvA).down or InputSystem.getKey(GP.prvA).down then cycleArena(-1) end
    if InputSystem.getKey(KB.arena).down or InputSystem.getKey(GP.arena).down then local c=getClosest(camera.position); if c then selectArena(c) end end
    if InputSystem.getKey(KB.trail).down then config.ballTrailEnabled=not config.ballTrailEnabled; if not config.ballTrailEnabled then ballTrail={} end end
    if InputSystem.getKey(KB.outline).down then config.ballOutlineEnabled=not config.ballOutlineEnabled end
    if InputSystem.getKey(KB.marker).down then config.possessionMarkerEnabled=not config.possessionMarkerEnabled end
    if InputSystem.getKey(KB.debug).down then config.showDebug=not config.showDebug end
    if InputSystem.getKey(KB.spdUp).down then speedIdx=math.min(speedIdx+1,#speedGears) end
    if InputSystem.getKey(KB.spdDn).down then speedIdx=math.max(speedIdx-1,1) end
    local scroll=Input.getAnalog(Input.Key.MouseWheelAxis)
    if scroll~=0 then config.baseFOV=math.clamp(config.baseFOV-scroll*5,30,170) end
    if InputSystem.getKey(KB.fovR).down then config.baseFOV=90 end
    if InputSystem.getKey(GP.zIn).held then config.baseFOV=math.clamp(config.baseFOV-50*deltaTime,30,170) end
    if InputSystem.getKey(GP.zOut).held then config.baseFOV=math.clamp(config.baseFOV+50*deltaTime,30,170) end
    if selectedArena and ball then
        local onH=selectedArena:isPointOnHomeSide(ball.transform.position)
        local function jmp(idx)
            if playerFollow then stopFollow() end; goalCamTimer=0
            isDribbling=false; dribbleTimer=0; dribbleCommentShown=false; fullKickoffReset()
            local o=onH and selectedArena.home.data.overview[idx] or selectedArena.away.data.overview[idx]
            if o then camPos=o.position; camRot=o.rotation; local e2=o.rotation:euler(); rotEuler=Vec3.new(0,e2.y,e2.z) end
        end
        if InputSystem.getKey(KB.ov1).down then jmp(1) end
        if InputSystem.getKey(KB.ov2).down then jmp(2) end
        if InputSystem.getKey(KB.ov3).down then jmp(3) end
    end
end

function onGui()
    Gui.text("ORION CLEAN v1.1 | " .. MODE_NAMES[curMode])
    if isLocked then Gui.sameLine(); Gui.text("[LOCK]") end
    if isDribbling then Gui.sameLine(); Gui.text("[DRIB]") end
    if playerFollow then Gui.sameLine(); Gui.text("[F+]") end
    if startAnimActive then Gui.sameLine(); Gui.text("[START-ANIM]") end
    if postStartOrbitActive then Gui.sameLine(); Gui.text("[ORBIT]") end
    if collisionDebugHit then Gui.sameLine(); Gui.text("[COL! " .. string.format("%.0f", collisionDebugDist) .. "]") end
    if playerRayDebugHit then Gui.sameLine(); Gui.text("[PRAY! " .. string.format("%.0f", playerRayDebugDist) .. "]") end
    Gui.newLine()

    if config.showDebug then
        Gui.text("KickoffConfirmTimer: "..string.format("%.2f",kickoffConfirmTimer).."/"..kickoffConfirmRequired)
        Gui.text("KickoffFrames: "..kickoffBallInCenterFrames.."/"..kickoffBallInCenterRequired)
        Gui.text("KickoffConfirmed: "..tostring(kickoffConfirmed))
        Gui.text("GoalCooldown: "..string.format("%.1f",math.max(0,roundStartCooldownRequired-(totalTime-lastGoalTime))))
        if selectedArena then
            Gui.text("isKickoff: "..tostring(selectedArena.isKickoff))
            Gui.text("isGameActive: "..tostring(selectedArena.isGameActive))
            Gui.text("actionTimer: "..tostring(selectedArena.actionTimerSeconds))
            if ball and selectedArena.centerBox then Gui.text("BallInCenter: "..tostring(selectedArena.centerBox:checkPointIntersect(ball.transform.position))) end
        end
        Gui.text("CollisionOffset: "..string.format("%.1f",collisionOffset:length()).."  Vel: "..string.format("%.1f",collisionVelocity:length()))
        Gui.text("CollisionHit: "..tostring(collisionDebugHit).."  Dist: "..string.format("%.1f",collisionDebugDist))
        Gui.text("PlayerRayHit: "..tostring(playerRayDebugHit).."  Dist: "..string.format("%.1f",playerRayDebugDist))
        Gui.text("PlayerRayOffset: "..string.format("%.1f",playerRayOffset:length()).."  Vel: "..string.format("%.1f",playerRayVelocity:length()))
        Gui.newLine()
    end

    Gui.separatorText("Data Source")
    local frameCount=Util.getFrameCount()
    local srcLabel=readLocation==0 and "Live Game" or ("Replay "..readLocation)
    if Gui.beginCombo("Source",srcLabel) then
        if Gui.selectable("Live Game",readLocation==0) then readLocation=0; config.dataSource=0; arenas=nil; cachedGMCount=0 end
        for i=1,frameCount-1 do if Gui.selectable("Replay "..i,readLocation==i) then readLocation=i; config.dataSource=i; arenas=nil; cachedGMCount=0 end end
        Gui.endCombo()
    end

    if readLocation>0 then
        Gui.newLine(); Gui.separatorText("Replay Settings")
        config.replaySpeedOffset=Gui.sliderFloat("AutoCast Speed Offset",config.replaySpeedOffset,-1.0,1.0)
        local ef=math.max(0.05,1.0+config.replaySpeedOffset); local ep=math.max(0.05,config.particleSimSpeed+config.replaySpeedOffset)
        Gui.text("Camera factor: "..string.format("%.2f",ef).."x  |  Particle speed: "..string.format("%.2f",ep))
        if Gui.button("Reset Speed##rso") then config.replaySpeedOffset=0.0 end
    end

    Gui.newLine()
    Gui.text("Arena: "..(selectedArena and selectedArena.name or "-"))
    if Gui.button("Find##ar") then local c=getClosest(camera.position); if c then selectArena(c) end end
    Gui.sameLine(); if Gui.button("<##ar") then cycleArena(-1) end
    Gui.sameLine(); if Gui.button(">##ar") then cycleArena(1) end

    Gui.newLine(); Gui.separatorText("Camera")
    config.baseFOV=Gui.sliderFloat("FOV",config.baseFOV,30,170)
    config.camSmoothSpeed=Gui.sliderFloat("Smooth",config.camSmoothSpeed,1,20)
    config.camDistBase=Gui.sliderFloat("Distance (Base)",config.camDistBase,0,1500)
    config.camHeightBase=Gui.sliderFloat("Height (Base)",config.camHeightBase,0,1000)

    Gui.separatorText("Distance Limits")
    local ndMin=Gui.sliderFloat("Distance Min##dm",config.camDistMin or 0,0,500)
    local ndMax=Gui.sliderFloat("Distance Max##dx",config.camDistMax or 1500,50,2000)
    if ndMin<ndMax-20 then config.camDistMin=ndMin; config.camDistMax=ndMax; config.camDistBase=math.max(config.camDistMin,math.min(config.camDistMax,config.camDistBase)) end

    Gui.separatorText("Height Limits")
    local nhMin=Gui.sliderFloat("Height Min##hm",config.camHeightMin or 0,0,400)
    local nhMax=Gui.sliderFloat("Height Max##hx",config.camHeightMax or 1000,50,1500)
    if nhMin<nhMax-20 then config.camHeightMin=nhMin; config.camHeightMax=nhMax; config.camHeightBase=math.max(config.camHeightMin,math.min(config.camHeightMax,config.camHeightBase)) end

    Gui.separatorText("Dynamic Adjustments")
    config.camDistSpeedBonus=Gui.sliderFloat("Dist Speed Bonus",config.camDistSpeedBonus or 120,0,400)
    config.camHeightSpeedBonus=Gui.sliderFloat("Height Speed Bonus",config.camHeightSpeedBonus or 60,0,300)
    config.camDistSpreadBonus=Gui.sliderFloat("Dist Spread Bonus",config.camDistSpreadBonus or 80,0,300)
    config.camHeightSpreadBonus=Gui.sliderFloat("Height Spread Bonus",config.camHeightSpreadBonus or 45,0,200)
    config.camDistGoalPenalty=Gui.sliderFloat("Dist Goal Penalty",config.camDistGoalPenalty or 60,0,200)
    config.camHeightGoalBonus=Gui.sliderFloat("Height Goal Bonus",config.camHeightGoalBonus or 30,0,150)
    Gui.text(string.format("Live: Dist=%.0f  Height=%.0f",autoDist,autoHeight))
    if Gui.button("Reset Dist/Height##rdh") then
        config.camDistBase=220;config.camHeightBase=120;config.camDistMin=0;config.camDistMax=1500
        config.camHeightMin=0;config.camHeightMax=1000;config.camDistSpeedBonus=120;config.camHeightSpeedBonus=60
        config.camDistSpreadBonus=80;config.camHeightSpreadBonus=45;config.camDistGoalPenalty=60;config.camHeightGoalBonus=30
        autoDist=220;autoHeight=120
    end

    Gui.separatorText("Orbit & Lead")
    config.orbitBias=Gui.sliderFloat("Orbit Bias",config.orbitBias,0,1)
    config.leadAmount=Gui.sliderFloat("Lead",config.leadAmount,0,1)

    Gui.separatorText("Collision Avoidance (Proximity)")
    config.collisionAvoidEnabled=Gui.checkbox("Enable Proximity Rays",config.collisionAvoidEnabled)
    if config.collisionAvoidEnabled then
        config.collisionAvoidStrength=Gui.sliderFloat("Strength##ca",config.collisionAvoidStrength or 1.0,0.1,5.0)
        config.collisionAvoidRadius=Gui.sliderFloat("Detect Radius##ca",config.collisionAvoidRadius or 80,20,300)
        local hitTxt=collisionDebugHit and ("HIT  dist="..string.format("%.0f",collisionDebugDist)) or "clear"
        Gui.text("Status: "..hitTxt.."  |  Offset: "..string.format("%.1f",collisionOffset:length()))
        if Gui.button("Reset Collision##rc") then collisionOffset=Vec3.zeroVector; collisionVelocity=Vec3.zeroVector end
    end

    Gui.separatorText("Player-Ray (Cam to Player/Ball)")
    config.playerRayEnabled=Gui.checkbox("Enable Player-Ray",config.playerRayEnabled)
    if config.playerRayEnabled then
        config.playerRayStrength=Gui.sliderFloat("Strength##pr",config.playerRayStrength or 1.2,0.1,5.0)
        config.playerRayOffsetUp=Gui.sliderFloat("Up Offset##pr",config.playerRayOffsetUp or 25.0,5.0,150.0)
        local prTxt=playerRayDebugHit and ("HIT  dist="..string.format("%.0f",playerRayDebugDist)) or "clear"
        Gui.text("Status: "..prTxt.."  |  Offset: "..string.format("%.1f",playerRayOffset:length()))
        if Gui.button("Reset PlayerRay##rpr") then playerRayOffset=Vec3.zeroVector; playerRayVelocity=Vec3.zeroVector end
    end

    Gui.newLine(); Gui.separatorText("POV")
    if followCam then Gui.text("Follow+ OK") else Gui.text("Follow+ missing") end
    config.firstPersonFOV=Gui.sliderFloat("FP FOV",config.firstPersonFOV,60,170)
    config.thirdPersonRadius=Gui.sliderFloat("TP Radius",config.thirdPersonRadius,20,200)
    config.thirdPersonHeight=Gui.sliderFloat("TP Height",config.thirdPersonHeight,5,100)
    config.dribbleFirstPerson=Gui.checkbox("FP on Dribble",config.dribbleFirstPerson)
    config.dribbleHoldTime=Gui.sliderFloat("Dribble Hold",config.dribbleHoldTime,0.3,3)
    if Gui.beginCombo("Dribble Look",LOOK_DIR_NAMES[config.dribbleLookDirection] or "Head") then
        for i,n in ipairs(LOOK_DIR_NAMES) do if Gui.selectable(n,config.dribbleLookDirection==i) then config.dribbleLookDirection=i end end
        Gui.endCombo()
    end

    Gui.newLine(); Gui.separatorText("Goals")
    if Gui.beginCombo("Style",GOAL_STYLES[config.goalExplosionStyle] or "Classic") then
        for i,n in ipairs(GOAL_STYLES) do if Gui.selectable(n,config.goalExplosionStyle==i) then config.goalExplosionStyle=i end end
        Gui.endCombo()
    end
    config.goalExplosionEmbers=Gui.sliderInt("Embers",config.goalExplosionEmbers,50,500)
    config.goalCamEnabled=Gui.checkbox("Goal Camera",config.goalCamEnabled)
    config.goalCamDuration=Gui.sliderFloat("Cam Dur",config.goalCamDuration,1,6)
    config.goalCamDistance=Gui.sliderFloat("Cam Dist",config.goalCamDistance,50,800)
    config.goalCamHeight=Gui.sliderFloat("Cam H",config.goalCamHeight,10,400)
    config.startAnimDuration=Gui.sliderFloat("Start Anim",config.startAnimDuration,1,8)

    Gui.newLine(); Gui.separatorText("Auto-Clip")
    Gui.text("OBS Replay Buffer Clips:")
    config.clipHomeGoals=Gui.checkbox("Clip Home Goals",config.clipHomeGoals)
    config.clipAwayGoals=Gui.checkbox("Clip Away Goals",config.clipAwayGoals)
    local cs=""
    if config.clipHomeGoals and config.clipAwayGoals then cs="All Goals" elseif config.clipHomeGoals then cs="Home Only" elseif config.clipAwayGoals then cs="Away Only" else cs="Off" end
    Gui.text("Status: "..cs.." | Clips: "..goalCount)

    Gui.newLine(); Gui.separatorText("Visuals")
    config.ballTrailEnabled=Gui.checkbox("Trail",config.ballTrailEnabled)
    Gui.sameLine(); config.ballOutlineEnabled=Gui.checkbox("Outline",config.ballOutlineEnabled)
    config.possessionMarkerEnabled=Gui.checkbox("Marker",config.possessionMarkerEnabled)
    Gui.sameLine(); config.ballImpactEnabled=Gui.checkbox("Impact",config.ballImpactEnabled)
    config.cameraShakeEnabled=Gui.checkbox("Shake",config.cameraShakeEnabled)
    config.predictorEnabled=Gui.checkbox("Predictor",config.predictorEnabled)
    config.vibrance=Gui.sliderInt("Vibrance",config.vibrance,1,6)
    config.particleSimSpeed=Gui.sliderFloat("Particle Spd",config.particleSimSpeed,0.1,2)

    Gui.newLine()
    if Gui.button("Save") then saveConfig() end
    Gui.sameLine()
    if Gui.button("Test Goal") and selectedArena then
        local tc2=(selectedArena.transform.position-selectedArena.away.goal.position):getSafeNormal()
        fireGoalExplosion(selectedArena.away.goal.position+tc2*60,selectedArena.away.goal.rotation*Quat.fromEuler(0,0,180),selectedArena.home.color,Util.TeamIndex.HomeTeam)
    end
    Gui.sameLine()
    if Gui.button("Start") and selectedArena then
        fullKickoffReset(); startAnimActive=true; startAnimTimer=0; startAnimFirstFrame=true; fireGameStartParticles()
    end
    Gui.sameLine()
    if Gui.button("Reset Kickoff") then fullKickoffReset() end
    Gui.newLine(); Gui.text("[1-4]Mode [Q/E]Arena [A/D]Player [L]Lock [7-9]OV [X]Debug")

    if config.showDebug then
        Gui.newLine(); Gui.separatorText("Debug")
        if selectedArena then
            Gui.text("Target: "..(curTarget and curTarget.playerName or "-").."  Players: "..#selectedArena.players)
            Gui.text("Score: "..selectedArena.home.score.." - "..selectedArena.away.score)
            Gui.text("GCam: "..string.format("%.1f",goalCamTimer))
        end
        Gui.text("FOV: "..string.format("%.0f",camFOV))
        Gui.text("Possess: "..(possession.player and possession.player.playerName or "-"))
        Gui.text("Pred: pts="..#BallPredictor.smoothPoints.."  alpha="..string.format("%.2f",BallPredictor.fadeAlpha))
        Gui.text("Particles: "..#ParticleSystem.particles)
        Gui.text("autoDist="..string.format("%.0f",autoDist).."  autoHeight="..string.format("%.0f",autoHeight))
        Gui.text(string.format("ColOff=%.1f  ColVel=%.1f  ColDist=%.1f",collisionOffset:length(),collisionVelocity:length(),collisionDebugDist))
        Gui.text(string.format("PRayOff=%.1f  PRayVel=%.1f  PRayDist=%.1f",playerRayOffset:length(),playerRayVelocity:length(),playerRayDebugDist))
        if ball then Gui.text("Ball spd: "..string.format("%.0f",(ball.velocity or Vec3.zeroVector):length())) end
        Gui.text("OrbitAngle: "..string.format("%.2f",orbitAngle).."  OrbitVel: "..string.format("%.2f",orbitAngleVel))
    end
end

function main()
    loadTime=os.clock(); readLocation=config.dataSource or 0; goalCount=config.goalCount or 0
    camera.rotationSmoothing=0; camera.positionSmoothing=0
    camera.position=camPos; camera.rotation=camRot; camera.fieldOfView=camFOV
    camera.hideNearestHead=false; camera.showNameTags=true
    rotEuler=camRot:euler(); smoothBallPos=camPos; smoothBallVel=Vec3.zeroVector
    finalCamPos=camPos; finalCamRot=camRot; finalCamFOV=camFOV
    ParticleSystem.vibrance=config.vibrance; ParticleSystem.speed=config.particleSimSpeed
    lastGoalTime=-99; fullKickoffReset()
    followCam=getCameraById(followId)
    if followCam then
        sendMessage(followCam,{getMainProcessCallback=function(fn) followTick=fn end,versionCallback=function(v) followPlussVersion=v end})
    end
end

function onTransitionBegin(info)
    local first=os.clock()<=loadTime+1
    if first then camPos=Vec3.new(0,0,500); camRot=Quat.fromEuler(0,-30,0)
    elseif info then
        if info.startPosition then camPos=info.startPosition end
        if info.startRotation then camRot=info.startRotation end
    end
    local e=camRot:euler(); rotEuler=Vec3.new(0,e.y,e.z)
    smoothBallPos=camPos; smoothBallVel=Vec3.zeroVector
    finalCamPos=camPos; finalCamRot=camRot; finalCamFOV=camFOV
    lastGoalTime=-99; fullKickoffReset()
    collisionOffset=Vec3.zeroVector; collisionVelocity=Vec3.zeroVector
    playerRayOffset=Vec3.zeroVector; playerRayVelocity=Vec3.zeroVector
    alwaysTick=true; camera.rotationSmoothing=0; camera.positionSmoothing=0
    camera.hideNearestHead=false; camera.showNameTags=true
    camera.position=camPos; camera.rotation=camRot; camera.fieldOfView=camFOV
end

function tick(dt)
    if not camera.isActive then
        if not camera.isFollowed then alwaysTick=nil; if playerFollow then stopFollow() end end
        return
    end
    WorldDraw.clear()
    deltaTime=dt; totalTime=totalTime+dt
    ParticleSystem.vibrance=config.vibrance; ParticleSystem.speed=getEffectiveParticleSpeed()

    local gmCount=#SpectatorGamemodes.listGamemodeIds()
    if cachedGMCount~=gmCount or arenas==nil then
        arenas=getArenas(); arenaKeys={}
        if arenas then
            for k in arenas do arenaKeys[#arenaKeys+1]=k end; table.sort(arenaKeys)
            if #arenaKeys>0 and not selectedArena then selectArena(arenas[arenaKeys[1]]) end
        end
        cachedGMCount=gmCount
    end

    handleInput()

    if selectedArena then selectedArena.readLocation=readLocation; selectedArena:tick(); ball=selectedArena.ball end
    if selectedArena then checkGoals(); checkKickoffCamera(); checkKickoffParticles() end

    local players=selectedArena and selectedArena.players or {}
    local bp=ball and ball.transform.position or Vec3.zeroVector
    local bv=ball and (ball.velocity or Vec3.zeroVector) or Vec3.zeroVector

    if #players>0 and ball then updatePossession(players,bp,dt); checkImpact(bp,bv)
    else possession.player=nil; dribbleTimer=0; isDribbling=false; dribbleCommentShown=false end

    local special=false
    if updateGoalCam(dt) then special=true end
    if not special and updateStartAnim(dt) then special=true end
    if not special and updatePostStartOrbit(dt) then special=true end

    if not special then
        if curMode==CameraMode.FirstPerson then if not fpCam(dt) then freeCam(dt) end
        elseif curMode==CameraMode.ThirdPerson then if not tpCam(dt) then freeCam(dt) end
        elseif curMode==CameraMode.FreeCam then freeCam(dt)
        elseif curMode==CameraMode.AutoCast then if ball then autoCam(dt,players,bp,bv) else freeCam(dt) end
        else freeCam(dt) end
    end

    if special then
        playerRayOffset   = Util.dampVec3(playerRayOffset,   Vec3.zeroVector, 8, dt)
        playerRayVelocity = Util.dampVec3(playerRayVelocity, Vec3.zeroVector, 8, dt)
    end

    updateShake(dt)
    local useFollow=playerFollow and (curMode==CameraMode.FirstPerson or curMode==CameraMode.ThirdPerson) and followCam and not special
    if not useFollow then
        camera.position=camPos+camShake; camera.rotation=camRot; camera.fieldOfView=camFOV
        if curMode~=CameraMode.FirstPerson and not (curMode==CameraMode.AutoCast and isDribbling and config.dribbleFirstPerson) then camera.hideNearestHead=false end
    else camera.position=camera.position+camShake end

    finalCamPos=camera.position; finalCamRot=camera.rotation; finalCamFOV=camera.fieldOfView
    prevBallVel=bv; prevBallPos=bp

    if ball then updateTrail(bp,bv,dt); drawTrail(); drawOutline() end
    drawMarker(); drawFlash(); tickBlackHoleEffects(dt)
    BallPredictor:update(dt,ball,bv,bp,players)

    if readLocation>0 then
        local lr=Replay.listLoaded()
        if readLocation<=#lr then ParticleSystem.replay=Replay.getByIndex(readLocation) else ParticleSystem.replay=nil end
    else ParticleSystem.replay=nil end
    ParticleSystem:tick()
end