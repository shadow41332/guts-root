--!strict
camera.positionSmoothing = 0
camera.rotationSmoothing = 0
camera.fieldOfViewSmoothing = 0

local Spline = require("spline")
local AnimationRow = require("animationRow")
local Utils = require("utils")
type AnimationRow = AnimationRow.AnimationRow

local interpQuatList = require("interpQuatList")

local rows: AnimationRow = AnimationRow.new()

local InterpMode = {
	LINEAR = 1,
	SMOOTH = 2,
	CUSTOM = 3,
}
-- Display labels, indexed by the InterpMode value.
local interpLabels = {
	"Linear",
	"Smooth",
	"Custom",
}

local timelineStart = 0
local timelineEnd = 60
local snapTimeInterval = 1 / 30
local rangeStartTime = 0
local rangeEndTime = 20
local playbackTime = 0
local scrollSpeed = 1

-- Visualize every 5th frame
local visualSplineLOD = 2
local visualizeLut = true
local showDirectionLines = true

local animating = false
local editing = true

local NEW_ANIM_DEFAULT_NAME = "New Animation"
local savedAnimations = {}
-- currentIndex 0 means the active animation is a new, unsaved animation
local currentIndex = 0
local currentName = NEW_ANIM_DEFAULT_NAME
-- Awaiting confirmation when when changing animations and there are unsaved edits.
-- nil = none, -1 = pending new animation, >0 = pending saved index.
local pendingSwitch: number? = nil

function GetPreviousKeyframeTime(time: number): number
	local points = AnimationRow.traverseDownAndCollectPoints(rows, snapTimeInterval)
	local result = timelineStart
	local found = false
	for i, p in points do
		if p.x < time - snapTimeInterval * 0.5 then
			if not found or p.x > result then
				result = p.x
				found = true
			end
		end
	end
	return result
end

function GetNextKeyframeTime(time: number): number
	local points = AnimationRow.traverseDownAndCollectPoints(rows, snapTimeInterval)
	local result = timelineEnd
	local found = false
	for i, p in points do
		if p.x > time + snapTimeInterval * 0.5 then
			if not found or p.x < result then
				result = p.x
				found = true
			end
		end
	end
	return result
end

