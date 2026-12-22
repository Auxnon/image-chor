-- Where things may sit on the screen, and dragging the tool panel around it.
--
-- S is the usable part of the gui, in gui pixels: inside the dithered frame,
-- clear of what the system draws over (a phone's status and navigation bars,
-- a cutout: attr().inset), with the engine's gear in the bottom right corner.
-- The panel has one rectangle per mode (R.scene, R.canvas), also in gui
-- pixels, and every change to one goes through rect_clamp, so it can't leave
-- the screen or slide under the gear. In scene mode that rectangle is turned
-- into a spot for the 3D billboard by panel_put.
--
-- That billboard is `crisp`: each of its texels is a whole number of window
-- pixels (S.px is how many a gui pixel is, S.h the window's height), so its
-- icons and letters come out even at any window size.

S = { l = 4, t = 4, r = 316, b = 236, top = 18, gx = 304, gy = 224, touch = false, gw = 0, gh = 0, px = 4, h = 960 }
-- x, y: top left corner; s: scale; w: PANEL_W * s; user: dragged there by hand
R = {
	scene = { x = 0, y = 0, s = 1, w = 0, user = false },
	canvas = { x = 0, y = 0, s = 1, w = 0, user = false },
}
-- The drag under way: the rectangle, and where on it the pointer took hold.
G = { on = false, moved = false, ox = 0, oy = 0, sx = 0, sy = 0 }
-- The camera at the panel's depth (panel_measure).
M = { ok = false }

-- The gear's size: a finger on a touch screen, else the strip's smallest cell.
GEAR_DP = 48
GEAR_PX = 12
-- The status line's height, with a gap under it.
BAR_H = 14
-- How far the pointer moves before a press on the panel counts as a drag.
DRAG_SLOP = 2

-- Work out S; true if it changed since the last call.
function safe_update()
	local s = attr()
	local gw = gui.w
	local gh = gui.h
	local kx = gw / s.w
	local ky = gh / s.h
	local il = ceil(s.inset.left * kx)
	local ir = ceil(s.inset.right * kx)
	local it = ceil(s.inset.top * ky)
	local ib = ceil(s.inset.bottom * ky)
	local l = INSET + il
	local t = INSET + it
	local r = gw - INSET - ir
	local b = gh - INSET - ib
	local touch = s.form ~= "desk"
	local gear = GEAR_PX
	if touch then
		gear = ceil(GEAR_DP * s.scale * ky)
		local most = gh // 4
		if gear > most then
			gear = most
		end
	end
	local same = S.gw == gw and S.gh == gh and S.l == l and S.t == t
	same = same and S.r == r and S.b == b and S.touch == touch
	S.gw = gw
	S.gh = gh
	S.l = l
	S.t = t
	S.r = r
	S.b = b
	S.top = t + BAR_H
	S.touch = touch
	S.px = s.gui_scale
	-- with the app's CRT on, crisp sizes come in whole cells of the tube
	S.cell = s.cell
	-- the share of the gui the window shows: 1, or a little less when the app's
	-- is crisp (whole window pixels, so gui_scale is whole)
	S.kx = 1
	S.ky = 1
	if s.gui_scale == flr(s.gui_scale) then
		S.kx = s.w / (gw * s.gui_scale)
		S.ky = s.h / (gh * s.gui_scale)
	end
	S.h = s.h
	S.gx = gw - ir - gear
	S.gy = gh - ib - gear
	return not same
end

-- A point of the window (0 to 1, as mus() and app.project give it) in gui
-- pixels. Not x * gui.w: a crisp gui can hang off the window's edge by part of
-- a pixel, so its width isn't quite the window's.
function gui_xy(x, y)
	return x * gui.w * S.kx, y * gui.h * S.ky
end

function clamp(v, lo, hi)
	if v > hi then
		v = hi
	end
	-- too big to fit: the top left corner stays on screen
	if v < lo then
		v = lo
	end
	return v
end

-- Keep a panel rectangle whole on the usable screen, and off the corner where
-- the gear sits, with the SAVE button beside it once there is one.
function rect_clamp(r)
	local hix = S.r - r.w
	local hiy = S.b - r.w
	r.x = clamp(r.x, S.l, hix)
	r.y = clamp(r.y, S.top, hiy)
	local kx = S.gx
	local ky = S.gy
	if SB.on then
		kx = SB.x - 2
		if SB.y - 2 < ky then
			ky = SB.y - 2
		end
	end
	local over_x = r.x + r.w - kx
	local over_y = r.y + r.w - ky
	if over_x > 0 and over_y > 0 then
		-- out the shorter way, unless that has no room
		local up = r.y - over_y
		local left = r.x - over_x
		if (over_y <= over_x and up >= S.top) or left < S.l then
			r.y = clamp(up, S.top, hiy)
		else
			r.x = left
		end
	end
end

function rect_covers(r, x, y)
	return x > r.x - 3 and y > r.y - 3 and x < r.x + r.w + 3 and y < r.y + r.w + 3
end

-- The largest scale up to `want` at which the panel takes no more than `part`
-- of the usable screen's short side.
function fit_scale(want, part)
	local w = S.r - S.l
	local h = S.b - S.top
	local short_side = w
	if h < w then
		short_side = h
	end
	local s = short_side * part / PANEL_W
	if s > want then
		s = want
	end
	return s
end

-- Scene mode: beside the focused point (fx, fy in gui pixels), wherever it
-- leaves that point showing: the roomier side, the other, below, above.
function rect_beside(r, fx, fy)
	local off = r.w * 0.12
	local half = r.w / 2
	local right = fx + off
	local left = fx - off - r.w
	local xs = { right, left, fx - half, fx - half }
	if fx > gui.w / 2 then
		xs[1] = left
		xs[2] = right
	end
	local ys = { fy - half, fy - half, fy + off, fy - off - r.w }
	for i = 1, 4 do
		r.x = xs[i]
		r.y = ys[i]
		rect_clamp(r)
		if not rect_covers(r, fx, fy) then
			return
		end
	end
	r.x = xs[1]
	r.y = ys[1]
	rect_clamp(r)
end

-- How the screen maps to the world at the panel's depth: what app.project
-- says of a point there and of one unit right and up of it. The app is paused
-- and its camera with it, so this holds until the window changes.
function panel_measure()
	M.ok = false
	local v = app.view()
	if v == nil then
		return
	end
	local b = cam_basis(v)
	local dx = F.x - v.x
	local dy = F.y - v.y
	local dz = F.z - v.z
	local d = dx * b.fx + dy * b.fy + dz * b.fz
	if d < 0.5 then
		d = 0.5
	end
	local near = d * 0.8
	M.b = b
	M.d = d
	M.x = v.x + b.fx * near
	M.y = v.y + b.fy * near
	M.z = v.z + b.fz * near
	local o = app.project(M.x, M.y, M.z)
	local r = app.project(M.x + b.rx, M.y + b.ry, M.z + b.rz)
	local u = app.project(M.x + b.ux, M.y + b.uy, M.z + b.uz)
	if o == nil or r == nil or u == nil then
		return
	end
	M.cx = o.x
	M.cy = o.y
	M.kx = r.x - o.x
	M.ky = o.y - u.y
	M.ok = M.kx > 0 and M.ky > 0
end

-- Move the billboard to where R.scene says.
function panel_put()
	if not M.ok then
		return
	end
	local r = R.scene
	local half = r.w / 2
	local sx = (r.x + half) / (gui.w * S.kx)
	local sy = (r.y + half) / (gui.h * S.ky)
	local a = (sx - M.cx) / M.kx
	local c = (M.cy - sy) / M.ky
	local b = M.b
	local e = U.panel
	e.x = M.x + b.rx * a + b.ux * c
	e.y = M.y + b.ry * a + b.uy * c
	e.z = M.z + b.rz * a + b.uz * c
	e.scale = r.w / (gui.w * S.kx) / M.kx
end

-- Size and place the scene panel: beside the focused point, or where it was
-- last dragged to.
function panel_place()
	if not F.on then
		return
	end
	safe_update()
	panel_measure()
	if not M.ok then
		return
	end
	local r = R.scene
	local want = 0.8
	if S.touch then
		want = 1.8
	end
	-- the most whole window pixels a texel that fit
	local n = flr(fit_scale(want, 0.6) * S.px + 0.01)
	n = n // S.cell * S.cell
	if n < S.cell then
		n = S.cell
	end
	U.panel.crisp = n
	r.s = n / S.px
	r.w = PANEL_W * r.s
	if r.user then
		rect_clamp(r)
	else
		local fx = gui.w / 2
		local fy = gui.h / 2
		local sp = app.project(F.x, F.y, F.z)
		if sp ~= nil then
			fx, fy = gui_xy(sp.x, sp.y)
		end
		rect_beside(r, fx, fy)
	end
	panel_put()
	-- the pin marks the spot the panel belongs to
	local b = M.b
	local pin = U.pin
	pin.x = F.x - b.fx * 0.02
	pin.y = F.y - b.fy * 0.02
	pin.z = F.z - b.fz * 0.02
	pin.scale = M.d * 0.018
	pin.crisp = marker_crisp()
end

-- The pointer marker's and the pin's texels, in window pixels.
function marker_crisp()
	return 1 + S.h // 700
end

-- A press on the panel that hit no button takes hold of it.
function drag_begin(m)
	local r = R[P.mode]
	G.on = true
	G.moved = false
	local gx, gy = gui_xy(m.x, m.y)
	G.sx = gx
	G.sy = gy
	G.ox = G.sx - r.x
	G.oy = G.sy - r.y
end

-- One frame of a drag; false when there's none, or it just ended.
function drag_update(m)
	if not G.on then
		return false
	end
	if not m.m1 or not F.on then
		G.on = false
		return false
	end
	local x, y = gui_xy(m.x, m.y)
	if not G.moved then
		local far = abs(x - G.sx) + abs(y - G.sy)
		if far < DRAG_SLOP then
			return true
		end
		G.moved = true
	end
	local r = R[P.mode]
	r.user = true
	r.x = x - G.ox
	r.y = y - G.oy
	rect_clamp(r)
	if P.mode == "scene" then
		panel_put()
	end
	return true
end
