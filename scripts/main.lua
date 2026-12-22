-- PAINT3D: the Ctrl+P overlay. Point at anything in the running app, click it,
-- and paint the texture it shows, right on the mesh.
--
-- The app is paused underneath. Clicking a mesh, sprite or tile focuses it:
-- app.pick finds the texture and the exact texel under the pointer, and a tool
-- panel floats in 3D beside the spot you clicked; drag it by its title, or
-- anywhere between its buttons, to move it. Drag on the focused thing to
-- paint; every stroke lands live on the mesh (and on every other mesh sharing
-- that texture). Click a different mesh to move focus. ZOOM (or C) blows the
-- texture up into a flat pixel canvas; the tools, colour and brush carry over,
-- and the scene stays visible beside it so you can watch the mesh update.
--
-- Keys: B pen  F fill  I pick colour  1-3 brush size  Z undo  C canvas
--       N new image  E to the code (the line that made it, or back to the
--       tool that sent it)  Esc steps back (canvas -> focus -> close; or to
--       the tool that sent it)  Ctrl+P closes
--
-- A dithered frame marks the overlay as open. Once something is painted, a
-- SAVE button in the lower right asks to write the edits back into the app's
-- image files (save.lua); it says so when they can't be, and a packed game
-- shows READ ONLY from the start. NEW gives the focused thing a fresh image of
-- its own, unwrapping a mesh onto it (newtex.lua).
--
-- Written in the restricted style AGENTS.md asks for (silt): calls hoisted out
-- of argument lists, no anonymous functions, no table deletion.

-- Shared state lives in a few tables (see pal.lua/panel.lua/paint.lua).
P = { tool = "pen", color = "ffffffff", size = 1, mode = "scene" }
F = { on = false, key = "", id = -1, tex = "", tw = 1, th = 1, x = 0, y = 0, z = 0, img = nil }
-- app.info(): whether the app is packed (nothing can be saved)
INFO = { packed = false, dir = "" }
U = { last_m1 = false, painting = false, lastu = -1, lastv = -1, msg = "", msg_t = 0, refit = 0, tick = 0 }
H = { n = 0, img = {}, tex = {} }

HIDE_Z = -10000

function main()
	-- Panels draw over the scene, never inside it.
	attr({ front = true })
	app.pause(true)
	textures_init()
	U.panel = make("px3_panel", 0, 0, HIDE_Z, 1)
	U.cursor = make("px3_cur", 0, 0, HIDE_Z, 0.1)
	U.pin = make("px3_pin", 0, 0, HIDE_Z, 0.1)
	-- true colours: the app's lights and fog shouldn't shade the tools
	local a = U.panel
	a.unlit = true
	local b = U.cursor
	b.unlit = true
	local c = U.pin
	c.unlit = true
	safe_update()
	pal_reset()
	panel_draw()
	local info = app.info()
	if info ~= nil then
		INFO = info
	end
	if INFO.packed then
		say("PACKED GAME, READ ONLY")
	else
		say("CLICK SOMETHING TO PAINT IT")
	end
end

function loop(dt)
	local dialog = dialog_keys()
	if not dialog then
		dialog = newtex_keys()
	end
	if not dialog then
		keys_update()
	end
	local m = mus()
	local click = false
	if m.m1 and not U.last_m1 then
		click = true
	end
	U.last_m1 = m.m1
	refit_update()
	if not m.m1 then
		U.painting = false
		U.lastu = -1
	end
	-- the frame's button and dialog sit over everything, so they see clicks first
	if click then
		local gx, gy = gui_xy(m.x, m.y)
		gx = flr(gx)
		gy = flr(gy)
		local took = chrome_click(gx, gy)
		if took then
			click = false
		end
	end
	-- while the dialog is up nothing underneath reacts
	if not D.open and not NT.open and not dialog then
		if drag_update(m) then
			if P.mode == "canvas" then
				canvas_draw(-1, -1)
			end
		elseif P.mode == "canvas" then
			canvas_update(m, click)
		else
			scene_update(m, click)
		end
	end
	if U.msg_t > 0 then
		U.msg_t = U.msg_t - 1
	end
	status_draw()
	chrome_draw()
	-- scripted playtests drop a zz_test.lua defining this (see AGENTS.md)
	if TEST_HOOK ~= nil then
		TEST_HOOK(dt)
	end
end

-- The engine calls this when the window changes. The camera the panel is
-- placed by is the last drawn one, so give it a few frames to catch up.
function draw(w, h)
	U.refit = 3
end

