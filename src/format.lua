--- Sizes and times the way people read them.
const format = {}

---@param bytes number
---@return string
function format.bytes(bytes)
	if bytes < 1000 then return ("%d B"):format(bytes) end
	if bytes < 1000 * 1000 then return ("%.1f KB"):format(bytes / 1000) end
	if bytes < 1000 * 1000 * 1000 then return ("%.1f MB"):format(bytes / 1000 / 1000) end
	return ("%.2f GB"):format(bytes / 1000 / 1000 / 1000)
end

---@param seconds number
---@return string
function format.duration(seconds)
	if seconds < 1 then return ("%.0f ms"):format(seconds * 1000) end
	if seconds < 60 then return ("%.1f s"):format(seconds) end
	return ("%d min %d s"):format(math.floor(seconds / 60), math.floor(seconds % 60))
end

return format
