metadata = {
	name = "Sideline Cam (COMP BUILD)",
	description = "4v4 automated sideline dolly camera with arena selection, ball tracking, automated zoom (FOV), automated side switching, endzone riser, keyboard/mouse controls, and somewhat documented GUI. Implementation by Yuki, ideation by Mozzy.",
	authors = { "Yuki.10", "Mozzy" },
	version = "1.6",
	defaultKeybind = "NumPadFour",
}

local firstTransition = true

-- keybinds
local nameKey = Input.Key.N
local sideKey = Input.Key.L
local saveKey = Input.Key.S
local arenaSwapKey = Input.Key.A
local autozoomKey = Input.Key.Z
local endzoneKey = Input.Key.E
local hookKey = Input.Key.C
local upKey = Input.Key.Up
local downKey = Input.Key.Down

-------------------------------------------------------------------
-------- camera settings ------------------------------------------
-------------------------------------------------------------------
local MINFOV = 1
local MAXFOV = 170
local ZOOMSPEED = 5
local fieldOfView = config.fieldOfView or 60
local fieldOfViewSmoothing = config.fieldOfViewSmoothing or 0.05
local rotationSmoothing = config.rotationSmoothing or 0.3
local positionSmoothing = config.positionSmoothing or 0.3
camera.showNameTags = if config.showNameTags ~= nil then config.showNameTags else true
local nearClippingPlane = config.nearClippingPlane or 0.001
camera.nearClippingPlane = nearClippingPlane

local arcEnabled = if config.arcEnabled ~= nil then config.arcEnabled else false
local endzoneHookEnabled = if config.endzoneHookEnabled ~= nil then config.endzoneHookEnabled else true
local ballHeightOffset = config.ballHeightOffset or 200
local ceiling = 1329.671
local minHeightAboveGround = 10
local maxBallHeight = config.maxBallHeight or 1329
local currentSide = config.currentSide or 1
local currentRow = config.currentRow or 1
local currentArena = config.currentArena or "Alpha-01"
local autoArenaEnabled = config.autoArenaEnabled or false
local autoArenaPlayers = config.autoArenaPlayers or {}
local autoArenaNewPlayer = ""
local autoSwitchSides = if config.autoSwitchSides ~= nil then config.autoSwitchSides else true
local sideSwitchDistance = config.sideSwitchDistance or 2093
local sideSwitchWidth = 1000
local sidelineLength = config.sidelineLength or 4000
local sideSwitchInstant = if config.sideSwitchInstant ~= nil then config.sideSwitchInstant else true
local sewerSwitchCooldown = config.sewerSwitchCooldown or 3.0
local sewerCooldownTimer = 0.0
local currentSewerCamPos = nil
local isCurrentlyInSewer = false
local currentArenaUp = nil -- per-arena up direction (set each tick from arena rotation)
local arcScale = 1e-4 / 2 -- height increase per squared distance from midfield line
local hookScaleX = config.hookScaleX or 0
local hookScaleY = config.hookScaleY or 1.4

local autozoom = config.autozoom or {
	enabled = true,
	targetFrac = 0.035,
	ballDiameter = 40.0,
	followSpeed = 30.0,
}

-- scoreboard and stats data
local gameEvents = {}
local currentRound = 0
local wasGameRunning = false
local prevScore0 = 0
local prevScore1 = 0
local lastGoalScorerName = "N/A"
local lastGoalTeam = -1
local lastTouchPlayer = nil
local currentPlayStatus = ""
local lastTouchesTeam0 = {}
local lastTouchesTeam1 = {}

local playerGoalCounts = {}
local playerAssistCounts = {}
local playerPassAttempts = {}
local playerPassCompletions = {}
local playerTurnovers = {}
local playerSteals = {}
local playerInterceptions = {}

local scuffleCooldown = config.scuffleCooldown or 1.0
local tackleDistance = config.tackleDistance or 500

local lastTouchTimestamp = 0.0
local lastToucherInPossession = nil -- track whoever has "clear" possession

-- ball touch detection state
local prevBallVel = nil
local VELOCITY_CHANGE_THRESHOLD = config.velocityChangeThreshold or 200
local TOUCH_PROXIMITY_RADIUS = config.touchProximityRadius or 150
local HAND_COLLISION_BONUS_RADIUS = config.handCollisionBonusRadius or 80


-- hardcoded arena positions based on gamemode slot id transform positions
-- will update this to use the values directly from SpectatorGamemodes
-- note that up is not z+, so we use gravity.upDirection

local arena2Slot = {
	["Alpha-01"] = "Alpha 01",
	["Alpha-02"] = "Alpha 02",
	["Alpha-03"] = "Alpha 03",
	["Beta-01"] = "Beta 01",
	["Beta-02"] = "Beta 02",
	["Beta-03"] = "Beta 03",
	["Gamma-01"] = "Gamma 01",
	["Gamma-02"] = "Gamma 02",
	["Gamma-03"] = "Gamma 03",
}

local ARENAS

-- local ARENARADIUSLENGTH = 4164
-- local ARENARADIUSWIDTH = 2929
-- height: (-85, 1330)

-- sewer width radius = 850
-- sewer length radius = 1724
-- sewer height lower = -85
-- sewer height upper = 147
--                                 forward, 	  right,       up
-- sewer camera position offset: +- 487.982, +- 842.255, +133.541

local transitionBeginArenas = {
	["Alpha-01"] = { x = 2000.0, y = 6000.0, z = -8500.0 },
	["Alpha-02"] = { x = 2000.0, y = -6000.0, z = -8475.0 },
	["Alpha-03"] = { x = 2000.0, y = -18000.0, z = -8500.0 },
	["Beta-01"] = { x = 9361.2, y = 6000.0, z = 4250.0 },
	["Beta-02"] = { x = 9361.2, y = -6000.0, z = 4250.0 },
	["Beta-03"] = { x = 9361.2, y = -18000.0, z = 4250.0 },
	["Gamma-01"] = { x = -9361.2, y = 6000.0, z = 4250.0 },
	["Gamma-02"] = { x = -9361.2, y = -6000.0, z = 4250.0 },
	["Gamma-03"] = { x = -9361.2, y = -18000.0, z = 4250.0 },
}

local POSITIONS = { "01", "02", "03" }
local ARENA_GROUPS = { "Alpha", "Beta", "Gamma" }

-- sideline plane corners
local CORNERS = {
	{ label = "NW", sx = 1, sy = 1 },
	{ label = "NE", sx = -1, sy = 1 },
	{ label = "SW", sx = 1, sy = -1 },
	{ label = "SE", sx = -1, sy = -1 },
}
local CORNERS_BY_DIR = {}
for _, c in ipairs(CORNERS) do
	CORNERS_BY_DIR[c.label] = { x = c.sx, y = c.sy }
end

-- drawing settings
local drawBallOutline = if config.drawBallOutline ~= nil then config.drawBallOutline else true
local visible = false

-- post process settings
local yukiCamSets = if config.yukiCamSets ~= nil then config.yukiCamSets else false

-- ball trail
local trail: { { p: Vec3, t: number } } = {}
local simTime = 0.0
local trailSeconds = config.trailSeconds or 0.15
local BALL_RADIUS = 17.5
local searchRadiusMult = config.searchRadiusMult or 1.53
local TRAIL_HEAD_OFFSET = config.TRAIL_HEAD_OFFSET or 1
local glowMultiplier = config.glowMultiplier or 1.5
local debugDrawSearch = false
local debugDrawPossession = false
local MAX_THICKNESS = 25.0
local MIN_THICKNESS = 1.0

-- medal clip for these players
local newWhitelistName = ""
local whitelistEnabled = if config.whitelistEnabled ~= nil then config.whitelistEnabled else false
local whitelist = config.whitelist or {}

-- cache game state/data to improve performance (reduce redundant fn calls)
local currentFrame = nil
local currentGameData = nil
local currentSlotId = nil
local currentArenaPlayers = {}
local currentTeam0Players = {}
local currentTeam1Players = {}

-- triggers
local goalTriggerString = "GOAL_SCORED_MEDAL_TRIGGER"
local chapterTriggerString = "CHAPTER_TRIGGER"
local roundStartTriggerString = "ROUND_STARTED_TRIGGER"
local roundEndTriggerString = "ROUND_ENDED_TRIGGER"
local startRecordingTriggerString = "START_RECORDING_TRIGGER"
local stopRecordingTriggerString = "STOP_RECORDING_TRIGGER"

local RECORDING_STATE = "STOPPED"
local TRIGGER_HOLD_DURATION = 1.0
local TRIGGER_COOLDOWN = 5.0
local triggerStartTimer = 0.0
local triggerEndTimer = 0.0
local triggerCooldownTimer = 0.0
local masterPlayerName = config.masterPlayerName or "Yuki.10"

local CONFIRMATION_DURATION = 2.0
local CONFIRMATION_DISTANCE = 300
local showConfirmationTimer = 0.0
local confirmationTargetPosition = nil
local confirmationTargetRotation = nil

-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------

local function tableCount(t)
	local count = 0
	for _ in pairs(t) do
		count += 1
	end
	return count
end

local function initializeArenas()
	ARENAS = {}
	for k, v in pairs(arena2Slot) do
		ARENAS[k] = SpectatorGamemodes.getGamemode(v)
		if ARENAS[k] == nil then
			-- print("Warning: Failed to get gamemode for " .. k)
			continue
		end
	end
	if tableCount(ARENAS) == 9 then
		print("Arenas initialized.")
	end
end

function initializeConfig(defaultConfig)
	for key, value in pairs(defaultConfig) do
		if config[key] == nil then
			config[key] = value
		end
	end
end

local function saveToConfig()
	config.fieldOfView = fieldOfView
	config.fieldOfViewSmoothing = fieldOfViewSmoothing
	config.rotationSmoothing = rotationSmoothing
	config.positionSmoothing = positionSmoothing
	config.showNameTags = camera.showNameTags
	config.nearClippingPlane = nearClippingPlane
	config.arcEnabled = arcEnabled
	config.endzoneHookEnabled = endzoneHookEnabled
	config.hookScaleX = hookScaleX
	config.hookScaleY = hookScaleY
	config.ballHeightOffset = ballHeightOffset
	config.maxBallHeight = maxBallHeight
	config.currentSide = currentSide
	config.currentRow = currentRow
	config.currentArena = currentArena or "Alpha-01"
	config.autoSwitchSides = autoSwitchSides
	config.sideSwitchDistance = sideSwitchDistance
	config.sidelineLength = sidelineLength
	config.sideSwitchInstant = sideSwitchInstant
	config.sewerSwitchCooldown = sewerSwitchCooldown
	config.drawBallOutline = drawBallOutline
	config.yukiCamSets = yukiCamSets
	config.autozoom = autozoom
	-- Debug: print config values (uncomment if needed)
	-- for key, value in pairs(config) do
	-- 	print(key .. ": " .. tostring(value))
	-- end
	config.searchRadiusMult = searchRadiusMult
	config.trailSeconds = trailSeconds
	config.TRAIL_HEAD_OFFSET = TRAIL_HEAD_OFFSET
	config.glowMultiplier = glowMultiplier

	config.whitelist = whitelist
	config.whitelistEnabled = whitelistEnabled
	config.masterPlayerName = config.masterPlayerName

	-- touch detection parameters
	config.scuffleCooldown = scuffleCooldown
	config.tackleDistance = tackleDistance
	config.velocityChangeThreshold = VELOCITY_CHANGE_THRESHOLD
	config.touchProximityRadius = TOUCH_PROXIMITY_RADIUS
	config.handCollisionBonusRadius = HAND_COLLISION_BONUS_RADIUS

	-- auto-arena settings
	config.autoArenaEnabled = autoArenaEnabled
	config.autoArenaPlayers = autoArenaPlayers
	saveConfig()