function onGui()
	-- Animation file selection
	local dirty = isDirty()
	local selectorLabel = currentName
	if dirty then
		selectorLabel = currentName .. " (unsaved)"
	end
	Gui.setNextItemWidth(300)
	if Gui.beginCombo("##animationSelector", selectorLabel) then
		if Gui.selectable(Icon.Plus .. " New Animation", currentIndex <= 0) then
			if dirty then
				pendingSwitch = -1
			else
				newAnimation()
			end
		end
		for i, anim in ipairs(savedAnimations) do
			if Gui.selectable(anim.name .. "##anim" .. i, i == currentIndex) then
				if i ~= currentIndex and dirty then
					pendingSwitch = i
				else
					selectAnimation(i)
				end
			end
		end
		Gui.endCombo()
	end

	-- Warn before discarding unsaved edits when switching animations.
	if pendingSwitch ~= nil and not dirty then
		if pendingSwitch == -1 then
			newAnimation()
		else
			selectAnimation(pendingSwitch)
		end
		pendingSwitch = nil
	end
	if pendingSwitch ~= nil then
		Gui.text("Unsaved changes will be lost.")
		if Gui.button("Discard##switch") then
			if pendingSwitch == -1 then
				newAnimation()
			else
				selectAnimation(pendingSwitch)
			end
			pendingSwitch = nil
		end
		Gui.sameLine()
		if Gui.button("Cancel##switch") then
			pendingSwitch = nil
		end
	end
	Gui.sameLine()
	-- Rename the active animation
	Gui.setNextItemWidth(300)
	local newName = Gui.inputText("Name##animationName", currentName)
	if newName ~= currentName then
		currentName = newName
		if currentIndex > 0 and savedAnimations[currentIndex] then
			savedAnimations[currentIndex].name = currentName
		end
	end

	if Gui.button(Icon.Save) then
		saveCurrentAnimation()
	end
	Gui.setItemTooltip("Save this animation")
	Gui.sameLine()
	-- Reload animation from config
	if Gui.button(Icon.Redo) then
		if currentIndex > 0 and savedAnimations[currentIndex] then
			load(savedAnimations[currentIndex].data)
			currentName = savedAnimations[currentIndex].name
			updateAllSplineLuts()
		else
			newAnimation()
		end
	end
	Gui.setItemTooltip("Discard unsaved changes and reload this animation")
	Gui.sameLine()
	-- A new, unsaved animation has nothing to delete.
	if currentIndex <= 0 then
		Gui.beginDisabled()
	end
	if Gui.button(Icon.Trash .. "##deleteAnimation") then
		deleteAnimation(currentIndex)
	end
	Gui.setItemTooltip("Delete this animation")
	if currentIndex <= 0 then
		Gui.endDisabled()
	end
	Gui.sameLine()
	Gui.setNextItemWidth(100)
	timelineEnd = Gui.dragFloat("Length", timelineEnd, 0.1, 1, timelineEnd + 10)
	Gui.sameLine()
	Gui.setNextItemWidth(100)
	local framesPerSecond = Gui.dragFloat("Frames Per Second", 1 / snapTimeInterval, 1, 1, 120)
	snapTimeInterval = 1 / framesPerSecond
	Gui.sameLine()
	showDirectionLines = Gui.checkbox("Direction Lines", showDirectionLines)

	Gui.separator()

	if Gui.beginTable("Animation Table", 3) then
		Gui.tableSetupColumn("Name")
		Gui.tableSetupColumn("Controls")
		Gui.tableSetupColumn("Timeline")
		Gui.tableHeadersRow()

		Gui.tableNextColumn()
		-- Select replay to animate
		local replays = Replay.listAll()
		table.sort(replays, function(a, b)
			return a > b
		end)
		if Gui.beginCombo("##replay selector", "add a replay...") then
			for i, replay in replays do
				if Gui.selectable(replay, false) then
					AnimationRow.addReplay(rows, replay, snapTimeInterval)
				end
			end
			Gui.endCombo()
		end
		Gui.tableNextColumn()

		-- Edit mode toggle
		if editing then
			if Gui.button(Icon.PenSquare) then
				editing = false
			end
			Gui.setItemTooltip("Exit freecam editing mode")
		else
			local keys = { Input.Key.Q, Input.Key.W, Input.Key.E, Input.Key.A, Input.Key.S, Input.Key.D }
			local keyPressed = false
			for i, key in keys do
				keyPressed = keyPressed or Input.getKeyDown(key)
			end

			if Gui.button(Icon.PencilAlt) or keyPressed then
				editing = true
				local freecam = getCameraById("anotheraxiom.freecam")
				if freecam then
					sendMessage(
						freecam,
						{ messageType = "setTransform", rotation = camera.rotation, position = camera.position, fieldOfView = camera.fieldOfView }
					)
				end
			end
			Gui.setItemTooltip("Enter freecam editing mode")
		end
		Gui.sameLine()
		-- Playback controls
		if Gui.button(Icon.StepBackward .. "##jumpStart") then
			playbackTime = timelineStart
		end
		Gui.setItemTooltip("Jump to start")
		Gui.sameLine()
		if Gui.button(Icon.Backward .. "##prevKeyframe") then
			playbackTime = GetPreviousKeyframeTime(playbackTime)
		end
		Gui.setItemTooltip("Previous keyframe")
		Gui.sameLine()
		if animating then
			if Gui.button(Icon.Pause .. "##playPause") then
				animating = false
			end
			Gui.setItemTooltip("Pause")
		else
			if Gui.button(Icon.Play .. "##playPause") then
				play()
			end
			Gui.setItemTooltip("Play")
		end
		Gui.sameLine()
		if Gui.button(Icon.Forward .. "##nextKeyframe") then
			playbackTime = GetNextKeyframeTime(playbackTime)
		end
		Gui.setItemTooltip("Next keyframe")
		Gui.sameLine()
		if Gui.button(Icon.StepForward .. "##jumpEnd") then
			playbackTime = timelineEnd
		end
		Gui.setItemTooltip("Jump to end")
		Gui.sameLine()
		Gui.text(string.format("%.2f", playbackTime))
		Gui.tableNextColumn()
		local range = Gui.rangeSlider("timelineRange", Vec2.new(rangeStartTime, rangeEndTime), timelineStart, timelineEnd, true)
		rangeStartTime = range.x
		rangeEndTime = range.y
		playbackTime = Gui.timeline(
			"timeline",
			playbackTime,
			Utils.roundUp(rangeStartTime, snapTimeInterval),
			rangeEndTime,
			if Input.getKey(Input.Key.LeftShift) or animating then 0 else snapTimeInterval
		)
		playbackTime = math.clamp(playbackTime, timelineStart, timelineEnd)

		Gui.tableNextColumn()
		renderRowsRecursive(rows, 0)
		Gui.endTable()
	end
end

