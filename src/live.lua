const ansi = require("ansi")

--- Lines at the bottom of the output which change while a program runs. Everything else is printed above
--- them. On an output which is no screen nothing is drawn.
---@class tui.Live
---@field private terminal tui.Terminal
---@field private isScreen boolean
---@field private height integer # Lines on the screen now.
---@field private isCursorHidden boolean
local Live = {}
Live.__index = Live

---@param terminal tui.Terminal
---@param isCursorHidden boolean? # Only while keys are read: a program which is stopped with Ctrl+C would leave the terminal without a cursor.
function Live.new(terminal, isCursorHidden)
	return setmetatable({
		terminal = terminal, isScreen = terminal:isOutput(), height = 0, isCursorHidden = isCursorHidden or false,
	}, Live)
end

--- From the last line of the drawing, where the cursor is, to the start of the first one.
---@private
function Live:toStart()
	return self.height > 1 and "\r\27[" .. self.height - 1 .. "A" or "\r"
end

--- Draws these lines in place of those before. Lines which are too long are cut: a wrapped one would
--- leave a part behind.
---@param lines string[]
function Live:draw(lines)
	if not self.isScreen then return end
	if #lines == 0 then return self:clear() end
	const width = self.terminal:columns() - 1
	const out = { self.isCursorHidden and self.height == 0 and "\27[?25l" or "", self:toStart() }
	for index, line in ipairs(lines) do
		-- The rest of the line is erased after the text and not before, so that nothing flickers.
		out[#out + 1] = ansi.cut(line, width) .. "\27[K" .. (index < #lines and "\n" or "")
	end
	if #lines < self.height then out[#out + 1] = "\27[J" end
	self.height = #lines
	self.terminal:write(table.concat(out))
end

--- Takes the lines away.
function Live:clear()
	if self.height == 0 then return end
	self.terminal:write(self:toStart() .. "\27[J" .. (self.isCursorHidden and "\27[?25h" or ""))
	self.height = 0
end

return Live
