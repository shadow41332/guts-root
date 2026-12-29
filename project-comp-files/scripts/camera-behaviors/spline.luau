--[[
Spline library
]]

local Utils = require("utils")

local lutPointsPerCurve = 20

export type propertySpline = {
	properties: { Vec2 }?,
	lut: { Vec2 }?,
}

local Spline = {}

function Spline.copy(spline: propertySpline): propertySpline
	local splineCopy = { properties = {}, lut = nil }

	if not spline or not spline.properties then
		return splineCopy
	end
	for i = 1, #spline.properties do
		splineCopy.properties[i] = Vec2.new(spline.properties[i].x, spline.properties[i].y)
	end
	return splineCopy
end

function Spline.dragPoints(points: { Vec2 }, dragDelta: number, childSpline: propertySpline, snapTimeInterval: number): propertySpline
	local returnSpline = Spline.copy(childSpline)
	for _, point in points do
		local kfIndex = Spline.keyframeAtTime(returnSpline, point.x, snapTimeInterval)
		if kfIndex ~= -1 and returnSpline and returnSpline.properties and childSpline and childSpline.properties then
			returnSpline.properties[kfIndex * 3 - 1].x = childSpline.properties[kfIndex * 3 - 1].x + dragDelta
		end
	end
	return returnSpline
end

function Spline.keyframeAtTime(spline: propertySpline, time: number, snapTimeInterval: number): number
	if not spline or not spline.properties then
		return -1
	end
	local onCurvePoints = Spline.getKeyframesFromGraph(spline.properties)
	if #onCurvePoints < 1 then
		return -1
	end
	for i, point in onCurvePoints do
		if math.abs(point.x - time) < snapTimeInterval / 2 then
			return i
		end
	end
	return -1
end

function Spline.getKeyframesFromGraph(points: { Vec2 }?): { Vec2 }
	if points == nil then
		return {}
	end

	local smallerList = {}
	for i = 2, #points, 3 do
		table.insert(smallerList, points[i])
	end
	return smallerList
end

-- Use a lookup table to efficiently approximate a spline's value at a given time (x)
function Spline.evalSpline(time: number, spline: propertySpline): number
	if not spline then
		return 0
	end
	if not spline.lut or #spline.lut == 0 then
		spline.lut = Spline.updateSplineLut(spline)
	end
	if not spline.lut or #spline.lut == 0 then
		return 0
	end
	if spline.lut[1].x >= time then
		return spline.lut[1].y
	end
	if spline.lut[#spline.lut].x <= time then
		return spline.lut[#spline.lut].y
	end

	-- linear search
	for i = 1, #spline.lut - 1, 1 do
		-- Check if our time is between the two adjacent points
		if spline.lut[i].x <= time and spline.lut[i + 1].x > time then
			local alpha = (time - spline.lut[i].x) / (spline.lut[i + 1].x - spline.lut[i].x)
			local interpValue = Utils.lerp(spline.lut[i].y, spline.lut[i + 1].y, alpha)
			return interpValue
		end
	end
	return 0
end

function sortByX(arr: { Vec2 }): { Vec2 }
	local copy = {}
	for i = 1, #arr do
		copy[i] = Vec2.new(arr[i].x, arr[i].y)
	end

	for i = 2, #copy do
		local key = copy[i]
		local j = i - 1

		while j > 0 and copy[j].x > key.x do
			copy[j + 1] = copy[j]
			j = j - 1
		end
		copy[j + 1] = key
	end
	return copy
end

function Spline.updateSplineLut(spline: propertySpline): { Vec2 }
	if not spline then
		return {}
	end
	if not spline.properties then
		spline.properties = {}
	end
	if not spline.properties then
		return {}
	end
	local lutPoints = {}
	local sortedProperties = sortByX(spline.properties)
	if #sortedProperties == 0 then
		return {}
	end
	if #sortedProperties <= 3 then
		table.insert(lutPoints, Vec2.new(sortedProperties[1].x, sortedProperties[1].y))
	end
	-- Loop through each curve
	for i = 2, #sortedProperties - 4, 3 do
		local p1 = sortedProperties[i]
		local p2 = sortedProperties[i + 1]
		local p3 = sortedProperties[i + 2]
		local p4 = sortedProperties[i + 3]

		for j = 1, lutPointsPerCurve do
			local t = j / lutPointsPerCurve
			local point =
				Vec2.lerp(Vec2.lerp(Vec2.lerp(p1, p2, t), Vec2.lerp(p2, p3, t), t), Vec2.lerp(Vec2.lerp(p2, p3, t), Vec2.lerp(p3, p4, t), t), t)
			table.insert(lutPoints, point)
		end
	end
	return lutPoints
end

function Spline.writePoint(spline: propertySpline, time: number, newValue: number, snapTimeInterval: number)
	-- Overwrite value if the point already exists and adjust control points as necessary
	if not newValue or not spline or not time then
		return
	end
	if not spline.properties then
		spline.properties = {}
	end
	if not spline.properties then
		return
	end

	time = Utils.alignTo(time, snapTimeInterval)
	local i = Spline.keyframeAtTime(spline, time, snapTimeInterval)
	if i ~= -1 then
		-- there was another keyframe at this location already, so it should be overwritten
		local onCurveIndex = 3 * i - 1
		local deltaY = newValue - spline.properties[onCurveIndex].y
		spline.properties[onCurveIndex] = Vec2.new(spline.properties[onCurveIndex].x, spline.properties[onCurveIndex].y + deltaY)
		if onCurveIndex > 1 then
			spline.properties[onCurveIndex - 1] = Vec2.new(spline.properties[onCurveIndex - 1].x, spline.properties[onCurveIndex - 1].y + deltaY)
		end
		if onCurveIndex < #spline.properties then
			spline.properties[onCurveIndex + 1] = Vec2.new(spline.properties[onCurveIndex + 1].x, spline.properties[onCurveIndex + 1].y + deltaY)
		end
		spline.properties = Utils.sortByXBezier(spline.properties)
		return
	end
	-- Add new point if it doesn't already exist
	table.insert(spline.properties, Vec2.new(time, newValue))
	table.insert(spline.properties, Vec2.new(time, newValue))
	table.insert(spline.properties, Vec2.new(time, newValue))
	spline.properties = Utils.sortByXBezier(spline.properties)
	spline.lut = Spline.updateSplineLut(spline)
end

function Spline.removePoint(spline: propertySpline, index: number)
	if not spline or not spline.properties then
		return
	end
	local adjustedIndex = 3 * index - 2
	table.remove(spline.properties, adjustedIndex)
	if adjustedIndex <= #spline.properties then
		table.remove(spline.properties, adjustedIndex)
	end
	if adjustedIndex >= 1 then
		table.remove(spline.properties, adjustedIndex)
	end
	spline.lut = Spline.updateSplineLut(spline)
end

function Spline.removePointAtTime(spline: propertySpline, time: number, snapTimeInterval: number)
	local pointAtT = Spline.keyframeAtTime(spline, time, snapTimeInterval)
	if pointAtT ~= -1 then
		Spline.removePoint(spline, pointAtT)
	end
end

return table.freeze(Spline)