end

function main()
	initializeConfig({
		fieldOfView = 60,
		fieldOfViewSmoothing = 0.05,
		rotationSmoothing = 0.3,
		positionSmoothing = 0.3,
		showNameTags = true,
		nearClippingPlane = 0.001,
		arcEnabled = false,
		endzoneHookEnabled = true,
		hookScaleX = 0.0,
		hookScaleY = 1.4,
		ballHeightOffset = 200,
		maxBallHeight = 1329, -- roughly arena ceiling
		currentSide = 1,
		currentRow = 1,
		currentArena = "Alpha-01",
		autoSwitchSides = true,
		sideSwitchDistance = 2093,
		sideSwitchInstant = true,
		sewerSwitchCooldown = 3,
		sidelineLength = 4000,
		drawBallOutline = true,
		yukiCamSets = false,
		autozoom = {
			enabled = true,
			targetFrac = 0.035,
			ballDiameter = 40.0,
			followSpeed = 30.0,
		},
		searchRadiusMult = 2.0,
		trailSeconds = 0.2,
		TRAIL_HEAD_OFFSET = 1,
		glowMultiplier = 1.5,

		whitelist = {},
		whitelistEnabled = false,
		masterPlayerName = "Yuki.10",

		-- touch detection defaults
		scuffleCooldown = 1.0,
		tackleDistance = 500,
		velocityChangeThreshold = 200,
		touchProximityRadius = 150,
		handCollisionBonusRadius = 80,

		-- auto-arena defaults
		autoArenaEnabled = false,
		autoArenaPlayers = {},
	})
end

function onTransitionBegin(transitionInfo: Transition)
	if firstTransition then
		transitionInfo.length = 0
		currentArena = config.currentArena or "Alpha-01"
		camera.position = transitionBeginArenas[currentArena]
		camera.rotationSmoothing = rotationSmoothing
		camera.positionSmoothing = positionSmoothing
		camera.fieldOfView = fieldOfView
		camera.fieldOfViewSmoothing = fieldOfViewSmoothing
		camera.showNameTags = if config.showNameTags ~= nil then config.showNameTags else true
		print("Initialized")
	end
	firstTransition = false
end

local function formatTime(totalSeconds)
	if totalSeconds < 0 then
		totalSeconds = 0
	end
	local minutes = math.floor(totalSeconds / 60)
	local seconds = math.floor(totalSeconds % 60)
	return string.format("%d:%02d", minutes, seconds)
end

local function resetStats()
	gameEvents = {}
	playerGoalCounts = {}
	playerAssistCounts = {}
	playerPassAttempts = {}
	playerPassCompletions = {}
	playerTurnovers = {}
	playerSteals = {}
	playerInterceptions = {}
	lastTouchesTeam0 = {}
	lastTouchesTeam1 = {}

	-- reset state variables
	lastGoalScorerName = "N/A"
	lastGoalTeam = -1
	lastTouchTimestamp = 0.0
	lastToucherInPossession = nil
	lastTouchPlayer = nil

	currentRound = 0
	wasGameRunning = false
end

local function logGameEvent(gameTime, eventType, player1, player2, teamIndex)
	local event = {
		timestamp = (gameTime and formatTime(gameTime)) or "0:00",
		type_ = eventType,
		player1 = player1 or "N/A",
		player2 = player2 or "N/A",
		team = teamIndex, -- pix=0, sam=1
	}
	table.insert(gameEvents, event)
end

local function getAllPlayersFromStats()
	local allPlayers = {}
	local playerSet = {}

	local statTables = {
		playerGoalCounts,
		playerAssistCounts,
		playerPassAttempts,
		playerPassCompletions,
		playerTurnovers,
		playerSteals,
		playerInterceptions,
	}

	for _, statTable in ipairs(statTables) do
		for playerName, _ in pairs(statTable) do
			playerSet[playerName] = true
		end
	end

	for playerName, _ in pairs(playerSet) do
		table.insert(allPlayers, playerName)
	end
	table.sort(allPlayers)
	return allPlayers
end

local function exportGameLog()
	local gameData = currentGameData
	-- local slotId = currentSlotId
	local team0Name = "Team 0"
	local team1Name = "Team 1"
	local score0 = prevScore0
	local score1 = prevScore1

	if gameData and gameData.teams and #gameData.teams >= 2 then
		local arena = (ARENAS and ARENAS[currentArena])
		if arena then
			local teamColors = arena:getTeamColorsArray()
			team0Name = (teamColors[1] and teamColors[1].teamName) or team0Name
			team1Name = (teamColors[2] and teamColors[2].teamName) or team1Name
		end
		score0 = gameData.teams[1].score
		score1 = gameData.teams[2].score
	end

	local gameTime = (gameData and formatTime(gameData.timeSeconds)) or "N/A"
	local status = (gameData and gameData.isGameRunning and "Running") or "Not Running"

	print("================================================================")
	print("                     DRIFTBALL GAME LOG")
	print("================================================================")
	print(string.format("Server: %s", Network.getCurrentServer()))
	print(string.format("Arena: %s", currentArena or "N/A"))
	print(string.format("Game Clock: %s (%s)", gameTime, status))
	print(string.format("Rounds Played: %d", currentRound))
	print(string.format("FINAL SCORE: %s [%d] - [%d] %s", team0Name, score0, score1, team1Name))
	print("----------------------------------------------------------------")
	print("                     PLAYER STATS (TOTALS)")
	print("----------------------------------------------------------------")
	print(string.format("%-25s | G | A | P (C/A) | TO | STL | INT", "Player"))
	
	local allPlayers = getAllPlayersFromStats()
	for _, playerName in ipairs(allPlayers) do
		local g = playerGoalCounts[playerName] or 0
		local a = playerAssistCounts[playerName] or 0
		local pc = playerPassCompletions[playerName] or 0
		local pa = playerPassAttempts[playerName] or 0
		local to = playerTurnovers[playerName] or 0
		local stl = playerSteals[playerName] or 0
		local int = playerInterceptions[playerName] or 0

		print(string.format(
			"%-25s | %d | %d | %d/%d     | %d  | %d   | %d",
			playerName, g, a, pc, pa, to, stl, int
		))
	end
	
	print("----------------------------------------------------------------")
	print("                    INDIVIDUAL EVENT LOG")
	print("----------------------------------------------------------------")
	print(string.format("%-8s | %-13s | %-25s | %-25s | Team", "Time", "Event", "Player 1", "Player 2"))
	
	for _, event in ipairs(gameEvents) do
		local teamName = "N/A"
		if event.team == 0 then
			teamName = team0Name
		elseif event.team == 1 then
			teamName = team1Name
		end
	
		print(string.format(
			"[%-6s] | %-13s | %-25s | %-25s | %s",
			event.timestamp,
			event.type_,
			event.player1,
			event.player2,
			teamName
		))
	end
	
	print("================================================================")
	print("                         END OF LOG")
	print("================================================================")
	print("Log export complete.")
end

------------------------------------------------------
-- game helpers
------------------------------------------------------
local function isClipAllowed(scorerName)
	if not whitelistEnabled then
		return true
	end

	if not scorerName or scorerName == "" or scorerName == "N/A" then
		return false
	end

	local scorerLower = string.lower(scorerName)
	for _, name in ipairs(whitelist) do
		if string.lower(name) == scorerLower then
			return true -- found a match
		end
	end

	return false -- no match
end

------------------------------------------------------
-- arena helpers
------------------------------------------------------
local function cycleArenaGroup(name: string, reverse: boolean?)
	local group, pos = string.match(name, "(.*)-(.*)")
	if not group or not pos then
		return name
	end
	-- cycle through Alpha -> Beta -> Gamma -> Alpha (or reverse)
	local currentIdx = 1
	for i, g in ipairs(ARENA_GROUPS) do
		if g == group then
			currentIdx = i
			break
		end
	end
	if reverse then
		currentIdx -= 1
		if currentIdx < 1 then
			currentIdx = #ARENA_GROUPS
		end
	else
		currentIdx += 1
		if currentIdx > #ARENA_GROUPS then
			currentIdx = 1
		end
	end
	lastTouchPlayer = nil
	return ARENA_GROUPS[currentIdx] .. "-" .. pos
end

local function cycleArenaName(name: string, reverse)
	reverse = reverse or false
	local side, _ = string.match(name, "(.*)-(.*)")
	if side == nil then
		return name
	end
	if reverse then
		currentRow -= 1
		if currentRow < 1 then
			currentRow = #POSITIONS
		end
	else
		currentRow += 1
		if currentRow > #POSITIONS then
			currentRow = 1
		end
	end
	lastTouchPlayer = nil
	return side .. "-" .. POSITIONS[currentRow]
end

local function getWorldData(origin, arenaUp)
	local axisY = Vec3.new(0, 1, 0)
	local up = arenaUp and arenaUp:getSafeNormal() or gravity.upDirection:getSafeNormal()
	local right = (axisY:cross(up)):getSafeNormal()
	local forward = up:cross(right):getSafeNormal()
	return up, right, forward, axisY
end

local function getCamVectors()
	-- use right hand rule to determine cross product of vectors
	-- NOTE: argument order matters!
	local camRot = camera:getSmoothedRotation()
	local forward = camRot:rotateVector(Vec3.forwardVector):getSafeNormal()
	local worldUp = currentArenaUp or gravity.upDirection
	if math.abs(forward:dot(worldUp)) > 0.999 then
		worldUp = Vec3.rightVector
	end
	local right = forward:cross(worldUp):getSafeNormal()
	local up = right:cross(forward):getSafeNormal()
	return up, right, forward
end

local function getHeightAboveOrigin(pos: Vec3, origin: Vec3)
	-- get the height difference between an object's position and the arena origin
	-- along the arena up direction
	local displacement = pos - origin
	local up = currentArenaUp or gravity.upDirection:getSafeNormal()
	return displacement:dot(up)
end

