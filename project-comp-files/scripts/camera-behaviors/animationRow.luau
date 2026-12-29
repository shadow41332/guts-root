local Spline = require("spline")
local Utils = require("utils")

export type AnimationRow = {
	name: string, -- display name
	id: string, -- Unique ID
	bIsReplay: boolean,
	replay: Replay?,
	childrenShown: boolean,
	children: { AnimationRow? },
	interpolationMode: number,
	isGraphOpen: boolean,
	spline: Spline.propertySpline?, -- may be nil if not a leaf
}

-- Ensure that loading the same replay multiple times has a different ID
local nextReplayInstanceId = 0
function generateReplayId(replayName: string): string
	nextReplayInstanceId += 1
	return replayName .. "#" .. tostring(nextReplayInstanceId)
end

local AnimationRow = {
	REPLAYS = "replays",
	POSITION_X = "position.x",
	POSITION_Y = "position.y",
	POSITION_Z = "position.z",
	ROTATION = "rotation",
	PITCH = "pitch",
	YAW = "yaw",
	ROLL = "roll",
	FIELD_OF_VIEW = "field of view",
	DEPTH_OF_FIELD = "depth of field",
}

function initializeRows(propertyTree): AnimationRow
	local children = {}
	if propertyTree.children then
		for i = 1, #propertyTree.children do
			children[i] = initializeRows(propertyTree.children[i])
		end
	end
	return {
		name = propertyTree.name,
		id = propertyTree.name,
		bIsReplay = false,
		replay = nil,
		-- The top-level "all" row starts expanded so the tree is visible by default.
		childrenShown = propertyTree.name == "all",
		children = children,
		interpolationMode = 2,
		isGraphOpen = false,
		spline = { properties = nil, lut = nil },
	}
end

function unloadReplayInstance(replay: Replay?)
	if not replay then
		return
	end
	local loadedReplays = Replay.listLoaded()
	for i = 1, #loadedReplays do
		if Replay.getByIndex(i) == replay then
			Replay.unloadByIndex(i)
			return
		end
	end
end

function AnimationRow.unloadRowReplay(row: AnimationRow)
	if row and row.bIsReplay then
		unloadReplayInstance(row.replay)
	end
end

function AnimationRow.new(): AnimationRow
	local propertyTree = {
		name = "all",
		children = {
			{
				name = "position",
				children = {
					{ name = "position.x", children = {} },
					{ name = "position.y", children = {} },
					{ name = "position.z", children = {} },
				},
			},
			{
				name = "rotation",
				children = {
					{ name = "roll", children = {} },
					{ name = "pitch", children = {} },
					{ name = "yaw", children = {} },
				},
			},
			{ name = "field of view", children = {} },
			{ name = "depth of field", children = {} },
		},
	}

	return initializeRows(propertyTree)
end

function AnimationRow.addReplay(rows: AnimationRow, replayName: string, snapTimeInterval: number): AnimationRow?
	if not rows.children then
		return nil
	end
	local replayDropdown = AnimationRow.getProperty(rows, "replays")
	if not replayDropdown then
		table.insert(rows.children, {
			name = "replays",
			id = "replays",
			bIsReplay = false,
			replay = nil,
			childrenShown = true,
			children = {},
			interpolationMode = 2,
			isGraphOpen = false,
			spline = { properties = nil, lut = nil },
		})
		replayDropdown = AnimationRow.getProperty(rows, "replays")
	end
	if not replayDropdown or not replayDropdown.children then
		return nil
	end

	local replayFile = Replay.load(replayName)
	if not replayFile then
		return nil
	end

	local replay: AnimationRow = {
		name = replayName,
		id = generateReplayId(replayName),
		bIsReplay = true,
		replay = replayFile,
		childrenShown = false,
		children = {},
		interpolationMode = 2,
		isGraphOpen = false,
		spline = { properties = nil, lut = nil },
	}
	table.insert(replayDropdown.children, replay)

	Spline.writePoint(replay.spline, 0, 0, snapTimeInterval)
	Spline.writePoint(replay.spline, replayFile:getDurationSeconds(), replayFile:getDurationSeconds(), snapTimeInterval)
	return replay
end

