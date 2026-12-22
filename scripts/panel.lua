-- The tool panel: one square image of icons. In scene mode it's a billboard
-- floating beside the focused mesh (clicks come back from app.pick(true) as
-- texels of this image); in canvas mode the same image is drawn flat on the
-- gui. Either way a click arrives as panel pixel coordinates and goes to
-- panel_click. Anywhere that isn't a button drags the panel (place.lua).
--
-- The bottom line names what the pointer is over, with its key, since icons
-- can't; it shows the texture's size otherwise.

-- Buttons: { x, y, w, h, act, arg, tip } in panel pixels.
BTN = {}
BTN_N = 0
-- What the bottom line says; "" for the texture's size.
TIP = ""

TOOLS = { "pen", "fill", "pick" }
TOOL_TIP = { "PEN", "FILL", "PICK" }
TOOL_KEY = { "B", "F", "I" }

function btn_add(x, y, w, h, act, arg, tip)
	local b = { x = x, y = y, w = w, h = h, act = act, arg = arg, tip = tip }
	BTN_N = BTN_N + 1
	BTN[BTN_N] = b
end

-- A button's name and its key, which a touch screen has no use for.
function tip_text(label, k)
	if S.touch then
		return label
	end
	return label .. " " .. k
end

-- Upper-cased (the font is caps-only) and cut to n characters.
function short(s, n)
	local u = string.upper(s)
	local len = string.len(u)
	if len <= n then
		return u
	end
	local t = string.sub(u, 1, n)
	return t
end

function panel_draw()
	local im = PANEL_IMG
	BTN = {}
	BTN_N = 0
	im:clr()
	-- shadow, frame, body
	im:rrect(2, 2, 102, 102, 6, "0a0b12ff")
	im:rrect(0, 0, 102, 102, 6, "e8e4d8ff")
	im:rrect(2, 2, 98, 98, 5, "232637ff")

	-- title, and the grip that says the panel can be dragged
	local name = "PAINT"
	if F.on then
		name = short(F.tex, 9)
	end
	im:text(name, 6, 6, "f4f0e4ff")
	for i = 0, 4 do
		local gx = 81 + i * 3
		im:rect(gx, 6, 1, 1, "8a90b0ff")
		im:rect(gx, 9, 1, 1, "8a90b0ff")
		im:rect(gx, 12, 1, 1, "8a90b0ff")
	end

	-- tools, then brush sizes
	for i = 1, 3 do
		local t = TOOLS[i]
		local x = 5 + (i - 1) * 16
		local tip = tip_text(TOOL_TIP[i], TOOL_KEY[i])
		icon_button(x, 17, 14, 14, t, P.tool == t, "tool", t, tip)
	end
	for i = 1, 3 do
		local x = 5 + (i + 2) * 16
		local num = tostring(i)
		icon_button(x, 17, 14, 14, "size" .. num, P.size == i, "size", i, "BRUSH " .. num)
	end

	-- the current colour
	im:rect(5, 34, 94, 7, "0a0b12ff")
	if P.color == ERASER then
		checker(im, 6, 35, 92, 5)
	else
		im:rect(6, 35, 92, 5, P.color)
	end

	-- swatches: 8 per row, two rows
	for i = 1, PAL_N do
		local col = (i - 1) % 8
		local row = (i - 1) // 8
		local x = 5 + col * 12
		local y = 43 + row * 12
		local c = PAL[i]
		local edge = "0a0b12ff"
		if c == P.color then
			edge = "f8d040ff"
		end
		im:rect(x, y, 10, 10, edge)
		local ix = x + 1
		local iy = y + 1
		local tip = "#" .. string.upper(string.sub(c, 1, 6))
		if c == ERASER then
			tip = "ERASER"
			checker(im, ix, iy, 8, 8)
		else
			im:rect(ix, iy, 8, 8, c)
		end
		btn_add(x, y, 12, 12, "color", c, tip)
	end

	-- actions
	icon_button(5, 70, 22, 14, "undo", false, "undo", nil, tip_text("UNDO", "Z"))
	if P.mode == "canvas" then
		icon_button(29, 70, 22, 14, "unzoom", false, "zoom", nil, tip_text("SCENE", "C"))
	else
		icon_button(29, 70, 22, 14, "zoom", false, "zoom", nil, tip_text("ZOOM", "C"))
	end
	icon_button(53, 70, 22, 14, "new", false, "new", nil, tip_text("NEW", "N"))
	icon_button(77, 70, 22, 14, "done", false, "done", nil, tip_text("DONE", "ESC"))

	local line = TIP
	if line == "" and F.on then
		line = tostring(F.tw) .. "X" .. tostring(F.th)
	end
	im:text(line, 6, 88, "8a90b0ff")
	tex("px3_panel", im)
end

-- What transparent looks like, since drawn plainly it shows as nothing (or
-- cuts a hole in the panel): 4 pixel checks.
function checker(im, x, y, w, h)
	im:rect(x, y, w, h, "9090a0ff")
	for cy = 0, h - 1, 4 do
		for cx = 0, w - 1, 4 do
			if (cx + cy) % 8 == 0 then
				local cw = w - cx
				local ch = h - cy
				if cw > 4 then
					cw = 4
				end
				if ch > 4 then
					ch = 4
				end
				im:rect(x + cx, y + cy, cw, ch, "d0d0e0ff")
			end
		end
	end
end

function icon_button(x, y, w, h, icon, lit, act, arg, tip)
	local bg = "3a3f58ff"
	local fg = "e8e4d8ff"
	if lit then
		bg = "f8d040ff"
		fg = "201808ff"
	end
	local im = PANEL_IMG
	im:rrect(x, y, w, h, 3, bg)
	local ix = x + (w - ICON_W + 1) // 2
	local iy = y + (h - ICON_W + 1) // 2
	icon_draw(im, icon, ix, iy, fg)
	btn_add(x, y, w, h, act, arg, tip)
end

function panel_button_at(px, py)
	for i = 1, BTN_N do
		local b = BTN[i]
		if px >= b.x and py >= b.y and px < b.x + b.w and py < b.y + b.h then
			return b
		end
	end
	return nil
end

-- The bottom line for the pointer at (px, py); redrawn only when it changes.
function panel_hover(px, py)
	local b = panel_button_at(px, py)
	local tip = ""
	if b ~= nil then
		tip = b.tip
	end
	panel_tip(tip)
end

function panel_tip(tip)
	if tip ~= TIP then
		TIP = tip
		panel_draw()
	end
end

-- True if a button took it.
function panel_click(px, py)
	local b = panel_button_at(px, py)
	if b == nil then
		return false
	end
	panel_act(b.act, b.arg)
	return true
end

function panel_act(act, arg)
	if act == "tool" then
		set_tool(arg)
	elseif act == "size" then
		set_size(arg)
	elseif act == "color" then
		set_color(arg)
	elseif act == "undo" then
		undo()
	elseif act == "new" then
		newtex_open()
	elseif act == "zoom" then
		toggle_canvas()
	elseif act == "done" then
		if P.mode == "canvas" then
			toggle_canvas()
		end
		unfocus()
	end
end