local function isBelow(up: Vec3, pos: Vec3, origin: Vec3, offset: number | Vec3)
	-- check if pos is below a plane defined by origin + offset * upDirection
	-- offset can be a number (height above origin) or a vector (absolute offset from origin)
	-- if offset is nil, use ceiling
	local newOffset = (offset ~= nil) and offset or ceiling

	local kind = (typeof and typeof(newOffset)) or type(newOffset)
	local planePoint
	if kind == "number" then
		planePoint = origin + up * newOffset
	else -- assume vector offset
		planePoint = origin + newOffset
	end

	return (pos - planePoint):dot(up) < 0
end

local function endzoneHeightAdjust(ballPos: Vec3, arenaCenter: Vec3)
	if not arcEnabled then
		return 0
	end

	local dy = ballPos.y - arenaCenter.y
	return arcScale * (dy * dy) -- quadratic offset
end

local function endzoneHookAdjust(ballLen, sidelineLen)
	if not endzoneHookEnabled then
		return 0, 0
	end

	local quarterline = sidelineLen / 2
	local absBallLen = math.abs(ballLen)
	local actualHookScaleX = hookScaleX * 1e-4
	local actualHookScaleY = hookScaleY * 1e-4

	if absBallLen > quarterline then
		local distPastQuarter = absBallLen - quarterline
		local distPastSquared = distPastQuarter * distPastQuarter
		local x_offset = actualHookScaleX * distPastSquared
		local y_offset = actualHookScaleY * distPastSquared
		return x_offset, y_offset
	end

	return 0, 0
end

-- auto switch update
local function autoSwitchSidesUpdate(ballWidth)
	if autoSwitchSides then
		if
			(currentSide == 1 and ballWidth < -sideSwitchWidth)
			or (currentSide == -1 and ballWidth > sideSwitchWidth)
		then
			-- switch sides
			currentSide *= -1
		end
	end
end

local function getBallPosVel(arena, balls, up, right, yAxis)
	if balls and #balls > 0 then
		local halfWidth = 3000
		local halfLength = 4200
		local lowerHeight = -85
		local upperHeight = 1330

		local bestDist = math.huge
		local closestBall = nil
		for _, ball in ipairs(balls) do
			if ball.type == 1 then
				local ballPos = ball.transform.position
				local relPos = ballPos - arena

				local lclX = relPos:dot(right)
				local lclY = relPos:dot(yAxis)
				local lclZ = relPos:dot(up)
				if 
					math.abs(lclX) <= halfWidth
					and math.abs(lclY) <= halfLength
					and lclZ >= lowerHeight
					-- and isBelow(up, ballPos, arena, upperHeight)
				then
					local dist = (ballPos - arena):length()
					if dist < bestDist then -- and isBelow(gravity.upDirection, ball.transform.position, arena, upperHeight) then
						closestBall = ball
						bestDist = dist
					end
				end
			end
		end
		if closestBall then
			return closestBall.transform.position, closestBall.velocity
		end
	end
	return nil, nil
end

local function isBallInSewer(ballPos, arenaCenter, wUp, wRight, yAxis)
	local sewerHalfWidth = 850
	local sewerHalfLength = 1096
	local sewerLowerHeight = -85
	local sewerUpperHeight = 147

	local relPos = ballPos - arenaCenter
	local lclX = relPos:dot(wRight)
	local lclY = relPos:dot(yAxis)
	local lclZ = relPos:dot(wUp)

	if
		math.abs(lclX) <= sewerHalfWidth
		and math.abs(lclY) <= sewerHalfLength
		-- and lclZ >= sewerLowerHeight
		and lclZ <= sewerUpperHeight
	then
		return true
	end

	return false
end

local function getSewerCameraPos(ballPos, arenaCenter, wUp, wRight, yAxis)
	local rightDisp = 842.255
	local forwardDisp = 487.982
	local upDisp = 133.541

	-- generate 4 candidate positions (corners of sewer camera area)
	local candidatePos = {}
	for _, signX in ipairs({1, -1}) do
		for _, signY in ipairs({1, -1}) do
			local pos = arenaCenter
			+ (wRight * rightDisp * signX)
			+ (yAxis * forwardDisp * signY)
			+ (wUp * upDisp)
			table.insert(candidatePos, pos)
		end
	end

	-- select the position furthest from the ball
	local bestPos = candidatePos[1]
	local bestDist = ballPos:distance(bestPos)
	for i = 2, #candidatePos do
		local dist = ballPos:distance(candidatePos[i])
		if dist > bestDist then
			bestDist = dist
			bestPos = candidatePos[i]
		end
	end

	return bestPos
end

local function getPlayersInArenaByCenter(players)
	-- return list of all players, team0 (home), and team1 (away) by teamIndex
	if #players < 1 then
		return {}, {}, {}
	end

	local arena = ARENAS and ARENAS[currentArena]
	if not arena then
		return {}, {}, {}
	end

	local team0Players = {}
	local team1Players = {}
	local allPlayers = {}

	local center = arena.transform.position
	local arenaUp = arena.transform.rotation:getUpVector()
	local up, right, _, axisY = getWorldData(center, arenaUp)
	local halfWidth = 3000
	local halfLength = 4200
	local lowerHeight = -85
	local upperHeight = 1330

	for _, p in ipairs(players) do
		local root = p and p.root and p.root.position
		if root then
			local relativePos = root - center
			local lclX = relativePos:dot(right)
			local lclY = relativePos:dot(axisY)
			local lclZ = relativePos:dot(up)
			if
				math.abs(lclX) <= halfWidth
				and math.abs(lclY) <= halfLength
				and lclZ >= lowerHeight
				and lclZ <= upperHeight
			then
				table.insert(allPlayers, p)
				if p.teamIndex == 0 then
					table.insert(team0Players, p)
				elseif p.teamIndex == 1 then
					table.insert(team1Players, p)
				end
			end
		end
	end

	return allPlayers, team0Players, team1Players
end

local function findPlayerArena(playerName: string, players)
	-- Finds which arena the specified player is in
	-- Returns the arena name or nil if not found
	if not ARENAS or not players or #players < 1 then
		return nil
	end

	-- Find the player object by name
	local targetPlayer = nil
	for _, p in ipairs(players) do
		if p.playerName == playerName then
			targetPlayer = p
			break
		end
	end

	if not targetPlayer or not targetPlayer.root then
		return nil
	end

	local playerPos = targetPlayer.root.position

	-- Check each arena to see if player is inside
	for arenaName, arena in pairs(ARENAS) do
		if arena and arena.transform then
			local center = arena.transform.position
			local arenaUp = arena.transform.rotation:getUpVector()
			local up, right, _, axisY = getWorldData(center, arenaUp)
			local halfWidth = 3000
			local halfLength = 4200
			local lowerHeight = -85
			local upperHeight = 1330

			local relativePos = playerPos - center
			local lclX = relativePos:dot(right)
			local lclY = relativePos:dot(axisY)
			local lclZ = relativePos:dot(up)

			if
				math.abs(lclX) <= halfWidth
				and math.abs(lclY) <= halfLength
				and lclZ >= lowerHeight
				and lclZ <= upperHeight
			then
				return arenaName
			end
		end
	end

	return nil
end

local function updateAutoArena(players)
	-- Auto-select arena based on player list priority
	-- Only changes arena when a tracked player is found; otherwise allows manual control
	if not autoArenaEnabled or #autoArenaPlayers < 1 then
		return
	end

	for _, playerName in ipairs(autoArenaPlayers) do
		local arenaName = findPlayerArena(playerName, players)
		if arenaName then
			if currentArena ~= arenaName then
				currentArena = arenaName
				print(string.format("Auto-arena: Selected %s (found %s)", arenaName, playerName))
			end
			return
		end
	end

	-- No players found - allow manual arena selection (do nothing)
end

local function getPlayerTouchScore(ballPos: Vec3, ballVel: Vec3, p)
	-- Returns a touch confidence score for a player (higher = more likely touched)
	-- Returns nil if player is too far to have touched the ball

	-- Calculate hand positions in world space
	local lH = p.root.position + p.root.rotation:rotateVector(p.leftHand.position)
	local rH = p.root.position + p.root.rotation:rotateVector(p.rightHand.position)
	local headPos = p.head.position

	-- Get distances to ball
	local rootPos = p.root.position
	local lhDist = ballPos:distance(lH)
	local rhDist = ballPos:distance(rH)
	local headDist = ballPos:distance(headPos)

	local minHandDist = math.min(lhDist, rhDist)
	local minDist = math.min(minHandDist, headDist)

	-- Check if player is within touch range at all
	if minDist > TOUCH_PROXIMITY_RADIUS then
		return nil
	end

	-- Base score from proximity (closer = higher score)
	local proximityScore = 1 - (minDist / TOUCH_PROXIMITY_RADIUS)

	-- Bonus: hand collision flags (strong indicator of actual contact)
	local collisionBonus = 0
	if p.leftColliding and lhDist < HAND_COLLISION_BONUS_RADIUS then
		collisionBonus = 0.5
	end
	if p.rightColliding and rhDist < HAND_COLLISION_BONUS_RADIUS then
		collisionBonus = math.max(collisionBonus, 0.5)
	end

	-- Bonus: ball moving away from player (indicates they just hit it)
	local directionBonus = 0
	if ballVel and ballVel:length() > 50 then
		local ballDir = ballVel:getSafeNormal()
		local toPlayer = (rootPos - ballPos):getSafeNormal()
		local dot = ballDir:dot(toPlayer)
		if dot < -0.3 then -- ball moving away from player
			directionBonus = 0.3 * math.abs(dot)
		end
	end

	return proximityScore + collisionBonus + directionBonus
end

local function detectBallTouch(ballPos: Vec3, ballVel: Vec3, players)
	-- Improved touch detection using multiple signals:
	-- 1. Proximity to ball
	-- 2. Hand collision flags
	-- 3. Ball velocity direction (moving away from player = they hit it)
	-- 4. Velocity change detection (handled by caller)

	if #players < 1 or not ballPos then
		return nil, false
	end

	local bestScore = 0
	local bestPlayer = nil

	-- Check for velocity change (strong indicator of touch)
	local velocityChanged = false
	if prevBallVel and ballVel then
		local velDiff = (ballVel - prevBallVel):length()
		if velDiff > VELOCITY_CHANGE_THRESHOLD then
			velocityChanged = true
		end
	end

	for _, p in ipairs(players) do
		local score = getPlayerTouchScore(ballPos, ballVel, p)
		if score and score > bestScore then
			bestScore = score
			bestPlayer = p
		end
	end

	-- Require higher confidence for touch detection
	-- Lower threshold if velocity changed (more likely someone touched it)
	local threshold = velocityChanged and 0.3 or 0.6

	if bestScore >= threshold then
		return bestPlayer, velocityChanged
	end

	return nil, velocityChanged
end


