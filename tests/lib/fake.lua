--- A terminal which keeps what is drawn, and is typed on by the test.
const ansi = require("ansi")

---@class tests.Fake: tui.Terminal
---@field rows string[] # What a person would see, without styles.
---@field keys string[]
---@field time number
---@field width integer
---@field isRaw boolean
---@field isCursorHidden boolean
---@field isScreen boolean
---@field row integer
---@field column integer
const Fake = {}
Fake.__index = Fake

---@param keys string[]?
---@return tests.Fake
function Fake.new(keys)
	return setmetatable({
		rows = { "" }, row = 1, column = 0, keys = keys or {}, time = 0, width = 80, isRaw = false, isScreen = true,
		isCursorHidden = false,
	}, Fake)
end

const CHARACTER = "^[%z\1-\127\192-\255][\128-\191]*"

---@param text string?
---@return string[]
local function characters(text)
	if not text then return {} end
	const out = {} ---@type string[]
	for character in text:gmatch("[%z\1-\127\192-\255][\128-\191]*") do out[#out + 1] = character end
	return out
end

---@param text string
function Fake:write(text)
	local at = 1 ---@type integer
	while at <= #text do
		const from, to, count, command = text:find("^\27%[%??(%d*)[%d;]*(%a)", at)
		if from then
			const number = tonumber(count) or 1
			if command == "A" then
				self.row = math.max(1, self.row - number)
			elseif command == "D" then
				self.column = math.max(0, self.column - number)
			elseif command == "K" then
				self.rows[self.row] = table.concat(characters(self.rows[self.row]), "", 1, math.min(self.column, #characters(self.rows[self.row])))
			elseif command == "J" then
				self.rows[self.row] = table.concat(characters(self.rows[self.row]), "", 1, math.min(self.column, #characters(self.rows[self.row])))
				for index = #self.rows, self.row + 1, -1 do self.rows[index] = nil end
			elseif command == "l" then
				self.isCursorHidden = true
			elseif command == "h" then
				self.isCursorHidden = false
			end
			at = to + 1
		else
			const character = assert(text:match(CHARACTER, at)) ---@type string
			if character == "\n" then
				self.row = self.row + 1
				self.rows[self.row] = self.rows[self.row] or ""
				self.column = 0
			elseif character == "\r" then
				self.column = 0
			else
				assert(self.column < self.width, "a line was wider than the terminal")
				const line = characters(self.rows[self.row])
				while #line < self.column do line[#line + 1] = " " end
				line[self.column + 1] = character
				self.rows[self.row] = table.concat(line)
				self.column = self.column + 1
			end
			at = at + #character
		end
	end
end

function Fake:screen() return table.concat(self.rows, "\n") end
function Fake:isOutput() return self.isScreen end
function Fake:isInteractive() return self.isScreen end
function Fake:columns() return self.width end
function Fake:now() return self.time end
function Fake:isUnicode() return true end
function Fake:readKey()
	assert(self.isRaw, "keys are only read one by one in raw mode")
	return table.remove(self.keys, 1)
end
---@generic T
---@param run fun(): T
---@return T
function Fake:withKeys(run)
	self.isRaw = true
	const ok, result = pcall(run)
	self.isRaw = false
	if not ok then error(result, 0) end
	return result
end

ansi.isColored = false
return Fake
