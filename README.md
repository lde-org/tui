# tui

Keys, prompts, lists and progress for programs in a terminal, for [lde](https://lde.sh). Styles come from
`ansi`.

```lua
local tui = require("tui")
local terminal = tui.Terminal.new("stdout")
```

## Progress

```lua
local progress = tui.Progress.new(tui.Terminal.new("stderr"))
local task = progress:add("openssl", { info = "building" })
progress:update(task, { done = 1200000, total = 5000000, isBytes = true })
progress:remove(task)
progress:summarize("Installing", { done = 3, total = 12 })
local seconds = progress:close()
```

```
⠹ lpeg        building  1.2 s
⠹ openssl     ━━━━━╸──────────────────  1.2 MB / 5.0 MB
⠹ Installing  ━━━━━━──────────────────  3 / 12
```

Nothing runs in the background: it is drawn when a task changes, and by `progress:tick()`, which a program
calls while it waits. What takes less than 150 ms is never shown, and neither is anything if the output is
no terminal.

`tui.Live` is the part below it: lines which are replaced, whatever they say.

## Questions

```lua
local name = tui.prompt.ask({ terminal = terminal, question = "Name", default = "app" })
local language = tui.prompt.select({
	terminal = terminal, question = "Language",
	choices = { { value = "lua" }, { value = "teal", detail = "with types" } },
})
```

Both return nothing if the user cancels. Ask `terminal:isInteractive()` before: in a pipe nobody answers.

`tui.list` is the list by itself, for as many lines as you like, and `tui.edit` reads one line of text with
history, highlighting and completion.

## Keys

```lua
terminal:withKeys(function()
	local key = terminal:readKey() -- "a", "é", "enter", "up", "ctrl+c", …
end)
```

`withKeys` gives the terminal back the way it was, also after an error.

It runs on Linux. The code for macOS, FreeBSD and Windows was not tried yet.