local function decodePoseBits(poseBits)
	return {
		ThumbDown = bit32.band(poseBits, 1) ~= 0, -- True if thumb on face of controller (Touch sensor)
		TriggerDown = bit32.band(poseBits, bit32.lshift(1, 1)) ~= 0, -- True if Trigger is pressed down
		TriggerPoint = bit32.band(poseBits, bit32.lshift(1, 2)) ~= 0, -- True if finger is not on trigger (Touch sensor)
		GripDown = bit32.band(poseBits, bit32.lshift(1, 3)) ~= 0, -- True if Grip is pressed down
		FullHandPoseOverride = bit32.rshift(poseBits, 4) % 16,
	}
end

local function updateRecordingTrigger(dt, player: ReplayPlayer)
	-- do nothing if on cooldown
	if triggerCooldownTimer > 0 then
		triggerCooldownTimer -= dt
		return
	end

	-- finger poses and hand collisions
	local leftHandPose = decodePoseBits(player.leftHandPosebits)
	local rightHandPose = decodePoseBits(player.rightHandPosebits)
	local leftHandNotTouching = player.leftColliding == false
	local rightHandNotTouching = player.rightColliding == false
	-- print("Left Trigger: ".. leftHandPose.TriggerDown.. " | Left Thumb: ".. leftHandPose.ThumbDown.. " | Left Not Touching: ".. leftHandNotTouching.. " | Right Trigger: ".. rightHandPose.TriggerDown.. " | Right Thumb: ".. rightHandPose.ThumbDown.. " | Right Not Touching: ".. rightHandNotTouching)

	local isStartGestureActive = 
		leftHandPose.TriggerDown == true and -- trigger pressed
		leftHandPose.ThumbDown == false and -- thumb not touching
		-- leftHandPose.TriggerPoint == false and -- finger on trigger
		leftHandNotTouching 
		
	local isEndGestureActive = 
		rightHandPose.TriggerDown == true and 
		rightHandPose.ThumbDown == false and 
		-- rightHandPose.TriggerPoint == false and
		rightHandNotTouching

	if isStartGestureActive then
		triggerStartTimer += dt

		if triggerStartTimer >= TRIGGER_HOLD_DURATION then
			-- successful gesture completion
			if RECORDING_STATE == "STOPPED" then
				print(startRecordingTriggerString)
				RECORDING_STATE = "RECORDING"
			end

			-- reset timer and cooldown
			triggerStartTimer = 0.0
			triggerCooldownTimer = TRIGGER_COOLDOWN

			-- start confirmation
			showConfirmationTimer = CONFIRMATION_DURATION
			confirmationTargetPosition = player.head.position
			confirmationTargetRotation = player.head.rotation
		end
	elseif isEndGestureActive then
		triggerEndTimer += dt

		if triggerEndTimer >= TRIGGER_HOLD_DURATION then
			if RECORDING_STATE == "RECORDING" then
				print(stopRecordingTriggerString)
				RECORDING_STATE = "STOPPED"
			end

			-- reset timer and cooldown
			triggerEndTimer = 0.0
			triggerCooldownTimer = TRIGGER_COOLDOWN

			showConfirmationTimer = CONFIRMATION_DURATION
			confirmationTargetPosition = player.head.position
			confirmationTargetRotation = player.head.rotation
		end
	else
		-- inactive gesture, reset hold timer
		triggerStartTimer = 0.0
		triggerEndTimer = 0.0
	end
end

local function updateLastTouch(ballPos, ballVel, arenaPlayers, currentGameData)
	if not ballPos or not currentGameData then
		return
	end

	local gameTime = currentGameData.timeSeconds

	-- Use improved detection with velocity tracking
	local closestPlayer, velocityChanged = detectBallTouch(ballPos, ballVel, arenaPlayers)

	-- Update previous ball state for next frame
	prevBallVel = ballVel

	if closestPlayer then
		-- a player touched the ball this frame
		-- check if it's the same as the last frame (dribbling)
		if lastTouchPlayer and (closestPlayer.playerName == lastTouchPlayer.playerName) then
			lastTouchTimestamp = simTime
			lastTouchPlayer = closestPlayer
			-- If velocity changed while same player has ball, confirm their possession immediately
			if velocityChanged and not lastToucherInPossession then
				lastToucherInPossession = closestPlayer
			end
			return
		end

		-- a new player touched the ball
		local receiver = closestPlayer
		if lastToucherInPossession then
			-- a player with clear possession has lost the ball (stat trigger)
			local passer = lastToucherInPossession
			local passerName = passer.playerName

			if receiver.teamIndex == passer.teamIndex then
				-- completed pass
				playerPassAttempts[passerName] = (playerPassAttempts[passerName] or 0) + 1
				playerPassCompletions[passerName] = (playerPassCompletions[passerName] or 0) + 1
				currentPlayStatus = string.format("%s passed to %s", passerName, receiver.playerName)

				-- logGameEvent(gameTime, "PASS_ATTEMPT", passerName, receiver.playerName, passer.teamIndex)
				-- logGameEvent(gameTime, "PASS_COMPLETE", passerName, receiver.playerName, passer.teamIndex)
			else
				-- turnover
				playerTurnovers[passerName] = (playerTurnovers[passerName] or 0) + 1
				-- logGameEvent(gameTime, "TURNOVER", passerName, receiver.playerName, passer.teamIndex)

				local receiverName = receiver.playerName
				local dist = passer.root.position:distance(receiver.root.position)

				if dist <= tackleDistance then
					-- steal (players were close)
					playerSteals[receiverName] = (playerSteals[receiverName] or 0) + 1
					currentPlayStatus = string.format("%s stole the ball from %s", receiverName, passerName)
					-- logGameEvent(gameTime, "STEAL", receiverName, passerName, receiver.teamIndex)
				else
					-- incomplete pass (interception)
					playerPassAttempts[passerName] = (playerPassAttempts[passerName] or 0) + 1
					playerInterceptions[receiverName] = (playerInterceptions[receiverName] or 0) + 1
					currentPlayStatus = string.format("%s intercepted the ball from %s", receiverName, passerName)
					-- logGameEvent(gameTime, "PASS_INC", passerName, receiverName, passer.teamIndex)
					-- logGameEvent(gameTime, "INTERCEPTION", receiverName, passerName, receiver.teamIndex)
				end
			end
		end

		-- scuffle logic until cooldown is over
		lastToucherInPossession = nil -- clear possession is lost
		lastTouchTimestamp = simTime
		lastTouchPlayer = closestPlayer

		-- assists
		local touchList
		if closestPlayer.teamIndex == 0 then
			touchList = lastTouchesTeam0
		elseif closestPlayer.teamIndex == 1 then
			touchList = lastTouchesTeam1
		end

		if touchList then
			if #touchList == 0 or touchList[1].playerName ~= closestPlayer.playerName then
				table.insert(touchList, 1, closestPlayer)
				if #touchList > 2 then
					table.remove(touchList, 3)
				end
			end
		end
	
	else
		-- nobody touched the ball this frame
		if lastTouchPlayer and not lastToucherInPossession then
			-- we were in a scuffle, ball is loose
			if (simTime - lastTouchTimestamp) > scuffleCooldown then
				-- scuffle is over
				lastToucherInPossession = lastTouchPlayer
			end
		end
	end
end

--------------------------------------------------------------
-- ball trail
--------------------------------------------------------------
local HEAD_COLOR = Vec3.new(255/255, 1/255, 0/255)
local TAIL_COLOR = Vec3.new(255/255, 247/255, 47/255)
local P_HEAD_COLOR = Vec3.new(1, 0, 0.894)
local P_TAIL_COLOR = Vec3.new(0.6, 0, 0)
local B_HEAD_COLOR = Vec3.new(0, 40/255, 93/255)
local B_TAIL_COLOR = Vec3.new(0, 0.5, 0.7)
-- excelsior: deep purple and black
local EX_HEAD_COLOR = Vec3.new(0.4, 0, 0.6)
local EX_TAIL_COLOR = Vec3.new(0.05, 0.02, 0.08)
-- predators: crimson and silver
local PR_HEAD_COLOR = Vec3.new(0.86, 0.08, 0.24)
local PR_TAIL_COLOR = Vec3.new(0.75, 0.75, 0.75)
-- ceres cobs: lime green and yellow
local CC_HEAD_COLOR = Vec3.new(0.2, 0.8, 0.0)
local CC_TAIL_COLOR = Vec3.new(1.0, 0.95, 0.0)
local function teamToRGB(teamName: string)
	local trailGlowMult = glowMultiplier
	if not teamName then
		return 0.5 * trailGlowMult, 0.5 * trailGlowMult, 0.5 * trailGlowMult
	end
	local teamLower = string.lower(teamName)
	if string.find(teamLower, "samurai") ~= nil then
		return 0, 0.443 * trailGlowMult, 0.557 * trailGlowMult
	elseif string.find(teamLower, "pixel") ~= nil then
		return trailGlowMult, 0.078 * trailGlowMult, 0.983 * trailGlowMult
	elseif string.find(teamLower, "excelsior") ~= nil then
		return 0.4 * trailGlowMult, 0, 0.6 * trailGlowMult
	elseif string.find(teamLower, "predator") ~= nil then
		return 0.86 * trailGlowMult, 0.08 * trailGlowMult, 0.24 * trailGlowMult
	elseif string.find(teamLower, "ceres") ~= nil or string.find(teamLower, "cob") ~= nil then
		return 0.2 * trailGlowMult, 0.8 * trailGlowMult, 0
	end
	return trailGlowMult, 0.5 * trailGlowMult, 0.5 * trailGlowMult
end

local function easeOutPow(headFrac: number, k: number)
	return headFrac ^ k
end

local function getTrailColor(headFrac, teamName)
	local tail_color, head_color
	local teamLower = teamName and string.lower(teamName) or ""

	if string.find(teamLower, "pixel") then -- pixel punks
		tail_color = P_TAIL_COLOR
		head_color = P_HEAD_COLOR
	elseif string.find(teamLower, "samurai") then -- samurais
		tail_color = B_TAIL_COLOR
		head_color = B_HEAD_COLOR
	elseif string.find(teamLower, "excelsior") then -- excelsior
		tail_color = EX_TAIL_COLOR
		head_color = EX_HEAD_COLOR
	elseif string.find(teamLower, "predator") then -- predators
		tail_color = PR_TAIL_COLOR
		head_color = PR_HEAD_COLOR
	elseif string.find(teamLower, "ceres") or string.find(teamLower, "cob") then -- ceres cobs
		tail_color = CC_TAIL_COLOR
		head_color = CC_HEAD_COLOR
	else
		-- default/unknown team
		tail_color = TAIL_COLOR
		head_color = HEAD_COLOR
	end

	local r = tail_color.x * (1 - headFrac) + head_color.x * headFrac
	local g = tail_color.y * (1 - headFrac) + head_color.y * headFrac
	local b = tail_color.z * (1 - headFrac) + head_color.z * headFrac
	return r * glowMultiplier, g * glowMultiplier, b * glowMultiplier