function drawReplaySlider(row: AnimationRow)
	if not row.spline or not row.spline.properties then
		return
	end

	Gui.pushId(row.id)

	if #row.spline.properties < (2 * 3) then
		Gui.popId()
		return
	end

	local startPoint = row.spline.properties[2]
	local endPoint = row.spline.properties[#row.spline.properties - 1]
	local replaySpeed = (endPoint.y - startPoint.y) / (endPoint.x - startPoint.x)

	local timelineRange = Vec2.new(startPoint.x, endPoint.x)

	local newTimelineRange = Gui.rangeSlider("replaySlider", timelineRange, rangeStartTime, rangeEndTime, false)

	local deltaStart = newTimelineRange.x - timelineRange.x
	local deltaEnd = newTimelineRange.y - timelineRange.y

	local startChanged = math.abs(deltaStart) > snapTimeInterval
	local endChanged = math.abs(deltaEnd) > snapTimeInterval

	if startChanged and endChanged then
		-- If grabbed then offset both ends
		Spline.removePointAtTime(row.spline, startPoint.x, snapTimeInterval)
		Spline.writePoint(row.spline, newTimelineRange.x, startPoint.y, snapTimeInterval)

		Spline.removePointAtTime(row.spline, endPoint.x, snapTimeInterval)
		Spline.writePoint(row.spline, newTimelineRange.y, endPoint.y, snapTimeInterval)
	elseif startChanged then
		-- If start dragged then adjust start
		local newStartTime = newTimelineRange.x
		local newStartValue = startPoint.y + deltaStart * replaySpeed

		-- Ensure we don't go below 0
		if newStartValue < 0 then
			newStartTime = -startPoint.y / replaySpeed + startPoint.x
			newStartValue = 0
		end

		Spline.removePointAtTime(row.spline, startPoint.x, snapTimeInterval)
		Spline.writePoint(row.spline, newStartTime, newStartValue, snapTimeInterval)
	elseif endChanged then
		-- If end dragged then adjust end
		local replayFile = row.replay
		if not replayFile then
			return
		end

		local newEndTime = newTimelineRange.y
		local newEndValue = endPoint.y + deltaEnd * replaySpeed

		-- Ensure we don't go over the length of the replay
		local replayLength = replayFile:getDurationSeconds()
		if newEndValue > replayLength then
			newEndTime = (replayLength - endPoint.y) / replaySpeed + endPoint.x
			newEndValue = replayLength
		end

		Spline.removePointAtTime(row.spline, endPoint.x, snapTimeInterval)
		Spline.writePoint(row.spline, newEndTime, newEndValue, snapTimeInterval)
	end

	Gui.popId()
end

-- Format display label for a row, adding (1), (2), etc for duplicate replays.
function replayDisplayLabel(row: AnimationRow): string
	if not row.bIsReplay then
		return row.name
	end
	local replayDropdown = AnimationRow.getProperty(rows, AnimationRow.REPLAYS)
	if not replayDropdown or not replayDropdown.children then
		return row.name
	end
	local occurrence = 0
	for i, child in replayDropdown.children do
		if child and child.name == row.name then
			occurrence += 1
			if child.id == row.id then
				if occurrence > 1 then
					return row.name .. " (" .. tostring(occurrence) .. ")"
				end
				return row.name
			end
		end
	end
	return row.name
end

local wasDragging = {}
local dragCopies = {}
local dragParentCopy = {}
function renderRowsRecursive(row: AnimationRow, depth)
	if row == nil then
		return
	end
	-- Spacing based on depth
	Gui.text(string.rep(" ", 2 * depth))
	Gui.sameLine()

	if #row.children ~= 0 then
		-- row is not a leaf, so it can be expanded or minimized
		if row.childrenShown then
			if Gui.button(Icon.CaretDown .. "##" .. row.id) then
				row.childrenShown = false
			end
		else
			if Gui.button(Icon.CaretRight .. "##" .. row.id) then
				row.childrenShown = true
			end
		end
	end
	Gui.sameLine()

	-- press x to remove replay
	local replayExists = row.bIsReplay
	if replayExists then
		Gui.sameLine()
		if Gui.smallButton("x##remove_replay" .. row.id) then
			AnimationRow.removeReplay(rows, row.id)
		end
	end

	-- Property name
	Gui.sameLine()
	Gui.text(replayDisplayLabel(row))

	Gui.tableNextColumn()

	local rangeStartTimeRounded = Utils.roundUp(rangeStartTime, snapTimeInterval)
	if row.children and #row.children ~= 0 then
		-- Row has children (no data / metarow)
		local subPoints = AnimationRow.traverseDownAndCollectPoints(row, snapTimeInterval)
		local hoveredKf = Utils.pointAtX(subPoints, playbackTime, snapTimeInterval)
		if hoveredKf == -1 then
			if Gui.button(Icon.Plus .. "##" .. row.id) then
				AnimationRow.addPointRecursive(row, playbackTime, snapTimeInterval)
				updateAllSplineLuts()
			end
			Gui.setItemTooltip("Add a keyframe")
		else
			if Gui.button(Icon.Minus .. "##" .. row.id) then
				AnimationRow.removePointRecursive(row, playbackTime, snapTimeInterval)
				updateAllSplineLuts()
			end
			Gui.setItemTooltip("Remove a keyframe")
		end

		-- Interpolation modes
		Gui.sameLine()
		if Gui.beginCombo("##" .. row.id, interpLabels[row.interpolationMode]) then
			for j = 1, #interpLabels do
				if Gui.selectable(interpLabels[j], j == row.interpolationMode) then
					row.interpolationMode = j
					AnimationRow.setInterpModeRecursive(row, j)
				end
			end
			Gui.endCombo()
		end
		if row.name == AnimationRow.ROTATION then
			-- only linear and smooth are allowed
			if row.interpolationMode == InterpMode.CUSTOM then
				row.interpolationMode = InterpMode.SMOOTH
			end
		end
		if row.name == AnimationRow.REPLAYS then
			if row.interpolationMode == InterpMode.SMOOTH then
				row.interpolationMode = InterpMode.LINEAR
			end
		end

		Gui.tableNextColumn()
		local keyframeRowID = "keyframeRow" .. row.id
		-- if one of the dragged points is over another point, add another dummy point
		if wasDragging[keyframeRowID] and #dragParentCopy < #subPoints then
			for i, point in ipairs(dragParentCopy) do
				local selectedKfs = Gui.keyframeRowSelectedKeyframes(keyframeRowID)
				if Utils.pointAtX(subPoints, point.x, snapTimeInterval) ~= selectedKfs[i] then
					table.insert(subPoints, subPoints[#subPoints])
				end
			end
		end
		local newSubPoints = Gui.keyframeRow(keyframeRowID, subPoints, playbackTime, rangeStartTimeRounded, rangeEndTime, snapTimeInterval)
		newSubPoints = Utils.clampPointsX(newSubPoints, timelineStart, timelineEnd)
		-- handle dragging of parent keyframes
		if Gui.keyframeRowIsDragging(keyframeRowID) then
			local selectedKfs = Gui.keyframeRowSelectedKeyframes(keyframeRowID)
			if not wasDragging[keyframeRowID] then
				-- runs once when dragging starts
				wasDragging[keyframeRowID] = true
				-- create a copy of all the row data for all the children
				local leaves = AnimationRow.traverseLeaves(row)
				for _, leaf in leaves do
					dragCopies[leaf.id] = Spline.copy(leaf.spline)
				end
				-- copy of parent points
				local allParentPoints = {}
				dragParentCopy = {}
				for i, point in subPoints do
					allParentPoints[i] = Vec2.new(point.x, point.y)
				end
				for _, kfIndex in selectedKfs do
					if allParentPoints[kfIndex] then
						table.insert(dragParentCopy, allParentPoints[kfIndex])
					end
				end
			end
			local firstSelectedKf = selectedKfs[1]
			local dragDelta = newSubPoints[firstSelectedKf].x - dragParentCopy[1].x
			local leaves = AnimationRow.traverseLeaves(row)
			for _, leaf in leaves do
				leaf.spline = Spline.dragPoints(dragParentCopy, dragDelta, dragCopies[leaf.id], snapTimeInterval)
			end
		elseif wasDragging[keyframeRowID] then
			-- Drag just ended; the widget may have merged overlapping points this frame, so don't treat that as a delete.
			wasDragging[keyframeRowID] = false
		elseif #newSubPoints < #subPoints then
			-- The keyframe row widget deleted keyframe(s) (right-click Delete or Delete key).
			-- Propagate the removal to every child spline.
			for _, oldPoint in subPoints do
				if Utils.pointAtX(newSubPoints, oldPoint.x, snapTimeInterval) == -1 then
					AnimationRow.removePointRecursive(row, oldPoint.x, snapTimeInterval)
				end
			end
			updateAllSplineLuts()
		end
	else
		-- Leaf row
		-- Property Controls
		-- Add/remove a keyframe
		if not (row.name == "pitch" or row.name == "yaw" or row.name == "roll") and row.spline then
			local hoveredKf = Spline.keyframeAtTime(row.spline, playbackTime, snapTimeInterval)
			local valueAtPlayhead = Spline.evalSpline(playbackTime, row.spline)
			if hoveredKf == -1 then
				if Gui.button(Icon.Plus .. "##" .. row.id) then
					Spline.writePoint(row.spline, playbackTime, AnimationRow.getRealValue(row.name), snapTimeInterval)
				end
				Gui.setItemTooltip("Add a keyframe##2")
			else
				if Gui.button(Icon.Minus .. "##" .. row.id) then
					Spline.removePoint(row.spline, hoveredKf)
				end
				Gui.setItemTooltip("Remove a keyframe##2")
			end

			Gui.sameLine()
			if Gui.beginCombo("##" .. row.id, interpLabels[row.interpolationMode]) then
				for j = 1, #interpLabels do
					if Gui.selectable(interpLabels[j], j == row.interpolationMode) then
						row.interpolationMode = j
					end
				end
				Gui.endCombo()
			end
			if replayExists then
				if row.interpolationMode == InterpMode.SMOOTH then
					row.interpolationMode = InterpMode.LINEAR
				end
			end

			Gui.sameLine()
			if not row.spline or not row.spline.properties or #row.spline.properties <= 0 then
				Gui.beginDisabled()
				row.isGraphOpen = false
			end
			if Gui.button(Icon.ChartLine .. "##" .. row.id) then
				row.isGraphOpen = not row.isGraphOpen
			end
			if not row.spline or not row.spline.properties or #row.spline.properties <= 0 then
				Gui.setItemTooltip("Add points to view graph")
				Gui.endDisabled()
			else
				if row.isGraphOpen then
					Gui.setItemTooltip("Close graph view")
				else
					Gui.setItemTooltip("Open graph view")
				end
			end
			Gui.sameLine()
			Gui.text(string.format("%.2f", valueAtPlayhead))
		else
			-- for quaternion interpolated rotation keyframes, just show values and no controls
			local valueAtPlayhead = 0
			local rotEval = evalRotationSquad(playbackTime)
			if rotEval then
				if row.name == "roll" then
					valueAtPlayhead = rotEval:euler().x
				end
				if row.name == "pitch" then
					valueAtPlayhead = rotEval:euler().y
				end
				if row.name == "yaw" then
					valueAtPlayhead = rotEval:euler().z
				end
			end
			Gui.text(string.format("%.2f", valueAtPlayhead))
		end
		Gui.tableNextColumn()

		if row.interpolationMode == InterpMode.CUSTOM and row.isGraphOpen then
			Gui.beginDisabled()
		end
		local keyframeRowID = "keyframeRow" .. row.id
		if not row.spline then
			return
		end
		if not row.spline.properties then
			row.spline.properties = {}
		end
		if not row.spline.properties then
			return
		end

		if replayExists then
			drawReplaySlider(row)
		end

		local onCurvePoints = Gui.keyframeRow(
			keyframeRowID,
			Spline.getKeyframesFromGraph(row.spline.properties),
			playbackTime,
			rangeStartTimeRounded,
			rangeEndTime,
			snapTimeInterval
		)
		onCurvePoints = Utils.clampPointsX(onCurvePoints, timelineStart, timelineEnd)
		if row.interpolationMode == InterpMode.CUSTOM and row.isGraphOpen then
			Gui.endDisabled()
		end
		-- merge keyframes in the same position
		if not Gui.keyframeRowIsDragging(keyframeRowID) then
			onCurvePoints = Utils.mergeAlignDuplicateX(onCurvePoints, snapTimeInterval)
		end

		-- Graph
		updateGraphPoints(onCurvePoints, row.spline.properties, row.interpolationMode)
		if row.isGraphOpen then
			if row.interpolationMode ~= InterpMode.CUSTOM then
				Gui.beginDisabled()
			end
			Gui.text("test " .. row.name)
			local graphOutput = Utils.prependFirstPoint(
				Gui.graphEditor(
					"graphEditor" .. row.id,
					Utils.ignoreFirstPoint(Utils.sortByXBezier(row.spline.properties)),
					playbackTime,
					rangeStartTimeRounded,
					rangeEndTime,
					snapTimeInterval
				)
			)
			if row.interpolationMode == InterpMode.CUSTOM then
				row.spline.properties = graphOutput
			end
			if row.interpolationMode ~= InterpMode.CUSTOM then
				Gui.endDisabled()
			end
		end
	end

	-- Recursively handle children
	if row.childrenShown and row.children then
		for i, v in row.children do
			Gui.tableNextRow()
			Gui.tableNextColumn()
			if v then
				renderRowsRecursive(v, depth + 1)
			end
		end
	end
end

function refreshLeafSpline(row: AnimationRow)
	if not row or not row.spline or not row.spline.properties then
		return
	end
	-- Don't overwrite custom curves.
	if row.interpolationMode ~= InterpMode.CUSTOM then
		local onCurvePoints = Spline.getKeyframesFromGraph(row.spline.properties)
		if #onCurvePoints > 0 then
			updateGraphPoints(onCurvePoints, row.spline.properties, row.interpolationMode)
		end
	end
	row.spline.lut = Spline.updateSplineLut(row.spline)
end

function updateAllSplineLuts()
	if not rows then
		return
	end
	for i, row in AnimationRow.traverseLeaves(rows) do
		refreshLeafSpline(row)
	end
end

local sortedIndices = {}

function updateGraphPoints(onCurvePoints: { Vec2 }, graphPoints: { Vec2 }, currentMode: number)
	if graphPoints == nil then
		graphPoints = {}
	end
	if #onCurvePoints == 0 then
		graphPoints = {}
		return
	end
	local offset = 1
	if currentMode == InterpMode.LINEAR then
		for i = 1, #onCurvePoints - 1 do
			graphPoints[i * 3 - 1 + offset] = onCurvePoints[i]
			graphPoints[i * 3 + offset] = onCurvePoints[i + 1]
			graphPoints[i * 3 - 2 + offset] = onCurvePoints[i]
		end
		graphPoints[#graphPoints] = onCurvePoints[#onCurvePoints]
	elseif currentMode == InterpMode.SMOOTH then
		table.clear(graphPoints)
		sortedIndices = {}
		for i = 1, #onCurvePoints do
			table.insert(sortedIndices, i)
		end
		table.sort(sortedIndices, function(a, b)
			return onCurvePoints[a].x < onCurvePoints[b].x
		end)
		graphPoints[sortedIndices[1] * 3 - 1 + offset] = onCurvePoints[sortedIndices[1]]
		local tension = 0.33
		for i = 1, #onCurvePoints do
			local center = i --sortedIndices[i]
			local left = 0
			local right = 0
			for unsortedIndex, sortedIndex in sortedIndices do
				if sortedIndex == center then
					left = sortedIndices[unsortedIndex - 1]
					right = sortedIndices[unsortedIndex + 1]
					break
				end
			end
			if not left then --i < 2 then
				-- left edge (no easing)
				graphPoints[i * 3 - 1 + offset] = onCurvePoints[center] -- right
				if i * 3 - 3 + offset >= 0 then
					graphPoints[i * 3 - 3 + offset] = onCurvePoints[center]
				end
			elseif not right then --i > #onCurvePoints - 1 then
				-- right edge (easing)
				local vec = Vec2.new(onCurvePoints[center].x - onCurvePoints[left].x, 0)
				graphPoints[i * 3 - 3 + offset] = onCurvePoints[center] - vec * tension -- left
				graphPoints[i * 3 - 1 + offset] = onCurvePoints[center] -- right
			else
				-- everywhere in the middle
				local leftCurveWidth = onCurvePoints[center].x - onCurvePoints[left].x
				local rightCurveWidth = onCurvePoints[right].x - onCurvePoints[center].x
				local vec = onCurvePoints[right] - onCurvePoints[left]
				local a = Utils.lerp(0, 1, leftCurveWidth / (leftCurveWidth + rightCurveWidth))
				graphPoints[i * 3 - 3 + offset] = onCurvePoints[center] - vec * tension * a -- left
				graphPoints[i * 3 - 1 + offset] = onCurvePoints[center] + vec * tension * (1 - a) -- right
			end
			graphPoints[i * 3 - 2 + offset] = onCurvePoints[i] -- on curve
		end
	elseif currentMode == InterpMode.CUSTOM then
	end
end

-- Serialize the current animation for saving
function buildSaveTable()
	local saveTable = {}
	for i, row in AnimationRow.traverse(rows) do
		saveTable[i] = {}
		saveTable[i]["name"] = row.name
		saveTable[i]["interpMode"] = row.interpolationMode
		saveTable[i]["properties"] = {}
		if row.spline and row.spline.properties then
			for j, point in ipairs(row.spline.properties) do
				saveTable[i]["properties"][j] = Vec2.new(point.x, point.y)
			end
		end
	end
	return saveTable
end

-- Compare two animations
function saveDataEqual(a, b): boolean
	if a == nil or b == nil then
		return a == b
	end
	if #a ~= #b then
		return false
	end
	for i = 1, #a do
		local ra = a[i]
		local rb = b[i]
		if ra.name ~= rb.name or ra.interpMode ~= rb.interpMode then
			return false
		end
		local pa = ra.properties
		local pb = rb.properties
		local na = if pa then #pa else 0
		local nb = if pb then #pb else 0
		if na ~= nb then
			return false
		end
		for j = 1, na do
			if pa[j].x ~= pb[j].x or pa[j].y ~= pb[j].y then
				return false
			end
		end
	end
	return true
end

-- True if the active animation has edits that aren't saved to the config.
function isDirty(): boolean
	if currentIndex <= 0 or not savedAnimations[currentIndex] then
		return animationHasContent()
	end
	return not saveDataEqual(buildSaveTable(), savedAnimations[currentIndex].data)
end

-- True if the active animation has any keyframes
function animationHasContent(): boolean
	for i, row in AnimationRow.traverseLeaves(rows) do
		if row.spline and row.spline.properties and #row.spline.properties > 0 then
			return true
		end
	end
	return false
end

-- Returns a name not already used by another saved animation. skipIndex is the
-- entry allowed to keep its name (e.g. the one being renamed/overwritten).
function uniqueName(name: string, skipIndex: number): string
	local base = name
	if base == "" then
		base = NEW_ANIM_DEFAULT_NAME
	end
	local result = base
	local suffix = 1
	local collides = true
	while collides do
		collides = false
		for i, anim in ipairs(savedAnimations) do
			if i ~= skipIndex and anim.name == result then
				collides = true
				break
			end
		end
		if collides then
			suffix += 1
			result = base .. " " .. tostring(suffix)
		end
	end
	return result
end

-- Mirror savedAnimations into the config and persist.
function writeAnimationsToConfig()
	local out = {}
	for i, anim in ipairs(savedAnimations) do
		out[i] = { name = anim.name, data = anim.data }
	end
	config.savedAnimations = out
	config.savedAnimation = nil
	saveConfig()
end

-- Persist the active animation. New animations are only written once they have
-- content, so empty placeholders never end up in the config.
function saveCurrentAnimation()
	if not animationHasContent() then
		return
	end
	local data = buildSaveTable()
	if currentIndex > 0 and savedAnimations[currentIndex] then
		savedAnimations[currentIndex].name = uniqueName(currentName, currentIndex)
		savedAnimations[currentIndex].data = data
		currentName = savedAnimations[currentIndex].name
	else
		currentName = uniqueName(currentName, 0)
		table.insert(savedAnimations, { name = currentName, data = data })
		currentIndex = #savedAnimations
	end
	writeAnimationsToConfig()
end

-- Unload every replay buffer this animator currently owns.
function unloadAllReplaysInRows()
	if not rows then
		return
	end
	for i, row in AnimationRow.traverse(rows) do
		if row.bIsReplay and row.replay then
			AnimationRow.unloadRowReplay(row)
			row.replay = nil
		end
	end
end

-- Switch the active animation to a new one.
function newAnimation()
	unloadAllReplaysInRows()
	rows = AnimationRow.new()
	currentIndex = 0
	currentName = NEW_ANIM_DEFAULT_NAME
	updateAllSplineLuts()
end

-- Load a saved animation by index.
function selectAnimation(index: number)
	if not savedAnimations[index] then
		return
	end
	currentIndex = index
	currentName = savedAnimations[index].name
	load(savedAnimations[index].data)
	updateAllSplineLuts()
end

-- Remove a saved animation.
function deleteAnimation(index: number)
	if not savedAnimations[index] then
		return
	end
	table.remove(savedAnimations, index)
	writeAnimationsToConfig()
	if index == currentIndex then
		newAnimation()
	elseif index < currentIndex then
		currentIndex -= 1
	end
end

-- Populate savedAnimations from the config, migrating the legacy single
-- animation if present.
function loadSavedAnimations()
	savedAnimations = {}
	if config.savedAnimations ~= nil then
		for i, anim in ipairs(config.savedAnimations) do
			savedAnimations[i] = { name = anim.name, data = anim.data }
		end
	elseif config.savedAnimation ~= nil and #config.savedAnimation > 0 then
		savedAnimations[1] = { name = "Animation 1", data = config.savedAnimation }
	end
end

function load(anim)
	unloadAllReplaysInRows()
	rows = AnimationRow.new()
	if not anim or #anim == 0 then
		return
	end
	-- Entries after the "replays" metarow are replay instances
	local seenReplay = false
	for i, row in ipairs(anim) do
		local targetRow
		if seenReplay then
			targetRow = AnimationRow.addReplay(rows, row.name, snapTimeInterval)
		else
			targetRow = AnimationRow.getProperty(rows, row.name)
		end

		if targetRow and targetRow.spline then
			-- Copy the points so edits don't mutate the saved animation
			local properties = {}
			if row["properties"] then
				for j, point in ipairs(row["properties"]) do
					properties[j] = Vec2.new(point.x, point.y)
				end
			end
			targetRow.spline.properties = properties
			targetRow.interpolationMode = row["interpMode"]
		end

		if row.name == AnimationRow.REPLAYS then
			seenReplay = true
		end
	end
end

function tick(dt)
	WorldDraw.clear()
	if Input.getKeyDown(Input.Key.SpaceBar) then
		if animating then
			animating = false
		else
			play()
		end
	end
	if animating then
		playbackTime += dt
	end

	-- UI
	local scrollAmount = (rangeEndTime - rangeStartTime) * scrollSpeed * dt
	if playbackTime > rangeEndTime and rangeEndTime < timelineEnd then
		rangeStartTime += scrollAmount
		rangeEndTime += scrollAmount
	end
	if playbackTime < rangeStartTime and rangeStartTime > timelineStart then
		rangeStartTime -= scrollAmount
		rangeEndTime -= scrollAmount
	end

	-- Update LUTs for all splines, even ones that aren't visible in the UI
	updateAllSplineLuts()

	for i, row in AnimationRow.traverse(rows) do
		-- apply spline data
		local name = row.name
		if name == nil then
			return
		elseif name == AnimationRow.POSITION_X then
			camera.position = Vec3.new(updateProperty(row, camera.position.x), camera.position.y, camera.position.z)
		elseif name == AnimationRow.POSITION_Y then
			camera.position = Vec3.new(camera.position.x, updateProperty(row, camera.position.y), camera.position.z)
		elseif name == AnimationRow.POSITION_Z then
			camera.position = Vec3.new(camera.position.x, camera.position.y, updateProperty(row, camera.position.z))
		elseif name == AnimationRow.FIELD_OF_VIEW then
			camera.fieldOfView = updateProperty(row, camera.fieldOfView)
		elseif name == AnimationRow.DEPTH_OF_FIELD then
			postProcessSettings.depthOfFieldFocalDistance = updateProperty(row, postProcessSettings.depthOfFieldFocalDistance)
		elseif row.bIsReplay then
			local replay = row.replay
			if replay then
				local keyframes = Spline.getKeyframesFromGraph(row.spline and row.spline.properties)
				-- Hide the replay when outside of keyframe range
				if #keyframes > 0 then
					local clipStart = keyframes[1].x
					local clipEnd = keyframes[#keyframes].x
					local epsilon = snapTimeInterval * 0.5
					replay.visible = playbackTime >= clipStart - epsilon and playbackTime <= clipEnd + epsilon
				else
					replay.visible = false
				end
				replay:setPlaybackTimeSeconds(updateProperty(row, replay:getPlaybackTimeSeconds()))
			end
		end
	end

	local newRotation = evalRotationSquad(playbackTime)
	if newRotation then
		camera.rotation = newRotation
	end

	local freecam = getCameraById("anotheraxiom.freecam")
	if animating or not editing then
		camera:followCamera(nil)
		editing = false
	else
		camera:followCamera(freecam)
	end

	-- Visualize LUT
	if editing and visualizeLut then
		local allPoints = AnimationRow.traverseDownAndCollectPoints(rows, snapTimeInterval)
		if #allPoints > 0 then
			local animStart = allPoints[1].x
			local animEnd = 0
			for i, v in allPoints do
				if v.x > animEnd then
					animEnd = v.x
				end
			end

			local xSpline = AnimationRow.getProperty(rows, AnimationRow.POSITION_X).spline
			local ySpline = AnimationRow.getProperty(rows, AnimationRow.POSITION_Y).spline
			local zSpline = AnimationRow.getProperty(rows, AnimationRow.POSITION_Z).spline
			local lastPoint = Vec3.new(Spline.evalSpline(0, xSpline), Spline.evalSpline(0, ySpline), Spline.evalSpline(0, zSpline))

			local lineLimit = 100
			local timestep = snapTimeInterval * visualSplineLOD
			if (animEnd - animStart) / timestep > lineLimit then
				timestep = (animEnd - animStart) / lineLimit
			end

			for t = animStart, animEnd, timestep do
				local vec = Vec3.new(Spline.evalSpline(t, xSpline), Spline.evalSpline(t, ySpline), Spline.evalSpline(t, zSpline))

				if freecam and vec:distance(freecam.position) < 20 then
					continue
				end

				WorldDraw.drawLine(lastPoint, vec, 0.8, 0, 0, 10, 0)
				lastPoint = vec

				if showDirectionLines then
					local q = evalRotationSquad(t)
					if q then
						local v = q:rotateVector(Vec3.forwardVector)
						WorldDraw.drawLine(vec, vec + v * 50, 1, 1, 1, 3, 0)
					end
				end
			end

			for i, point in allPoints do
				local t = point.x
				local vec = Vec3.new(Spline.evalSpline(t, xSpline), Spline.evalSpline(t, ySpline), Spline.evalSpline(t, zSpline))
				WorldDraw.drawPoint(vec, 1, 0, 0, 10, 0)
			end
			-- point to represent camera
			WorldDraw.drawPoint(camera.position, 1, 1, 1, 20, 0)
		end
	end
end

function updateProperty(row: AnimationRow, currentValue: number): number
	if not row or not row.spline then
		return currentValue
	end

	-- No keyframes for this property, return existing value
	if #Spline.getKeyframesFromGraph(row.spline.properties) == 0 then
		return currentValue
	end
	local newValue = Spline.evalSpline(playbackTime, row.spline)
	if newValue ~= currentValue and not animating then
		row.spline.lut = Spline.updateSplineLut(row.spline)
	end
	return newValue
end

function evalRotationSquad(playbackTime: number): Quat?
	local rotationDropdown = AnimationRow.getProperty(rows, AnimationRow.ROTATION)
	local pitch = AnimationRow.getProperty(rows, AnimationRow.PITCH)
	local yaw = AnimationRow.getProperty(rows, AnimationRow.YAW)
	local roll = AnimationRow.getProperty(rows, AnimationRow.ROLL)

	if not rotationDropdown or not pitch or not yaw or not roll then
		return nil
	end

	local rotationKeyframes = AnimationRow.traverseDownAndCollectPoints(rotationDropdown, snapTimeInterval)
	-- evaluate rotation at playbackTime
	local quats = {}

	local pitchKeyframes = {}
	local yawKeyframes = {}
	local rollKeyframes = {}
	if pitch.spline and pitch.spline.properties then
		pitchKeyframes = Spline.getKeyframesFromGraph(pitch.spline.properties)
	end
	if yaw.spline and yaw.spline.properties then
		yawKeyframes = Spline.getKeyframesFromGraph(yaw.spline.properties)
	end
	if roll.spline and roll.spline.properties then
		rollKeyframes = Spline.getKeyframesFromGraph(roll.spline.properties)
	end

	local t = 0

	for i, kf in rotationKeyframes do
		local pitchKf = Utils.pointAtX(pitchKeyframes, kf.x, snapTimeInterval)
		local yawKf = Utils.pointAtX(yawKeyframes, kf.x, snapTimeInterval)
		local rollKf = Utils.pointAtX(rollKeyframes, kf.x, snapTimeInterval)
		local rollValue = if rollKf ~= -1 then rollKeyframes[rollKf].y elseif roll.spline then Spline.evalSpline(kf.x, roll.spline) else 0
		local pitchValue = if pitchKf ~= -1 then pitchKeyframes[pitchKf].y elseif pitch.spline then Spline.evalSpline(kf.x, pitch.spline) else 0
		local yawValue = if yawKf ~= -1 then yawKeyframes[yawKf].y elseif yaw.spline then Spline.evalSpline(kf.x, yaw.spline) else 0
		local resultQuat = Quat.fromEuler(rollValue, pitchValue, yawValue)
		quats[i] = resultQuat

		if playbackTime > kf.x then
			if i >= #rotationKeyframes then
				t = i - 1
			else
				t = (playbackTime - kf.x) / (rotationKeyframes[i + 1].x - kf.x) + i - 1
			end
		end
	end

	return interpQuatList(t, quats, rotationDropdown.interpolationMode == InterpMode.LINEAR)
end

function play()
	animating = true
	for i, row in AnimationRow.traverseLeaves(rows) do
		if row.spline then
			row.spline.lut = Spline.updateSplineLut(row.spline)
		end
	end
end

loadSavedAnimations()
-- Default to a fresh animation; the user picks a saved one from the dropdown.
newAnimation()
