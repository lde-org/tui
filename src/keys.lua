--- Turns the bytes a terminal sends into keys.
---
--- A key with a character is that character: "a", "é", " ". The others have a name: "enter", "tab",
--- "backspace", "delete", "escape", "up", "down", "left", "right", "home", "end", "pageup", "pagedown", and
--- "ctrl+a" to "ctrl+z".
const keys = {}

--- How long the rest of a sequence may take. Escape alone and an arrow begin with the same byte.
const SEQUENCE_MILLISECONDS = 50

---@type table<string, string>
const SEQUENCES = {
	["A"] = "up", ["B"] = "down", ["C"] = "right", ["D"] = "left", ["H"] = "home", ["F"] = "end",
	["1~"] = "home", ["7~"] = "home", ["4~"] = "end", ["8~"] = "end",
	["3~"] = "delete", ["5~"] = "pageup", ["6~"] = "pagedown",
}

---@type table<integer, string>
const CONTROLS = { [8] = "backspace", [9] = "tab", [10] = "enter", [13] = "enter", [127] = "backspace" }

---@param readByte fun(): integer?
---@param hasInput fun(milliseconds: integer): boolean
---@return string? key
local function readSequence(readByte, hasInput)
	if not hasInput(SEQUENCE_MILLISECONDS) then return "escape" end
	local kind = readByte()
	-- "[" and "O" begin one. Alt and a character arrive as escape and the character: the character is enough.
	if kind ~= 0x5B and kind ~= 0x4F then return kind and keys.read(function()
		const byte = kind
		kind = nil
		return byte or readByte()
	end, hasInput) end
	const parts = {} ---@type string[]
	while true do
		const byte = readByte()
		if not byte then return nil end
		parts[#parts + 1] = string.char(byte)
		if byte >= 0x40 and byte <= 0x7E then break end
	end
	-- "1;5C" is an arrow with Ctrl.
	const sequence = table.concat(parts)
	return SEQUENCES[sequence] or SEQUENCES[sequence:sub(-1)] or "unknown"
end

---@param readByte fun(): integer?
---@param hasInput fun(milliseconds: integer): boolean
---@return string? key # Nothing when the input ended.
function keys.read(readByte, hasInput)
	const byte = readByte()
	if not byte then return nil end
	if byte == 27 then return readSequence(readByte, hasInput) end
	if CONTROLS[byte] then return CONTROLS[byte] end
	if byte < 27 then return "ctrl+" .. string.char(byte + 96) end
	if byte < 32 then return "unknown" end
	if byte < 0xC0 then return string.char(byte) end

	const parts = { string.char(byte) }
	for _ = 1, byte < 0xE0 and 1 or byte < 0xF0 and 2 or 3 do
		const following = readByte()
		if not following then return nil end
		parts[#parts + 1] = string.char(following)
	end
	return table.concat(parts)
end

return keys
