-- Scene mode: hover, focus, and painting straight onto the app's meshes.

function scene_update(m, click)
	-- The panel first: it floats in front, so it wins wherever it overlaps.
	if F.on then
		local own = app.pick(true)
		local panel = U.panel
		local pid = panel.id
		if own ~= nil and own.id == pid then
			hide(U.cursor)
			if own.u ~= nil then
				panel_hover(own.u, own.v)
				if click and not panel_click(own.u, own.v) then
					drag_begin(m)
				end
			end
			return
		end
		panel_tip("")
	end

	local h = app.pick()
	cursor_update(h)
	if h == nil then
		return
	end
	if click then
		if F.on and same_target(h) then
			stroke_begin()
			paint_at(h.u, h.v, h.color, true)
		else
			focus(h)
		end
	elseif m.m1 and U.painting and same_target(h) then
		paint_at(h.u, h.v, h.color, false)
	end
end

function same_target(h)
	if h.tex == nil then
		return false
	end
	if h.tex ~= F.tex then
		return false
	end
	local k = target_key(h)
	return k == F.key
end

-- Focus whatever was clicked: remember its texture, offer the colours it was
-- painted with, and float the tool panel beside the spot.
function focus(h)
	if h.tex == nil then
		say("NO TEXTURE THERE")
		return
	end
	F.on = true
	F.key = target_key(h)
	F.id = h.id
	F.tex = h.tex
	F.tw = h.tw
	F.th = h.th
	F.x = h.x
	F.y = h.y
	F.z = h.z
	F.u = h.u
	F.v = h.v
	F.img = tex(h.tex)
	pal_from_texture(h.tex, h.color)
	if P.tool == "pick" then
		P.tool = "pen"
	end
	panel_draw()
	panel_place()
	local t = short(h.tex, 16)
	local s = "FOCUS "
	s = s .. t
	say(s)
end

-- Point the focus at another texture of the same thing (after NEW).
function focus_texture(name)
	local info = app.texinfo(name)
	if info == nil then
		return
	end
	F.tex = name
	F.tw = info.w
	F.th = info.h
	F.img = tex(name)
	pal_from_texture(name, nil)
	panel_draw()
end

-- Open a texture by name, with nothing in the scene to point at: straight to
-- the flat canvas. Another tool asks for it (app.tool('paint', name), the
-- source editor's shift+enter on a texture name).
function focus_named(name)
	local info = app.texinfo(name)
	if info == nil then
		say("NO TEXTURE " .. short(name, 16))
		return
	end
	F.on = true
	F.byname = true
	F.key = "tex:" .. name
	F.id = -1
	F.x = 0
	F.y = 0
	F.z = 0
	F.u = 0
	F.v = 0
	focus_texture(name)
	P.mode = "canvas"
	panel_draw()
	hide(U.panel)
	hide(U.cursor)
	say("OPEN " .. short(name, 16))
end

function unfocus()
	F.on = false
	F.byname = false
	F.from = nil
	F.key = ""
	hide(U.panel)
	hide(U.pin)
	panel_draw()
end

-- Camera basis from app.view(): forward f, right r, up u (world units).
function cam_basis(v)
	local cy = cos(v.yaw)
	local sy = sin(v.yaw)
	local cp = cos(v.pitch)
	local sp = sin(v.pitch)
	local b = {}
	b.fx = cy * cp
	b.fy = sy * cp
	b.fz = sp
	b.rx = sy
	b.ry = -cy
	b.rz = 0
	-- u = r x f
	b.ux = b.ry * b.fz - b.rz * b.fy
	b.uy = b.rz * b.fx - b.rx * b.fz
	b.uz = b.rx * b.fy - b.ry * b.fx
	return b
end

-- A small marker on the texel under the pointer, sized to stay readable.
function cursor_update(h)
	local c = U.cursor
	if h == nil then
		hide(c)
		return
	end
	local nx = h.nx * 0.01
	local ny = h.ny * 0.01
	local nz = h.nz * 0.01
	c.x = h.x + nx
	c.y = h.y + ny
	c.z = h.z + nz
	c.scale = h.dist * 0.014
	c.crisp = marker_crisp()
end
