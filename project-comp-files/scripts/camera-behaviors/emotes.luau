--!strict

local Emotes = {}

-- Index in this list is the emote index passed to camera:setEmote(). The label is a representative
-- frame of the ascii animation the spectator model shows.
local emotes = {
	{ name = "None", label = "None" },
	{ name = "Affirmative", label = "+" },
	{ name = "Negative", label = "-" },
	{ name = "Left (spectator's left)", label = "->" },
	{ name = "Right (spectator's right)", label = "<-" },
	{ name = "Up", label = "^" },
	{ name = "Down", label = "v" },
	{ name = "Wave", label = "o_o." },
	{ name = "XX", label = "x_x" },
	{ name = "Wink", label = "^_-" },
	{ name = "Suspicious", label = "<_<" },
}

function Emotes.onGui()
	if not Gui.collapsingHeader("Emotes") then
		return
	end

	local currentEmote = camera:getEmote()

	for i, emote in emotes do
		local label = emote.label .. "##" .. emote.name

		if currentEmote + 1 == i then
			Gui.beginDisabled()
			Gui.button(label)
			Gui.endDisabled()
		elseif Gui.button(label) then
			camera:setEmote(i - 1)
		end
		Gui.setItemTooltip(emote.name)
		Gui.sameLine()
	end
	Gui.sameLine()
	Gui.text("Current: " .. (currentEmote > 0 and emotes[currentEmote + 1].name or "none"))
end

return Emotes
