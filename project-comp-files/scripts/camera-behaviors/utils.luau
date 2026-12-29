local Utils = {}

function Utils.roundUp(x: number, increment: number): number
	return math.floor((x / increment) + 0.5) * increment
end

function Utils.alignTo(x: number, alignment: number): number
	if alignment == 0 then
		return x
	end
	return math.round(x / alignment) * alignment
end

function Utils.mergeAlignDuplicateX(points: { Vec2 }, snapTimeInterval: number): { Vec2 }
	local seenX = {}
	local mergedTable = {}
	for i, p in points do
		local alignedX = Utils.alignTo(p.x, snapTimeInterval)
		if not seenX[alignedX] then
			table.insert(mergedTable, Vec2.new(alignedX, p.y))
			seenX[alignedX] = true
		end
	end
	return mergedTable
end

function Utils.clampPointsX(points: { Vec2 }, minX: number, maxX: number): { Vec2 }
	local clamped = {}
	for i, p in points do
		clamped[i] = Vec2.new(math.clamp(p.x, minX, maxX), p.y)
	end
	return clamped
end

function Utils.pointAtX(points: { Vec2 }, xVal: number, snapTimeInterval: number): number
	if #points < 1 then
		return -1
	end
	for i, point in points do
		if math.abs(point.x - xVal) < snapTimeInterval / 2 then
			return i
		end
	end
	return -1
end

function Utils.sortByXBezier(arr: { Vec2 }): { Vec2 } -- Sorts control points with adjacent points following.
	local points = {}
	if #arr <= 0 then
		return points
	end
	local triplets = {}
	for i = 1, #arr, 3 do
		if #arr - i >= 2 then
			table.insert(triplets, { arr[i], arr[i + 1], arr[i + 2] })
		end
	end
	table.sort(triplets, function(a, b)
		return a[2].x < b[2].x
	end)

	for _, triplet in triplets do
		for _, p in triplet do
			table.insert(points, Vec2.new(p.x, p.y))
		end
	end
	return points
end

function Utils.ignoreFirstPoint(points: { Vec2 }): { Vec2 }
	if #points <= 0 then
		return {}
	end
	local smallerList = {}
	for i = 2, #points do
		table.insert(smallerList, points[i])
	end
	return smallerList
end

function Utils.prependFirstPoint(points: { Vec2 }): { Vec2 }
	if #points <= 0 then
		return {}
	end
	local largerList = { Vec2.zeroVector }
	--table.insert(largerList, otherList[1])
	for i = 1, #points do
		table.insert(largerList, points[i])
	end
	return largerList
end

function Utils.lerp(l: number, r: number, t: number): number
	return l + t * (r - l)
end

return Utils