end

local function drawBallTrail(ballPos)
	if ballPos == nil then
		return
	end

	trail[#trail + 1] = { p = ballPos, t = simTime }

	local cutoff = simTime - trailSeconds
	local firstAlive = 1
	while firstAlive <= #trail and trail[firstAlive].t < cutoff do
		firstAlive += 1
	end
	if firstAlive > 1 then
		for i = 1, firstAlive - 1 do
			trail[i] = nil
		end
		local j = 1
		for i = firstAlive, #trail do
			trail[j], j = trail[i], j + 1
		end
		for k = j, #trail do
			trail[k] = nil
		end
	end

	local teamName = nil
	if lastTouchPlayer then
		teamName = lastTouchPlayer.playerColor.teamName
	end

	WorldDraw.clear()

	local minPointsToDraw = TRAIL_HEAD_OFFSET + 2
	if #trail < minPointsToDraw then
		return
	end

	local c_head = trail[#trail - TRAIL_HEAD_OFFSET]
	local f_head_visible = math.clamp((simTime - c_head.t) / trailSeconds, 0, 1)
	local c_tail = trail[2]
	local f_tail_visible = math.clamp((simTime - c_tail.t) / trailSeconds, 0, 1)

	local f_range = f_tail_visible - f_head_visible
	if f_range < 1e-6 then
		f_range = 1e-6
	end
	
	for i = 2, #trail - TRAIL_HEAD_OFFSET do
		local a = trail[i - 1]
		local c = trail[i]

		local f_original = math.clamp((simTime - c.t) / trailSeconds, 0, 1)
		local f_new = (f_original - f_head_visible) / f_range
		local headFrac = 1 - math.clamp(f_new, 0, 1)
		local factor = easeOutPow(headFrac, 2) -- 3 = cubic
		local thickness = MIN_THICKNESS + (MAX_THICKNESS - MIN_THICKNESS) * factor

		local r, g, b = getTrailColor(headFrac, teamName)
		WorldDraw.drawLine(a.p, c.p, r, g, b, thickness, 1e-4)
	end
end

local function debugDrawSearchSphere(center: Vec3, radius: number)
	local steps = 32
	local lifetime = 1e-4
	local r, g, b = 0, 1, 0
	local thick = 2
	local prev1, prev2, prev3 = nil, nil, nil
	for i = 0, steps do
		local a = (i / steps) * (2 * math.pi)
		local x, y = math.cos(a) * radius, math.sin(a) * radius
		local p1 = center + Vec3.new(x, y, 0)
		local p2 = center + Vec3.new(x, 0, y)
		local p3 = center + Vec3.new(0, x, y)
		if prev1 then
			WorldDraw.drawLine(prev1, p1, r, g, b, thick, lifetime)
		end
		if prev2 then
			WorldDraw.drawLine(prev2, p2, r, g, b, thick, lifetime)
		end
		if prev3 then
			WorldDraw.drawLine(prev3, p3, r, g, b, thick, lifetime)
		end
		prev1, prev2, prev3 = p1, p2, p3
	end
end

-- auto zoom
local function fovForScreenSize(distance: number, diameter: number, frac: number)
	if distance <= 1 then
		return camera.fieldOfView
	end
	frac = math.clamp(frac, 1e-3, 0.95)
	local f = 2 * math.atan(diameter / (frac * distance))
	return math.deg(f)
end

local function autoZoomUpdate(ballPos: Vec3, camPos: Vec3, dt)
	if not autozoom.enabled then
		return fieldOfView
	end

	local dist = ballPos:distance(camPos)

	local target = fovForScreenSize(dist, autozoom.ballDiameter, autozoom.targetFrac)
	target = math.clamp(target, MINFOV, MAXFOV)
	-- local a = math.min(1.0, autozoom.followSpeed * dt)

	-- local smoothedFOV = camera:getSmoothedFieldOfView()
	-- return smoothedFOV + (target - smoothedFOV) * a
	return target
end

--------------------------------------------------
-- main tick helpers
--------------------------------------------------
local function updateScoreTracking(dt, gameData)
	if gameData and gameData.teams and #gameData.teams >= 2 then
		local gameTime = gameData.timeSeconds
		local newScore0 = gameData.teams[1].score
		local newScore1 = gameData.teams[2].score
		local goalScored = false

		-- resolve team names from arena
		local team0Name = "Team 0"
		local team1Name = "Team 1"
		local arena = ARENAS and ARENAS[currentArena]
		if arena then
			local teamColors = arena:getTeamColorsArray()
			if teamColors[1] and teamColors[1].teamName then team0Name = teamColors[1].teamName end
			if teamColors[2] and teamColors[2].teamName then team1Name = teamColors[2].teamName end
		end

		-- check for team 0 goal
		if newScore0 > prevScore0 then
			lastGoalTeam = 0
			goalScored = true
			local lastGoalAssisterName = "N/A"

			-- scorer is 1st player in list
			if lastTouchesTeam0[1] then
				lastGoalScorerName = lastTouchesTeam0[1].playerName
			else
				lastGoalScorerName = "N/A"
			end
			
			-- assister is 2nd player (if they exist)
			if lastTouchesTeam0[2] then
				lastGoalAssisterName = lastTouchesTeam0[2].playerName
			end

			-- assign goal to player
			if lastGoalScorerName ~= "N/A" then
				playerGoalCounts[lastGoalScorerName] = (playerGoalCounts[lastGoalScorerName] or 0) + 1
				-- logGameEvent(gameTime, "GOAL", lastGoalScorerName, nil, 0)
			end

			-- assign assist to player
			if lastGoalAssisterName ~= "N/A" then
				playerAssistCounts[lastGoalAssisterName] = (playerAssistCounts[lastGoalAssisterName] or 0) + 1
				-- logGameEvent(gameTime, "ASSIST", lastGoalAssisterName, lastGoalScorerName, 0)
			end

			-- auto-clip check
			if isClipAllowed(lastGoalScorerName) then
				print(chapterTriggerString)
				print(goalTriggerString)
			end
			print(string.format("[%s] Goal for %s by: %s (Assist: %s)", formatTime(gameData.timeSeconds), team0Name, lastGoalScorerName, lastGoalAssisterName))

			-- update play status
			if lastGoalAssisterName ~= "N/A" then
				currentPlayStatus = string.format("%s scored (assisted by %s)", lastGoalScorerName, lastGoalAssisterName)
			else
				currentPlayStatus = string.format("%s scored", lastGoalScorerName)
			end

			-- check for team 1 goal
		elseif newScore1 > prevScore1 then
			lastGoalTeam = 1
			goalScored = true
			local lastGoalAssisterName = "N/A"

			-- scorer is 1st player in the list
			if lastTouchesTeam1[1] then
				lastGoalScorerName = lastTouchesTeam1[1].playerName
			else
				lastGoalScorerName = "N/A"
			end
			
			-- assister is 2nd player (if they exist)
			if lastTouchesTeam1[2] then
				lastGoalAssisterName = lastTouchesTeam1[2].playerName
			end

			-- assign goal to player
			if lastGoalScorerName ~= "N/A" then
				playerGoalCounts[lastGoalScorerName] = (playerGoalCounts[lastGoalScorerName] or 0) + 1
				-- logGameEvent(gameTime, "GOAL", lastGoalScorerName, nil, 0)
			end

			-- assign assist to player
			if lastGoalAssisterName ~= "N/A" then
				playerAssistCounts[lastGoalAssisterName] = (playerAssistCounts[lastGoalAssisterName] or 0) + 1
				-- logGameEvent(gameTime, "ASSIST", lastGoalAssisterName, lastGoalScorerName, 0)
			end

			-- auto-clip check
			if isClipAllowed(lastGoalScorerName) then
				print(chapterTriggerString)
				print(goalTriggerString)
			end
			print(string.format("[%s] Goal for %s by: %s (Assist: %s)", formatTime(gameData.timeSeconds), team1Name, lastGoalScorerName, lastGoalAssisterName))

			-- update play status
			if lastGoalAssisterName ~= "N/A" then
				currentPlayStatus = string.format("%s scored (assisted by %s)", lastGoalScorerName, lastGoalAssisterName)
			else
				currentPlayStatus = string.format("%s scored", lastGoalScorerName)
			end
		end

		prevScore0 = newScore0
		prevScore1 = newScore1

		if goalScored then
			lastTouchPlayer = nil
			lastTouchesTeam0 = {}
			lastTouchesTeam1 = {}
			lastToucherInPossession = nil
			lastTouchTimestamp = 0.0
		end
	end
end

local function calculateSidelineCameraPosition(ballPos, origin, worldUp, worldRight, yAxis, dt)
	local dollyPos
	local isCurrentlyInSewer = isBallInSewer(ballPos, origin, worldUp, worldRight, yAxis)

	if isCurrentlyInSewer then
		sewerCooldownTimer = math.max(0, sewerCooldownTimer - dt)
		local idealSewerPos = getSewerCameraPos(ballPos, origin, worldUp, worldRight, yAxis)
		if not currentSewerCamPos then
			currentSewerCamPos = idealSewerPos
		end

		if sewerCooldownTimer <= 0 and idealSewerPos:distance(currentSewerCamPos) > 0.1 then
			currentSewerCamPos = idealSewerPos
			sewerCooldownTimer = sewerSwitchCooldown
		end
		dollyPos = currentSewerCamPos
	else
		-- project ball to origin frame
		local rel = ballPos - origin
		local ballWidth = rel:dot(worldRight)
		local ballLen = rel:dot(yAxis)
		local ballH = rel:dot(worldUp)
		
		-- auto-switch sides
		autoSwitchSidesUpdate(ballWidth)
		
		-- endzone hook adjustment
		local x_hook_offset, y_hook_offsest = endzoneHookAdjust(ballLen, sidelineLength)
		local y_sign = (ballLen >= 0) and 1 or -1

		-- set dolly coords in origin frame
		local dollyWidth = (currentSide * sideSwitchDistance) - (x_hook_offset * currentSide)
		local dollyLen = math.clamp(ballLen, -sidelineLength, sidelineLength) - (y_hook_offsest * y_sign)
		-- local dollyLen = math.clamp(ballLen, arenaYMin - origin.y, arenaYMax - origin.y)
		local dollyHgt = ballH + ballHeightOffset
		
		-- endzone height adjustment
		local extraHeight = endzoneHeightAdjust(ballPos, origin)
		dollyHgt += extraHeight

		-- clamp
		local dollyHgtClamped = math.clamp(dollyHgt, -85, maxBallHeight)
		
		-- reconstruct position in origin frame
		dollyPos = origin + (worldRight * dollyWidth) + (yAxis * dollyLen) + (worldUp * dollyHgtClamped)

		local gravityDown = -worldUp
		local fixedRayStartHeight = 463.697
		local absStartHeight = (origin + (worldUp * fixedRayStartHeight)):dot(worldUp)
		local currentDollyHeight = dollyPos:dot(worldUp)
		local heightAdj = absStartHeight - currentDollyHeight
		local rayStart = dollyPos + (worldUp * heightAdj)
		local rayEnd = dollyPos + (gravityDown * 5000)
		local hit = camera:castRay(rayStart, rayEnd)
		if hit and hit.successful then
			local groundHitPosition = hit.position
			local minSafePosition = groundHitPosition - (gravityDown * minHeightAboveGround)

			local currentHeight = dollyPos:dot(worldUp)
			local minSafeHeight = minSafePosition:dot(worldUp)

			if currentHeight < minSafeHeight then
				local heightDiff = minSafeHeight - currentHeight
				dollyPos = dollyPos + (worldUp * heightDiff)
			end
		end
	end
	return dollyPos, isCurrentlyInSewer
end

local function updateCameraState(dollyPos, ballPos, ballVel, worldForward, prevSide, currSide, newFieldOfView, didSewerTransition)
	local rawTarget = ballPos
	if rotationSmoothing > 0.0 then
		rawTarget += (ballVel * 0.45)
	end
	
	local aimDir = rawTarget - dollyPos
	local target = aimDir:isNearlyZero() and (dollyPos + worldForward) or (dollyPos + aimDir:getSafeNormal())

	-- gimbal lock check
	local arenaUp = currentArenaUp or gravity.upDirection
	local safeUp = arenaUp
	local forwardDir = (target - dollyPos):getSafeNormal()
	if math.abs(forwardDir:dot(arenaUp)) > 0.999 then
		-- forward is nearly parallel to up direction, use world forward instead
		safeUp = Vec3.rightVector
	end

	-- update camera
	if (prevSide ~= currSide and sideSwitchInstant) or didSewerTransition then
		camera.positionSmoothing = 0.0
		camera.rotationSmoothing = 0.0
		rawTarget = ballPos
		aimDir = rawTarget - dollyPos
		target = aimDir:isNearlyZero() and (dollyPos + worldForward) or (dollyPos + aimDir:getSafeNormal())
	else
		camera.positionSmoothing = positionSmoothing
		camera.rotationSmoothing = rotationSmoothing
	end

	camera.fieldOfViewSmoothing = fieldOfViewSmoothing
	camera.position = dollyPos
	camera:lookAt(target, safeUp)
	camera.fieldOfView = fieldOfView
end

-- kbm helper
local function getInputs()
	if Input.getKeyDown(saveKey) then
		saveToConfig()
		print("Saved current settings")
	end
	
	if Input.getKeyDown(Input.Key.F12) then
		Network.disconnectFromServer()
	end

	if Input.getKeyDown(nameKey) then
		camera.showNameTags = not camera.showNameTags
	end

	if Input.getKeyDown(sideKey) then
		currentSide *= -1
	end

	local arenaChanged = false
	if Input.getKeyDown(arenaSwapKey) then
		currentArena = cycleArenaGroup(currentArena)
		arenaChanged = true
	end
	if Input.getKeyDown(upKey) then
		currentArena = cycleArenaName(currentArena, false)
		arenaChanged = true
	end
	if Input.getKeyDown(downKey) then
		currentArena = cycleArenaName(currentArena, true)
		arenaChanged = true
	end
	if arenaChanged then
		resetStats()
		print("Arena changed, all stats reset.")
	end

	if Input.getKeyDown(autozoomKey) then
		autozoom.enabled = not autozoom.enabled
	end

	if Input.getKeyDown(endzoneKey) then
		arcEnabled = not arcEnabled
	end

	if Input.getKeyDown(hookKey) then
		endzoneHookEnabled = not endzoneHookEnabled
	end

	local wheel = Input.getAnalog(Input.Key.MouseWheelAxis)
	if autozoom.enabled then
		if wheel ~= 0 then
			autozoom.targetFrac = autozoom.targetFrac * math.exp(0.05 * wheel)
			autozoom.targetFrac = math.max(0.0005, math.min(0.9, autozoom.targetFrac))
		end
	else
		fieldOfView -= wheel * ZOOMSPEED
		fieldOfView = math.clamp(fieldOfView, MINFOV, MAXFOV)
	end
end

-- drawing helpers
local function drawCircleOnBallOverlay(
	camPos: Vec3,
	up: Vec3,
	right: Vec3,
	forward: Vec3,
	center: Vec3,
	radius: number,
	r,
	g,
	b,
	thickness,
	segments,
	lifetime,
	overlayDistance: number
)
	-- local camPos, _, right, up, forward = getCamValues()
	local dist = center - camPos
	local depth = dist:dot(forward)
	if depth <= 1e-3 then
		-- ball behind camera
		return
	end

	local L = overlayDistance
	local s = L / depth
	local x = dist:dot(right) * s
	local y = dist:dot(up) * s
	local overlayCenter = camPos + forward * L + right * x + up * y

	local ringRadius = radius * s

	local startP = overlayCenter + right * ringRadius
	for i = 1, segments do
		local angle = (i / segments) * (2 * math.pi)
		local ring = right * math.cos(angle) + up * math.sin(angle)
		local endP = overlayCenter + (ring * ringRadius)
		WorldDraw.drawLine(startP, endP, r, g, b, thickness, 0)
		startP = endP
	end
end

local function isBallVisible(camPos: Vec3, targetPos: Vec3, radius: number)
	local toTarget = targetPos - camPos
	local dist = toTarget:length()
	if dist <= 1e-3 then
		return true
	end
	local dir = toTarget / dist
	-- camPos = camPos + dir * 2000

	local eps = 2
	local endPos = targetPos - dir * (radius + eps)
	local hit = camera:castRay(camPos, endPos)
	return not (hit and hit.successful)
end

local function worldDrawDebug(
	aCoords: Vec3,
	ballPos: Vec3,
	camPos: Vec3,
	up: Vec3,
	right: Vec3,
	forward: Vec3,
	dt: number
)
	-- draw ball outline
	local radius = 19
	local w_thick = 0.6
	local radiusOffset = w_thick * 0.5
	local lt = dt * 0.5

	local safeStartOffset = 100.0
	local rayOrigin = camPos + (forward * safeStartOffset)

	visible = isBallVisible(rayOrigin, ballPos, radius)

	-- check if camera can see ball
	if not visible then
		drawCircleOnBallOverlay(
			camPos,
			up,
			right,
			forward,
			ballPos,
			radius + radiusOffset,
			1,
			1,
			1,
			w_thick,
			20,
			lt,
			400.0
		)
	end
end

function onGui()
	local serverName = Network.getCurrentServer()
	Gui.text("Current Server: " .. serverName)
	Gui.separatorText("Auto Sideline Dolly - Ball Tracker (by Yuki.10 & Mozzy)")
	Gui.text(Icon.SatelliteDish .. Icon.SatelliteDish .. " READ THIS " .. Icon.SatelliteDish .. Icon.SatelliteDish)
	Gui.indent()
	Gui.text("To fix invisible arenas:")
	Gui.indent()
	Gui.text(Icon.MousePointer .. " Click 'Spectator' (top left)")
	Gui.text(Icon.MousePointer .. " Hover over 'Settings'")
	Gui.text(Icon.MousePointer .. " Toggle 'Enable LODs'")
	Gui.unindent()
	Gui.unindent()
	Gui.text(Icon.SatelliteDish .. Icon.SatelliteDish .. " READ THIS " .. Icon.SatelliteDish .. Icon.SatelliteDish)
	Gui.newLine()

		-- save/export/leave
	Gui.separatorText(Icon.Save .. " Save, " .. Icon.FileExport .. " Export Stats, " .. Icon.DoorOpen .. " Leave Server")
	if Gui.button(Icon.Save .. " Save Current Settings") then
		-- updateConfig()
		saveToConfig()
		print("Saved current settings")
	end
	
	Gui.sameLine()
	if Gui.button(Icon.Upload .. " Export Game Log") then
		exportGameLog()
	end
	Gui.setItemTooltip("Print full summary of game and player stats to log file.")

	Gui.sameLine()
	if Gui.button(Icon.WindowMinimize .. " Leave Server") then
		Network.disconnectFromServer()
	end
	-- Gui.sameLine()
	-- if Gui.button(Icon.WindowClose .. " Quit Game") then
	-- 	exportGameLog()
	-- 	print("Leave Game.")
	-- 	Network.disconnectFromServer()
	-- end
	Gui.separator()
	Gui.newLine()

	-- Gui.separatorText("Keyboard/Mouse Controls")
	if Gui.collapsingHeader("Keyboard/Mouse Controls") then
		Gui.text("'A':")
		Gui.sameLine()
		Gui.text("Cycle between Alpha, Beta, and Gamma arena groups.")
		Gui.newLine()
		
		Gui.text("'L':")
		Gui.sameLine()
		Gui.text("Swap sideline.")
		Gui.newLine()
		
		Gui.text("'" .. Icon.ArrowUp .. "'" .. ", " .. "'" .. Icon.ArrowDown .. "':")
		Gui.sameLine()
		Gui.text("Cycle between arenas 1, 2, and 3.")
		Gui.newLine()

		Gui.text("'S':")
		Gui.sameLine()
		Gui.text("Save settings.")
		Gui.newLine()

		Gui.text("'N':")
		Gui.sameLine()
		Gui.text("Toggle nametags.")
		Gui.newLine()
		
		Gui.text("'Z':")
		Gui.sameLine()
		Gui.text("Toggle auto zoom.")
		Gui.newLine()
		
		Gui.text("'E':")
		Gui.sameLine()
		Gui.text("Toggle Endzone Riser.")
		Gui.newLine()
		
		Gui.text("'C':")
		Gui.sameLine()
		Gui.text("Toggle Endzone Inward Curve.")
		Gui.newLine()

		Gui.text(Icon.Mouse .. " Scroll:")
		Gui.sameLine()
		Gui.text("Zoom in/out.")
	end

	if Gui.collapsingHeader("Scoreboard") then
		-- play status line
		if currentPlayStatus ~= "" then
			Gui.text(currentPlayStatus)
			Gui.separator()
		end

		local arena = (ARENAS and ARENAS[currentArena])
		if not arena or not currentGameData or not currentGameData.teams or #currentGameData.teams < 2 then
			Gui.text("Waiting for game data...")
		else
			-- get teams
			local teamColors = arena:getTeamColorsArray()
			local team0Color = teamColors[1]
			local team1Color = teamColors[2]
			local team0Name = (team0Color and team0Color.teamName) or "Team 0"
			local team1Name = (team1Color and team1Color.teamName) or "Team 1"

			-- get scores
			local score0 = currentGameData.teams[1].score
			local score1 = currentGameData.teams[2].score

			-- display scores
			Gui.text(string.format("%s   %d", team0Name, score0))
			Gui.sameLine()
			Gui.text("|")
			Gui.sameLine()
			Gui.text(string.format("%d   %s", score1, team1Name))

			-- display rosters
			Gui.separator()
			local team0List = currentTeam0Players
			local team1List = currentTeam1Players

			-- display game clock
			local status = currentGameData.isGameRunning and "Running" or "Not Running"
			Gui.text(string.format("Clock: %s (%s)", formatTime(currentGameData.timeSeconds), status))

			-- display round
			Gui.text(string.format("Round: %d", currentRound))

			-- display last scorer
			if lastGoalTeam == 0 then
				Gui.text(string.format("Last Goal: %s (%s)", lastGoalScorerName, team0Name))
			elseif lastGoalTeam == 1 then
				Gui.text(string.format("Last Goal: %s (%s)", lastGoalScorerName, team1Name))
			else
				Gui.text("Last Goal: N/A")
			end

			if Gui.button(Icon.Eraser .. " Reset Player Stats") then
				resetStats()
			end
			Gui.setItemTooltip("Reset player stat counts in the roster below.")

			if Gui.beginTable("rosters", 2) then
				Gui.tableSetupColumn(team0Name)
				Gui.tableSetupColumn(team1Name)
				Gui.tableHeadersRow()

				local maxPlayers = math.max(#team0List, #team1List)
				for i = 1, maxPlayers do
					Gui.tableNextRow()

					Gui.tableNextColumn()
					if team0List[i] then
						local playerName = team0List[i].playerName
						local goals = playerGoalCounts[playerName] or 0
						local assists = playerAssistCounts[playerName] or 0
						local passesC = playerPassCompletions[playerName] or 0
						local passesA = playerPassAttempts[playerName] or 0
						local turnovers = playerTurnovers[playerName] or 0
						local steals = playerSteals[playerName] or 0
						local interceptions = playerInterceptions[playerName] or 0
						Gui.text(string.format("%s (G:%d, A:%d, P:%d/%d, TO:%d, STL:%d, INT:%d)", playerName, goals, assists, passesC, passesA, turnovers, steals, interceptions))
					end

					Gui.tableNextColumn()
					if team1List[i] then
						local playerName = team1List[i].playerName
						local goals = playerGoalCounts[playerName] or 0
						local assists = playerAssistCounts[playerName] or 0
						local passesC = playerPassCompletions[playerName] or 0
						local passesA = playerPassAttempts[playerName] or 0
						local turnovers = playerTurnovers[playerName] or 0
						local steals = playerSteals[playerName] or 0
						local interceptions = playerInterceptions[playerName] or 0
						Gui.text(string.format("%s (G:%d, A:%d, P:%d/%d, TO:%d, STL:%d, INT:%d)", playerName, goals, assists, passesC, passesA, turnovers, steals, interceptions))

					end
				end
				Gui.endTable()
			end
		end
		Gui.newLine()
		Gui.separator()
	end
	Gui.setItemTooltip("Show scoreboard (with stats).")

	if Gui.collapsingHeader("Medal Clipping") then
		-- Gui.separatorText("Medal Clipping Whitelist")
		whitelistEnabled = Gui.checkbox("Clip Whitelist Players Only", whitelistEnabled)
		Gui.setItemTooltip("If checked, clips will ONLY be triggered for players on the list. \nIf unchecked, all goals will be clipped.")
		
		if whitelistEnabled then
			Gui.indent()
			Gui.text("Only clip goals scored by these players:")
			local nameToRemove = nil
			if #whitelist == 0 then
				Gui.text("Whitelist is empty. No clips will be saved.")
			end

			for i, name in ipairs(whitelist) do
				Gui.text(name)
				Gui.sameLine()
				if Gui.smallButton(Icon.Trash .. "##" .. i) then
					nameToRemove = i
				end
			end

			if nameToRemove then
				table.remove(whitelist, nameToRemove)
			end

			Gui.separator()
			newWhitelistName = Gui.inputText("Player Name", newWhitelistName)
			Gui.sameLine()
			if Gui.button("Add") and newWhitelistName ~= "" then
				table.insert(whitelist, newWhitelistName)
				newWhitelistName = ""
			end
			Gui.unindent()
		end
	end
	Gui.setItemTooltip("This works IF you've downloaded and set up the Powershell script.")

	if Gui.collapsingHeader("Set player for hand gesture start/stop recording functionality") then
		masterPlayerName = Gui.inputText("Your Meta username", masterPlayerName)
		Gui.setItemTooltip("The player whose hand gestures will be tracked for recording.")
		Gui.text("To start/stop recording, make sure OBS is the active window and do the following gestures:")
		Gui.indent()
		Gui.text("1. Both hands off the ground")
		Gui.text("2. Hold down both triggers for 2 seconds (index fingers) without \ntouching your thumbs or middle fingers to the controllers.")
		Gui.text("The camera will jump in front of you temporarily to let you know it worked.")
		Gui.text("To stop recording, do the same gesture again.")
		Gui.unindent()
	end

	-- arena selection
	Gui.newLine()
	Gui.separatorText("Arena Selection")
	if Gui.beginCombo("Arena", currentArena) then
		for name, slot in pairs(arena2Slot) do
			local selected = (name == currentArena)
			if Gui.selectable(name, selected) then
				if currentArena ~= name then
					currentArena = name

					local _, rowStr = string.match(name, "(.*)-(.*)")
					for i, pos in ipairs(POSITIONS) do
						if pos == rowStr then
							currentRow = i
							break
						end
					end

					resetStats()
					print("Arena changed, all stats reset.")
				end
			end
			if selected then
				Gui.setItemDefaultFocus()
			end
		end
		Gui.endCombo()
	end

	-- 1/2/3 and east/west toggles
	if Gui.button(Icon.ArrowUp) then
		currentArena = cycleArenaName(currentArena, false)
	end
	Gui.setItemTooltip("Move to next arena on same side (" .. Icon.ArrowUp .. ")")

	Gui.sameLine()
	if Gui.button(Icon.ArrowDown) then
		currentArena = cycleArenaName(currentArena, true)
	end
	Gui.setItemTooltip("Move to next arena on same side (" .. Icon.ArrowDown .. ")")

	Gui.sameLine()
	if Gui.button("Cycle Arena Group") then
		currentArena = cycleArenaGroup(currentArena)
	end
	Gui.setItemTooltip("'a' to cycle Alpha/Beta/Gamma")
	Gui.sameLine()
	if Gui.button("Switch Sideline") then
		currentSide *= -1
	end
	Gui.setItemTooltip("'s' to switch sides")

	-- auto-arena selection
	if Gui.collapsingHeader("Auto-Arena Selection") then
		autoArenaEnabled = Gui.checkbox("Enable Auto-Arena", autoArenaEnabled)
		Gui.setItemTooltip("Automatically select arena when a tracked player is found. Manual control when no players found.")

		if autoArenaEnabled then
			Gui.indent()
			Gui.text("Priority player list (searched in order):")

			-- display current player list with remove buttons
			local toRemove = nil
			for i, playerName in ipairs(autoArenaPlayers) do
				Gui.text(string.format("%d. %s", i, playerName))
				Gui.sameLine()
				if Gui.button(Icon.Trash .. "##remove" .. i) then
					toRemove = i
				end
			end
			if toRemove then
				table.remove(autoArenaPlayers, toRemove)
			end

			-- add new player input
			Gui.separator()
			autoArenaNewPlayer = Gui.inputText("Add Player", autoArenaNewPlayer)
			Gui.sameLine()
			if Gui.button(Icon.Plus .. " Add") and autoArenaNewPlayer ~= "" then
				table.insert(autoArenaPlayers, autoArenaNewPlayer)
				autoArenaNewPlayer = ""
			end

			if #autoArenaPlayers == 0 then
				Gui.text("(No players added - manual control active)")
			end
			Gui.unindent()
		end
	end

	autoSwitchSides = Gui.checkbox("Auto-switch Sideline", autoSwitchSides)
	Gui.setItemTooltip("Switch sidelines automatically when the ball gets too far")
	Gui.sameLine()
	if autoSwitchSides then
		sideSwitchInstant = Gui.checkbox("Instant side switch", sideSwitchInstant)
		Gui.setItemTooltip("No smoothing when switching sides")
	end
	camera.showNameTags = Gui.checkbox("Show Nametags", camera.showNameTags)
	Gui.setItemTooltip("'n' to toggle")

	drawBallOutline = Gui.checkbox("Ball Outline when Hidden", drawBallOutline)
	Gui.setItemTooltip("Show ball outline when camera is obstructed")
	Gui.sameLine()
	if visible then
		Gui.text(Icon.DoorOpen)
	else
		Gui.text(Icon.DoorClosed)
	end

	-- camera settings
	Gui.separatorText("Camera Settings")
	yukiCamSets = Gui.checkbox("Yuki's camera settings", yukiCamSets)
	Gui.setItemTooltip("low exposure, low bloom")
	if yukiCamSets then
		postProcessSettings.bloomIntensity = 0.01
		postProcessSettings.autoExposureBias = -0.001
	else
		postProcessSettings:reset()
		yukiCamSets = false
	end

	-- auto zoom
	autozoom.enabled = Gui.checkbox("Auto Zoom", autozoom.enabled)
	Gui.setItemTooltip(
		"Automatically adjust FOV so the ball takes up a consistent \nportion of the screen. Press 'z' to enable/disable."
	)
	Gui.newLine()

	-- endzone
	Gui.text("Endzone")
	arcEnabled = Gui.checkbox("Riser", arcEnabled)
	Gui.setItemTooltip(
		"Raise the camera when the ball gets closer to a goal. \nThis lowers the chance that the ball will be \nhidden by the Bridge and Nest geos. Press 'e' to enable/disable."
	)
	Gui.sameLine()
	endzoneHookEnabled = Gui.checkbox("Inward Hook", endzoneHookEnabled)
	Gui.setItemTooltip(
		"When the ball is close to the goal, the camera will move \ninwards from the sideline. This lowers the chance \nthat the ball will be hidden by geos. Press 'c' to enable/disable."
	)
	if endzoneHookEnabled then
		hookScaleX = Gui.sliderFloat("How much the camera moves inward", hookScaleX, 0, 10)
		Gui.setItemTooltip("When the ball is in the bubble, the camera will move towards the middle.")
		-- hookScaleY = Gui.sliderFloat("How much the camera moves backward", hookScaleY, 0, 10)
	end

	if Gui.collapsingHeader("Camera Tweaks") then
		-- max camera height
		-- maxBallHeight = Gui.sliderInt("Max camera height", maxBallHeight, 300, 1329)
		-- sideline distance to arena center
		sideSwitchDistance = Gui.sliderInt("Sideline distance (x) from arena center", sideSwitchDistance, 100, 3000)
		Gui.setItemTooltip("Camera's position width")
		sidelineLength = Gui.sliderInt("Dolly rail length (y) from half field", sidelineLength, 200, 5000)
		Gui.setItemTooltip("Probably don't change this one unless you disable the endzone arc.")
		ballHeightOffset = Gui.sliderInt("Ball height offset", ballHeightOffset or 200, 0, 500)
		-- smoothing
		rotationSmoothing = Gui.sliderFloat("Ball tracking smoothing", rotationSmoothing, 0, 1)
		Gui.setItemTooltip("Make the camera turn more smoothly.")
		positionSmoothing = Gui.sliderFloat("Dolly smoothing", positionSmoothing, 0, 1)
		-- fov/zoom
		fieldOfView = Gui.sliderFloat("FOV", fieldOfView, MINFOV, MAXFOV)
		Gui.setItemTooltip("mouse scroll to increase/decrease FOV. Auto zoom must be disabled.")
		fieldOfViewSmoothing = Gui.sliderFloat("FOV Smoothing", fieldOfViewSmoothing, 0, 1)
		nearClippingPlane = Gui.sliderFloat("Near Clipping (0.001 = off)", nearClippingPlane, 0.001, 1000)
		camera.nearClippingPlane = nearClippingPlane
	end

	-- Gui.separatorText("Stat Tracking")
	if Gui.collapsingHeader("Stat Tracking Tweaks") then
		Gui.text("Touch Detection:")
		TOUCH_PROXIMITY_RADIUS = Gui.sliderFloat("Touch Proximity Radius", TOUCH_PROXIMITY_RADIUS, 50, 300)
		Gui.setItemTooltip("Max distance from ball to detect a touch. Higher = more lenient but may cause false positives.")
		VELOCITY_CHANGE_THRESHOLD = Gui.sliderFloat("Velocity Change Threshold", VELOCITY_CHANGE_THRESHOLD, 50, 500)
		Gui.setItemTooltip("Minimum ball velocity change to count as a confirmed touch. Lower = more sensitive.")
		HAND_COLLISION_BONUS_RADIUS = Gui.sliderFloat("Hand Collision Bonus Radius", HAND_COLLISION_BONUS_RADIUS, 30, 150)
		Gui.setItemTooltip("When hand collision flag is active, extend detection radius by this amount.")
		Gui.separator()
		Gui.text("Possession & Stats:")
		scuffleCooldown = Gui.sliderFloat("Scuffle Cooldown (s)", scuffleCooldown, 0.2, 3)
		Gui.setItemTooltip("Time a player must be the last to touch the ball to gain 'clear' posession.")
		tackleDistance = Gui.sliderFloat("Tackle Distance", tackleDistance, 200, 700)
		Gui.setItemTooltip("Max distance between players for a posession change to count as a turnover instead of an incomplete pass.")
	end

	-- Gui.separatorText("Ball Trail")
	if Gui.collapsingHeader("Ball Trail Tweaks") then
		trailSeconds = Gui.sliderFloat("Trail length (s)", trailSeconds, 0, 2)
		HEAD_COLOR = Gui.sliderFloat3("Head Color", HEAD_COLOR, 0, 1)
		TAIL_COLOR = Gui.sliderFloat3("Tail Color", TAIL_COLOR, 0, 1)
		Gui.newLine()
		P_HEAD_COLOR = Gui.sliderFloat3("Pink Head Color", P_HEAD_COLOR, 0, 1)
		P_TAIL_COLOR = Gui.sliderFloat3("Pink Tail Color", P_TAIL_COLOR, 0, 1)
		Gui.newLine()
		B_HEAD_COLOR = Gui.sliderFloat3("Blue Head Color", B_HEAD_COLOR, 0, 1)
		B_TAIL_COLOR = Gui.sliderFloat3("Blue Tail Color", B_TAIL_COLOR, 0, 1)
		Gui.newLine()
		EX_HEAD_COLOR = Gui.sliderFloat3("Excelsior Head Color", EX_HEAD_COLOR, 0, 1)
		EX_TAIL_COLOR = Gui.sliderFloat3("Excelsior Tail Color", EX_TAIL_COLOR, 0, 1)
		Gui.newLine()
		PR_HEAD_COLOR = Gui.sliderFloat3("Predators Head Color", PR_HEAD_COLOR, 0, 1)
		PR_TAIL_COLOR = Gui.sliderFloat3("Predators Tail Color", PR_TAIL_COLOR, 0, 1)
		Gui.newLine()
		CC_HEAD_COLOR = Gui.sliderFloat3("Ceres Cobs Head Color", CC_HEAD_COLOR, 0, 1)
		CC_TAIL_COLOR = Gui.sliderFloat3("Ceres Cobs Tail Color", CC_TAIL_COLOR, 0, 1)
		Gui.newLine()
		glowMultiplier = Gui.sliderFloat("Glow Multiplier", glowMultiplier, 0.5, 5)
		TRAIL_HEAD_OFFSET = Gui.sliderInt("Ball Trail Start Offset", TRAIL_HEAD_OFFSET, 0, 5)
		MAX_THICKNESS = Gui.sliderFloat("Max Thickness", MAX_THICKNESS, 6, 30)
		MIN_THICKNESS = Gui.sliderFloat("Min Thickness", MIN_THICKNESS, 0.1, 5)
	end

	-- Gui.separatorText("Debug")
	if Gui.collapsingHeader("Debug") then
		debugDrawPossession = Gui.checkbox("Show ball possession indicator", debugDrawPossession)
		Gui.setItemTooltip("Draw a green point above the head of the player with the ball.")
		debugDrawSearch = Gui.checkbox("Debug draw search radius", debugDrawSearch)
		BALL_RADIUS = Gui.sliderFloat("Ball Radius", BALL_RADIUS, 5, 50)
		searchRadiusMult = Gui.sliderFloat("Search Radius x Ball Radius", searchRadiusMult, 1.0, 4.0)
		if Gui.button("Send Server Name to logs") then
			print("MYCURRENTSERVER: " .. serverName)
		end
	end
end

function tick(dt)
	-- 1. init and data fetch
	simTime += dt
	if not ARENAS or not ARENAS[currentArena] then
		initializeArenas()
		if not ARENAS or not ARENAS[currentArena] then
			return
		end
	end

	-- cache frame data early for auto-arena
	currentFrame = getGameData()
	local balls = currentFrame.balls
	local players = currentFrame.players

	-- auto-arena selection (before using currentArena)
	updateAutoArena(players)

	local a = ARENAS[currentArena]
	local aCoords = a.transform.position

	-- set per-arena up direction from arena rotation
	currentArenaUp = a.transform.rotation:getUpVector():getSafeNormal()

	currentSlotId = arena2Slot[currentArena]
	currentGameData = currentSlotId and SpectatorGamemodes.getGamemodeData(currentSlotId)
	currentArenaPlayers, currentTeam0Players, currentTeam1Players = getPlayersInArenaByCenter(players)

	-- obs recording trigger setup
	local masterPlayer = currentFrame:getPlayerByName(masterPlayerName)
	if masterPlayer then
		-- print("Master player found: " .. masterPlayerName)
		updateRecordingTrigger(dt, masterPlayer)
	end

	-- 2. kbm input handling
	getInputs()

	-- 3. check for recording trigger confirmation override
	if showConfirmationTimer > 0 then
		showConfirmationTimer -= dt
		local forwardVector = confirmationTargetRotation:getForwardVector()
		local camPosition = confirmationTargetPosition + (forwardVector * CONFIRMATION_DISTANCE)
		local camTarget = confirmationTargetPosition

		camera.positionSmoothing = 0.0
		camera.rotationSmoothing = 0.0
		camera.position = camPosition
		camera:lookAt(camTarget, currentArenaUp)
		camera.fieldOfView = fieldOfView
		return
	end

	-- 4. world frame setup
	local origin = Vec3.new(aCoords.x, aCoords.y, aCoords.z)
	local worldUp, worldRight, worldForward, axisY = getWorldData(origin, currentArenaUp)
	
	-- 5. ball pos/vel
	local ballPos, ballVel = getBallPosVel(aCoords, balls, worldUp, worldRight, axisY)
	if not ballPos then
		ballPos = origin
		ballVel = Vec3.zeroVector
	end
	
	-- 6. score tracking and round logic
	if currentGameData then
		if currentGameData.isGameRunning then
			updateLastTouch(ballPos, ballVel, currentArenaPlayers, currentGameData)
			updateScoreTracking(dt, currentGameData)
		end
		if currentGameData.isGameRunning == false and wasGameRunning == true then
			-- round ended
			currentRound += 1
			print(chapterTriggerString)
			print(roundEndTriggerString)
			-- logGameEvent(currentGameData.timeSeconds, "ROUND_END", "Round " .. currentRound, nil, nil)

			-- update play status with final score
			local score0 = currentGameData.teams and currentGameData.teams[1] and currentGameData.teams[1].score or 0
			local score1 = currentGameData.teams and currentGameData.teams[2] and currentGameData.teams[2].score or 0
			currentPlayStatus = string.format("Game over. Score: %d - %d", score0, score1)
		elseif currentGameData.isGameRunning == true and wasGameRunning == false then
			-- round started
			print(chapterTriggerString)
			print(roundStartTriggerString)
			-- logGameEvent(currentGameData.timeSeconds, "ROUND_START", "Round " .. currentRound, nil, nil)
			currentPlayStatus = "Round start."
		end

		-- update previous round state
		wasGameRunning = currentGameData.isGameRunning
	else
		-- no game data, reset round state
		wasGameRunning = false
	end
	
	-- 7. camera pos calculation
	local prevSide = currentSide
	local prevInSewer = isCurrentlyInSewer
	local dollyPos, isInSewer = calculateSidelineCameraPosition(ballPos, origin, worldUp, worldRight, axisY, dt)
	isCurrentlyInSewer = isInSewer

	local didSewerTransition = (prevInSewer ~= isCurrentlyInSewer)

	local currSide = currentSide
	
	-- 8. update camera state
	local camPos = camera:getSmoothedPosition()
	fieldOfView = autoZoomUpdate(ballPos, camPos, dt)
	updateCameraState(dollyPos, ballPos, ballVel, worldForward, prevSide, currSide, fieldOfView, didSewerTransition)

	-- 9. drawing
	drawBallTrail(ballPos)
	
	if drawBallOutline then
		local camUp, camRight, camForward = getCamVectors()
		worldDrawDebug(aCoords, ballPos, camPos, camUp, camRight, camForward, dt)
	end

	if debugDrawSearch then
		debugDrawSearchSphere(ballPos, BALL_RADIUS * searchRadiusMult)
	end

	if debugDrawPossession and lastTouchPlayer then
		local headPos = lastTouchPlayer.head.position
		local aboveHead = headPos + (worldUp * 50)
		WorldDraw.drawPoint(aboveHead, 0, 1, 0, 20, 0)
	end
end