-- Keep everything on screen through a resize, a rotation, or the system's
-- bars coming and going (which nothing announces, so look twice a second).
function refit_update()
	U.tick = U.tick + 1
	local due = false
	if U.refit > 0 then
		U.refit = U.refit - 1
		due = U.refit == 0
	end
	if due or U.tick % 30 == 0 then
		local changed = safe_update()
		if (due or changed) and P.mode == "scene" then
			panel_place()
		end
	end
end

-- The engine's word that we're back, or that another tool handed us a
-- texture by name (app.tool): `why` is "wake", "reload" or "open".
function wake(why, asset, from)
	if why == "open" and asset ~= nil then
		focus_named(asset)
		F.from = from
	end
end

-- E: to the code behind what's being painted. Handed a texture by another
-- tool, back to that tool as it was left (the source editor, at the line
-- shift+enter was pressed on); a clicked entity, the line that made it.
function jump_code()
	if F.byname and F.from ~= nil and F.from ~= "" then
		local from = F.from
		if app.tool(from) == nil then
			say("NO " .. string.upper(from) .. " TO GO BACK TO")
		end
		return
	end
	if F.on and F.id >= 0 and app.ents ~= nil then
		local list = app.ents()
		for i = 1, #list do
			local e = list[i]
			if e.id == F.id and e.file ~= nil then
				local where = e.file .. ":" .. tostring(e.line)
				if app.tool("edit", where) == nil then
					say("NO SOURCE EDITOR HERE")
				end
				return
			end
		end
	end
	say("NO CODE FOR THIS")
end

function say(s)
	U.msg = s
	U.msg_t = 180
end

function keys_update()
	if key("escape", true) then
		escape()
	end
	if key("b", true) then
		set_tool("pen")
	end
	if key("f", true) then
		set_tool("fill")
	end
	if key("i", true) then
		set_tool("pick")
	end
	if key("1", true) then
		set_size(1)
	end
	if key("2", true) then
		set_size(2)
	end
	if key("3", true) then
		set_size(3)
	end
	if key("z", true) then
		undo()
	end
	if key("c", true) then
		toggle_canvas()
	end
	if key("n", true) then
		newtex_open()
	end
	if key("e", true) then
		jump_code()
	end
end

function escape()
	if P.mode == "canvas" and F.byname and F.from ~= nil and F.from ~= "" then
		-- handed over by name: esc goes back where it came from
		local from = F.from
		unfocus()
		P.mode = "scene"
		app.tool(from)
		return
	end
	if P.mode == "canvas" then
		toggle_canvas()
	elseif F.on then
		unfocus()
	else
		app.close()
	end
end

function set_tool(t)
	P.tool = t
	panel_draw()
end

function set_size(n)
	P.size = n
	panel_draw()
end

function set_color(c)
	P.color = c
	panel_draw()
end

function toggle_canvas()
	if P.mode == "canvas" then
		P.mode = "scene"
		if F.byname then
			-- opened by name: there's no spot in the scene to go back to
			unfocus()
			return
		end
		panel_draw()
		panel_place()
		return
	end
	if not F.on then
		say("FOCUS SOMETHING FIRST")
		return
	end
	P.mode = "canvas"
	panel_draw()
	hide(U.panel)
	hide(U.cursor)
end

function hide(e)
	e.z = HIDE_Z
end

-- A stable id for "the thing that was clicked": one entity, or the tile world.
function target_key(h)
	if h.kind == "tile" then
		return "tile"
	end
	local k = tostring(h.id)
	k = "ent" .. k
	return k
end

-- Status line along the top of the overlay's own gui layer. Everything else in
-- scene mode is left clear so the app shows through.
function status_draw()
	if P.mode == "canvas" then
		return
	end
	clr()
	local bw = S.r - S.l
	gui:rect(S.l, S.t, bw, 11, "151722ff")
	local s = "PAINT"
	if F.on then
		local t = short(F.tex, 20)
		s = s .. "  "
		s = s .. t
	end
	if U.msg_t > 0 then
		s = s .. "  "
		s = s .. U.msg
	end
	local tx = S.l + 3
	local ty = S.t + 2
	local hint = "ESC/CTRL+P"
	if S.touch then
		hint = ""
	end
	local hx = S.r - 4 - string.len(hint) * GLYPH
	-- stop short of the key hint on the right
	local room = (hx - tx - 8) // GLYPH
	local fit = string.sub(s, 1, room)
	gui:text(fit, tx, ty, "e8e8f0")
	gui:text(hint, hx, ty, "8a8fa8")
end
