--- Parts of a program in a terminal. Each is a module of its own, loaded when it is used first.
---
--- They draw on a `tui.Terminal`. Another table with the same functions does as well, which is how the
--- tests see what is drawn.
const tui = {}

-- Never executed: gives the language server the types of the fields below.
if false then
	tui.edit = require("tui.edit")
	tui.format = require("tui.format")
	tui.list = require("tui.list")
	tui.Live = require("tui.live")
	tui.Progress = require("tui.progress")
	tui.prompt = require("tui.prompt")
	tui.Terminal = require("tui.terminal")
end

const MODULES = {
	edit = "tui.edit",
	format = "tui.format",
	list = "tui.list",
	Live = "tui.live",
	Progress = "tui.progress",
	prompt = "tui.prompt",
	Terminal = "tui.terminal",
}

return setmetatable(tui, {
	---@param self table<string, any>
	---@param name string
	__index = function(self, name)
		const moduleName = MODULES[name]
		if not moduleName then return nil end
		const loaded = require(moduleName)
		rawset(self, name, loaded)
		return loaded
	end,
})
