-- You can define external references to objects using
-- local Name: ComponentType

local TrapButton: PushButton
local TestingToggleable: ToggleableComponent
local TestBool:boolean = false
local TestInt:number = 0
local TestFloat:number = 0.0
local TestString:string = ""

function BeginPlay()
	-- Here you can call methods on objects or setup listeners
	-- GatlingGun.

	print("BeginPlay")
	print(TestingToggleable)
	print(TrapButton)
	TrapButton.onPushButtonTriggeredLocally.Listen(function()
		print("TrapButton pushed")
	end)
end
