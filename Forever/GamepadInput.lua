local _, wt = ...
local Forever = wt.Forever
local GamepadInput = {}
GamepadInput.__index = GamepadInput

local DEADZONE, FIRST_REPEAT = 0.3, 0.3
local PAGE_REPEAT, LIST_REPEAT = 0.25, 0.12

function Forever.createGamepadInput(frame, move)
    return setmetatable({frame = frame, move = move, captured = false}, GamepadInput)
end

function GamepadInput:SetCapture(on)
    if self.captured == on or InCombatLockdown() then return end
    self.frame:EnableGamePadButton(on)
    self.frame:EnableGamePadStick(on)
    self.captured = on
end

function GamepadInput:ObserveDevice()
    local observer = CreateFrame("Frame", nil, UIParent)
    local function updateDevice()
        local mapped = C_GamePad and C_GamePad.GetDeviceMappedState and C_GamePad.GetDeviceMappedState()
        self.connected, self.buttonKeys, self.wasAtEdge = mapped ~= nil, {}, false
        if mapped then
            for index = 0, mapped.buttonCount - 1 do
                local key = C_GamePad.ButtonIndexToBinding(index)
                if key then self.buttonKeys[#self.buttonKeys + 1] = key end
            end
        end
    end
    for _, event in ipairs({"GAME_PAD_CONNECTED", "GAME_PAD_DISCONNECTED", "GAME_PAD_CONFIGS_CHANGED", "GAME_PAD_ACTIVE_CHANGED"}) do
        observer:RegisterEvent(event)
    end
    observer:SetScript("OnEvent", updateDevice)
    updateDevice()
    return observer
end

function GamepadInput:PressedAtEdge(button, atEdge)
    local down = self.connected and IsKeyDown(button) == true
    -- the press that reaches the edge shouldn't also open the overlay
    local pressed = down and not self.wasDown and self.wasAtEdge and atEdge and button == self.previousButton
    self.wasDown, self.wasAtEdge, self.previousButton = down, atEdge, button
    return pressed
end

function GamepadInput:AllReleased()
    for _, key in ipairs(self.buttonKeys) do
        if IsKeyDown(key) then return false end
    end
    return true
end

local function setDirection(self, direction, interval, paused)
    self.interval = interval
    if direction == self.direction then return end
    self.direction, self.delay = direction, FIRST_REPEAT
    if direction and not paused then self.move(direction) end
end

function GamepadInput:Navigate(x, y, horizontalPages)
    local strength = math.max(math.abs(x), math.abs(y))
    if strength < DEADZONE then self.direction = nil; return end
    local horizontal = math.abs(x) > math.abs(y)
    local direction = horizontal and (x > 0 and "PADDRIGHT" or "PADDLEFT") or (y > 0 and "PADDUP" or "PADDDOWN")
    local interval = horizontal and horizontalPages and PAGE_REPEAT
        or 0.15 - math.min(1, (strength - DEADZONE) / (1 - DEADZONE)) * 0.1
    setDirection(self, direction, interval)
end

function GamepadInput:Scroll(x, y, paused)
    local step = math.abs(y) >= DEADZONE and math.abs(y) > math.abs(x) and (y > 0 and -1 or 1) or nil
    setDirection(self, step, LIST_REPEAT, paused)
end

function GamepadInput:StopRepeat()
    self.direction = nil
end

function GamepadInput:Repeat(elapsed)
    if not self.direction then return end
    self.delay = self.delay - elapsed
    if self.delay <= 0 then
        self.move(self.direction)
        self.delay = self.interval
    end
end