function AnimationRow.removeReplay(rows: AnimationRow, id: string): boolean
	if not rows.children then
		return false
	end
	local replayDropdown = AnimationRow.getProperty(rows, "replays")
	if not replayDropdown or not replayDropdown.children then
		return false
	end
	for i, child in replayDropdown.children do
		if child and child.id == id then
			unloadReplayInstance(child.replay)
			table.remove(replayDropdown.children, i)
			break
		end
	end
	-- remove replays dropdown if there are no more replays under it
	if #replayDropdown.children <= 0 then
		for i, child in rows.children do
			if child and child.name == "replays" then
				table.remove(rows.children, i)
			end
		end
	end
	return true
end

function AnimationRow.getProperty(rows: AnimationRow, name: string): AnimationRow?
	for i, row in AnimationRow.traverse(rows) do
		if row and row.name == name then
			return row
		end
	end
	return nil
end

function AnimationRow.traverseLeaves(root)
	local allRows = {}
	if root.children and #root.children > 0 then
		for i = 1, #root.children do
			local newRows = AnimationRow.traverseLeaves(root.children[i])
			for j = 1, #newRows do
				allRows[#allRows + 1] = newRows[j]
			end
		end
		return allRows
	else
		return { root }
	end
end

function AnimationRow.traverse(root)
	local allRows = {}
	if root.children and #root.children > 0 then
		allRows[1] = root
		for i = 1, #root.children do
			local newRows = AnimationRow.traverse(root.children[i])
			for j = 1, #newRows do
				allRows[#allRows + 1] = newRows[j]
			end
		end
		return allRows
	else
		return { root }
	end
end

function AnimationRow.setInterpModeRecursive(root: AnimationRow, newMode: number)
	if root == nil then
		return
	end
	root.interpolationMode = newMode
	if root.children then
		for i, child in root.children do
			AnimationRow.setInterpModeRecursive(child, newMode)
		end
	end
end

function AnimationRow.removePointRecursive(root: AnimationRow, t: number, snapTimeInterval: number)
	if root == nil then
		return
	end
	Spline.removePointAtTime(root.spline, t, snapTimeInterval)
	if root.children then
		for i, child in root.children do
			-- Hardcode the add point not adding replay points
			if child.name ~= AnimationRow.REPLAYS then
				AnimationRow.removePointRecursive(child, t, snapTimeInterval)
			end
		end
	end
end

function AnimationRow.addPointRecursive(root: AnimationRow, t: number, snapTimeInterval: number)
	if root == nil or not root.spline then
		return
	end
	if root.name then
		Spline.writePoint(root.spline, t, AnimationRow.getRealValue(root.name), snapTimeInterval)
	else
		Spline.writePoint(root.spline, t, 0, snapTimeInterval)
	end
	if root.children then
		for i, child in root.children do
			-- Hardcode the add point not adding replay points
			if child.name ~= AnimationRow.REPLAYS then
				AnimationRow.addPointRecursive(child, t, snapTimeInterval)
			end
		end
	end
end

function AnimationRow.getRealValue(name: string): number
	if name == AnimationRow.POSITION_X then
		return camera.position.x
	elseif name == AnimationRow.POSITION_Y then
		return camera.position.y
	elseif name == AnimationRow.POSITION_Z then
		return camera.position.z
	elseif name == AnimationRow.ROLL then
		return camera.rotation:euler().x
	elseif name == AnimationRow.PITCH then
		return camera.rotation:euler().y
	elseif name == AnimationRow.YAW then
		return camera.rotation:euler().z
	elseif name == AnimationRow.FIELD_OF_VIEW then
		return camera.fieldOfView
	elseif name == AnimationRow.DEPTH_OF_FIELD then
		return postProcessSettings.depthOfFieldFocalDistance
	end
	return 0
end

function AnimationRow.traverseDownAndCollectPoints(root, snapTimeInterval: number)
	local xValues = {}
	local seenX = {}
	for i, row in AnimationRow.traverseLeaves(root) do
		for j, p in Spline.getKeyframesFromGraph(row.spline.properties) do
			-- add to table unless it's a duplicate
			local alignedX = Utils.alignTo(p.x, snapTimeInterval)
			if not seenX[alignedX] then
				table.insert(xValues, Utils.alignTo(alignedX, snapTimeInterval))
				seenX[alignedX] = true
			end
		end
	end
	local allPoints = {} -- x is only meaningful value, y is always zero
	for _, xVal in xValues do
		table.insert(allPoints, Vec2.new(xVal, 0))
	end
	return allPoints
end

return AnimationRow
