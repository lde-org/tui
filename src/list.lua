const ansi = require("ansi")
const Live = require("tui.live")

--- Lines to move through with the arrow keys.
---@class tui.ListOptions
---@field terminal tui.Terminal
---@field count fun(): integer
---@field line fun(index: integer, isSelected: boolean): string
---@field header string?
---@field footer string? # What the keys do.
---@field height integer? # Lines at once. Default: 10.
---@field selected integer?
---@field onEnter (fun(index: integer): boolean?)? # Return true to go on instead of closing with this line.

---@param options tui.ListOptions
---@return integer? index # Nothing if it was left with Escape, q or Ctrl+C.
local function list(options)
	const terminal = options.terminal
	const live = Live.new(terminal, true)
	const height = options.height or 10
	const marker = terminal:isUnicode() and "❯" or ">"
	local selected, offset = options.selected or 1, 0

	local function draw()
		const count = options.count()
		selected = math.max(1, math.min(count, selected))
		if selected > offset + height then offset = selected - height end
		if selected <= offset then offset = selected - 1 end

		const lines = {} ---@type string[]
		if options.header then lines[1] = options.header end
		const last = math.min(count, offset + height)
		for index = offset + 1, last do
			const isSelected = index == selected
			lines[#lines + 1] = (isSelected and ansi.colorize("cyan", marker) .. " " or "  ") .. options.line(index, isSelected)
		end
		const facts = {} ---@type string[]
		if count > height then facts[1] = ("%d-%d of %d"):format(offset + 1, last, count) end
		facts[#facts + 1] = options.footer
		if #facts > 0 then lines[#lines + 1] = ansi.colorize("gray", "  " .. table.concat(facts, "  ")) end
		live:draw(lines)
	end

	---@param key string?
	---@return "close"|"choose"|nil
	local function handle(key)
		const count = options.count()
		if key == nil or key == "escape" or key == "q" or key == "ctrl+c" or key == "ctrl+d" then return "close" end
		if key == "enter" then
			return not (options.onEnter and options.onEnter(selected)) and "choose" or nil
		elseif key == "up" or key == "k" then
			selected = selected > 1 and selected - 1 or count
		elseif key == "down" or key == "j" then
			selected = selected < count and selected + 1 or 1
		elseif key == "pageup" then
			selected = selected - height
		elseif key == "pagedown" then
			selected = selected + height
		elseif key == "home" then
			selected = 1
		elseif key == "end" then
			selected = count
		else
			const number = key:match("^[1-9]$") and tonumber(key)
			if number and number <= math.min(count, height) then selected = offset + number end
		end
	end

	return terminal:withKeys(function()
		const ok, result = pcall(function()
			while true do
				draw()
				const action = handle(terminal:readKey())
				if action == "close" then return nil end
				if action == "choose" then return selected end
			end
		end)
		live:clear()
		if not ok then error(result, 0) end
		return result
	end)
end

return list
