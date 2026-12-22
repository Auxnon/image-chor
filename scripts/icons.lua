-- The panel's icons, 9 pixels square, drawn as rows of text: # is a pixel.
-- Each is turned once into runs (x, y, length) so drawing one is a few rects.

ICON_W = 9

ICON = {
	pen = {
		"......##.",
		".....####",
		"....#.###",
		"...###.#.",
		"..#####..",
		".#####...",
		".####....",
		"#.##.....",
		"##.......",
	},
	fill = {
		"...#.....",
		"...##....",
		"..#.##...",
		".#...##..",
		"#######.#",
		".#####..#",
		"..###...#",
		"...#....#",
		".........",
	},
	pick = {
		"......##.",
		".....####",
		"...#.####",
		"....####.",
		"...#.##..",
		"..#.#.#..",
		".#.#.....",
		"#.#......",
		"##.......",
	},
	size1 = {
		".........",
		".........",
		".........",
		".........",
		"....##...",
		"....##...",
		".........",
		".........",
		".........",
	},
	size2 = {
		".........",
		".........",
		".........",
		"...####..",
		"...####..",
		"...####..",
		"...####..",
		".........",
		".........",
	},
	size3 = {
		".........",
		".#######.",
		".#######.",
		".#######.",
		".#######.",
		".#######.",
		".#######.",
		".#######.",
		".........",
	},
	undo = {
		"..#......",
		".##......",
		"######...",
		".##...#..",
		"..#....#.",
		".......#.",
		"......#..",
		"..####...",
		".........",
	},
	zoom = {
		"..###....",
		".#...#...",
		"#..#..#..",
		"#.###.#..",
		"#..#..#..",
		".#...#...",
		"..####...",
		"......##.",
		".......##",
	},
	-- the zoom button in the canvas: back out to the scene
	unzoom = {
		"..###....",
		".#...#...",
		"#.....#..",
		"#.###.#..",
		"#.....#..",
		".#...#...",
		"..####...",
		"......##.",
		".......##",
	},
	new = {
		"#####....",
		"#...##...",
		"#...###..",
		"#.....#..",
		"#..#..#..",
		"#.###.#..",
		"#..#..#..",
		"#.....#..",
		"#######..",
	},
	done = {
		".........",
		"........#",
		".......##",
		"#.....##.",
		"##...##..",
		".##.##...",
		"..###....",
		"...#.....",
		".........",
	},
}

ICON_RUNS = {}

function icon_runs(name)
	local got = ICON_RUNS[name]
	if got ~= nil then
		return got
	end
	local rows = ICON[name]
	local runs = {}
	local n = 0
	for y = 1, ICON_W do
		local row = rows[y]
		local start = 0
		for x = 1, ICON_W + 1 do
			local ch = string.sub(row, x, x)
			if ch == "#" then
				if start == 0 then
					start = x
				end
			elseif start > 0 then
				n = n + 1
				runs[n] = { x = start - 1, y = y - 1, w = x - start }
				start = 0
			end
		end
	end
	ICON_RUNS[name] = runs
	return runs
end

function icon_draw(im, name, x, y, color)
	local runs = icon_runs(name)
	for i = 1, #runs do
		local r = runs[i]
		local rx = x + r.x
		local ry = y + r.y
		im:rect(rx, ry, r.w, 1, color)
	end
end
