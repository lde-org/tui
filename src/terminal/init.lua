const keys = require("tui.keys")
const system = jit.os == "Windows" and require("tui.terminal.windows") or require("tui.terminal.posix")

--- An output of this process, and the keyboard.
---@class tui.Terminal
---@field private file file*
---@field private descriptor 1|2
local Terminal = {}
Terminal.__index = Terminal

--- For the streams a program has: prompts belong to stdout, progress to stderr, so that the output of the
--- program can be piped while it shows how far it is.
---@param stream "stdout"|"stderr"
---@return tui.Terminal
function Terminal.new(stream)
	return setmetatable({
		file = stream == "stderr" and io.stderr or io.stdout,
		descriptor = stream == "stderr" and 2 or 1,
	}, Terminal)
end

---@param text string
function Terminal:write(text)
	self.file:write(text)
	self.file:flush()
end

--- Whether what is written ends up on a screen.
---@return boolean
function Terminal:isOutput()
	return system.isTerminal(self.descriptor)
end

--- Whether somebody can answer: input and output are both a terminal.
---@return boolean
function Terminal:isInteractive()
	return system.isTerminal(0) and self:isOutput()
end

--- The width now: people change it while a program runs.
---@return integer
function Terminal:columns()
	const columns = system.columns(self.descriptor)
	return columns and columns >= 20 and columns or 80
end

--- Seconds, from any point in time. It does not jump when the clock is set.
---@return number
function Terminal:now()
	return system.now()
end

--- Whether to draw with characters beyond ASCII.
---@return boolean
function Terminal:isUnicode()
	const term = os.getenv("TERM")
	if term == "dumb" or term == "linux" then return false end
	const locale = os.getenv("LC_ALL") or os.getenv("LC_CTYPE") or os.getenv("LANG") or ""
	-- Without one, as in containers, the terminal at the other end still knows Unicode.
	return locale == "" or locale == "C" or locale == "POSIX" or locale:lower():find("utf%-?8") ~= nil
end

--- Runs a function while keys arrive one by one, unseen, Ctrl+C included. Afterwards the terminal is as it
--- was, also after an error.
---@generic T
---@param run fun(): T
---@return T
function Terminal:withKeys(run)
	const restore = system.enterRaw()
	const ok, result = pcall(run)
	restore()
	if not ok then error(result, 0) end
	return result
end

--- Waits for a key. See `tui.keys` for their names.
---@return string? key # Nothing when the input ended.
function Terminal:readKey()
	return keys.read(system.readByte, system.hasInput)
end

return Terminal
