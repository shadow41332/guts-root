function squadTangents(prevQuat: Quat, currentQuat: Quat, nextQuat: Quat): Quat
	local invCurrent = currentQuat:inverse()
	local log1 = quatLog(invCurrent * prevQuat)
	local log2 = quatLog(invCurrent * nextQuat)

	local frac = (log1 + log2) / -4
	return currentQuat * quatExp(frac)
end

function pow(q: Quat, x: number): Quat
	return quatExp(quatLog(q) * x)
end

-- The built in slerp goes the shortest path, which isn't what we want
function slerp(one: Quat, two: Quat, t: number): Quat
	return pow(two * one:inverse(), t) * one
end

function squad(t: number, q1: Quat, tangent1: Quat, tangent2: Quat, q2: Quat): Quat
	return slerp(slerp(q1, q2, t), slerp(tangent1, tangent2, t), 2 * t * (1 - t))
end

function quatLog(q: Quat): Quat
	local halfAngle = math.acos(math.clamp(q.w, -1, 1))
	if math.abs(halfAngle) < 0.0001 then
		return Quat.new(0, 0, 0, 0)
	end
	local uhat = Vec3.new(q.x, q.y, q.z) / math.sin(halfAngle)
	local logResult = uhat * halfAngle
	return Quat.new(logResult.x, logResult.y, logResult.z, 0)
end

function quatExp(q: Quat): Quat
	local v = Vec3.new(q.x, q.y, q.z)
	local length = v:length()
	if length < 0.0000001 then
		return Quat.new(0, 0, 0, 1)
	end

	local u = v / length * math.sin(length)

	local q_exp = Quat.new(u.x, u.y, u.z, math.cos(length))

	if q_exp.w == 0 then
		return q_exp
	end

	return q_exp * math.exp(q.w)
end

function quaternionDot(q1: Quat, q2: Quat): number
	return q1.x * q2.x + q1.y * q2.y + q1.z * q2.z + q1.w * q2.w
end

function canonicalized(quats: { Quat }): { Quat }
	local curr = Quat.identity
	local res = {}
	for i, quat in quats do
		local q = if quaternionDot(curr, quat) > 0 then quat else -quat
		table.insert(res, q)
		curr = q
	end
	return res
end

function tangentForIndex(quats: { Quat }, i: number)
	local q = quats[i]
	local qPrev = if i > 1 then quats[i - 1] else quats[1]
	local qNext = if i < #quats then quats[i + 1] else quats[#quats]

	return squadTangents(qPrev, q, qNext)
end

function squadSpline(quats: { Quat }, t: number): Quat
	quats = canonicalized(quats)
	if t <= 0 then
		return quats[1]
	end
	if t >= #quats - 1 then
		return quats[#quats]
	end

	local i = math.floor(t) + 1
	t = t - math.floor(t)

	return squad(t, quats[i], tangentForIndex(quats, i), tangentForIndex(quats, i + 1), quats[i + 1])
end

function linearSpline(quats: { Quat }, t: number): Quat
	quats = canonicalized(quats)
	if t <= 0 then
		return quats[1]
	end
	if t >= #quats - 1 then
		return quats[#quats]
	end

	local i = math.floor(t) + 1
	t = t - math.floor(t)

	return slerp(quats[i], quats[i + 1], t)
end

function interpQuatList(t: number, quats: { Quat }, useLinearInterpolation: boolean): Quat
	if useLinearInterpolation then
		return linearSpline(quats, t)
	end
	return squadSpline(quats, t)
end

return interpQuatList
