const ansi = require("ansi")

--- One line of text which is typed, with the keys people know from a shell.
---@class tui.EditOptions
---@field terminal tui.Terminal
---@field prompt string
---@field history string[]? # Older lines, for the arrow keys. The new line is added.
---@field highlight (fun(line: string): string)?
---@field complete (fun(line: string): string?)? # What may follow the line. Tab takes it.

const CHARACTER = "[%z\1-\127\192-\255][\128-\191]*"

---@param text string
local function split(text)
	const characters = {} ---@type string[]
	for character in text:gmatch(CHARACTER) do characters[#characters + 1] = character end
	return characters
end

---@class tui.Editor
---@field characters string[]
---@field at integer # Characters before the cursor.
---@field history string[]
---@field entry integer # Of the history. One after the last is the new line.
---@field typed string # The new line, while an older one is shown.
const Editor = {}
Editor.__index = Editor

function Editor:text()
	return table.concat(self.characters)
end

---@param text string
function Editor:set(text)
	self.characters = split(text)
	self.at = #self.characters
end

---@param text string
function Editor:insert(text)
	for _, character in ipairs(split(text)) do
		self.at = self.at + 1
		table.insert(self.characters, self.at, character)
	end
end

---@param at integer
function Editor:moveTo(at)
	self.at = math.max(0, math.min(#self.characters, at))
end

--- Takes out the characters after `from`, up to `to`.
---@param from integer
---@param to integer
function Editor:erase(from, to)
	for _ = from + 1, to do table.remove(self.characters, from + 1) end
	self.at = from
end

---@param step -1|1
function Editor:recall(step)
	const target = self.entry + step
	if target < 1 or target > #self.history + 1 then return end
	if self.entry == #self.history + 1 then self.typed = self:text() end
	self.entry = target
	self:set(self.history[target] or self.typed)
end

function Editor:eraseWord()
	local from = self.at
	while from > 0 and self.characters[from] == " " do from = from - 1 end
	while from > 0 and self.characters[from] ~= " " do from = from - 1 end
	self:erase(from, self.at)
end

function Editor:backspace()
	if self.at > 0 then self:erase(self.at - 1, self.at) end
end

function Editor:delete()
	if self.at < #self.characters then table.remove(self.characters, self.at + 1) end
end

function Editor:left() self:moveTo(self.at - 1) end

function Editor:right() self:moveTo(self.at + 1) end

function Editor:home() self:moveTo(0) end

function Editor:toEnd() self:moveTo(#self.characters) end

function Editor:older() self:recall(-1) end

function Editor:newer() self:recall(1) end

function Editor:eraseBefore() self:erase(0, self.at) end

function Editor:eraseAfter() self:erase(self.at, #self.characters) end

---@type table<string, fun(editor: tui.Editor)>
const ACTIONS = {
	backspace = Editor.backspace,
	delete = Editor.delete,
	left = Editor.left,
	right = Editor.right,
	home = Editor.home,
	["end"] = Editor.toEnd,
	up = Editor.older,
	down = Editor.newer,
	["ctrl+a"] = Editor.home,
	["ctrl+b"] = Editor.left,
	["ctrl+e"] = Editor.toEnd,
	["ctrl+f"] = Editor.right,
	["ctrl+k"] = Editor.eraseAfter,
	["ctrl+n"] = Editor.newer,
	["ctrl+p"] = Editor.older,
	["ctrl+u"] = Editor.eraseBefore,
	["ctrl+w"] = Editor.eraseWord,
}

---@param options tui.EditOptions
---@return string? line # Nothing after Ctrl+C, or Ctrl+D on an empty line.
---@return "cancelled"|"ended"|nil why
local function edit(options)
	const terminal = options.terminal
	const history = options.history or {}
	const editor = setmetatable({ characters = {}, at = 0, history = history, entry = #history + 1, typed = "" }, Editor)

	local function suggestion()
		if not options.complete or editor.at < #editor.characters then return nil end
		const rest = options.complete(editor:text())
		return rest ~= "" and rest or nil
	end

	---@param isFinal boolean
	local function draw(isFinal)
		const text = editor:text()
		const rest = not isFinal and suggestion() or ""
		const behind = ansi.width(table.concat(editor.characters, "", editor.at + 1)) + ansi.width(rest)
		terminal:write("\r" .. options.prompt .. (options.highlight and options.highlight(text) or text)
			.. (rest ~= "" and ansi.colorize("gray", rest) or "") .. "\27[K"
			.. (isFinal and "\n" or behind > 0 and "\27[" .. behind .. "D" or ""))
	end

	local why ---@type "cancelled"|"ended"|nil
	const line = terminal:withKeys(function()
		while true do
			draw(false)
			const key = terminal:readKey()
			const action = key and ACTIONS[key]
			if key == "enter" then
				break
			elseif key == "ctrl+c" or key == "escape" then
				why = "cancelled"
				break
			elseif key == nil or key == "ctrl+d" then
				if key == nil or #editor.characters == 0 then
					why = "ended"
					break
				end
			elseif action then
				action(editor)
			elseif key == "tab" then
				editor:insert(suggestion() or "")
			elseif #key == 1 or key:byte() >= 0xC0 then
				editor:insert(key)
			end
		end
		draw(true)
		return why == nil and editor:text() or nil
	end)
	if line and line ~= "" and history[#history] ~= line then history[#history + 1] = line end
	return line, why
end

return edit
