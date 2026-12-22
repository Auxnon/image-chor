-- Canvas mode: the focused texture blown up flat on the overlay's gui, with the
-- same panel beside it. Tools, colour and brush are the same state the 3D
-- panel uses, so nothing resets switching between the two, and the scene stays
-- visible where the gui is clear — the mesh repaints as you draw here.

C = { x = 10, y = 20, scale = 1, w = 0, h = 0 }

-- The texture and the panel share the usable screen (place.lua's S): side by
-- side, or on a tall screen with the panel underneath. A touch screen gets the
-- panel at twice the size when there's room. Dragging the panel moves only it.
function canvas_layout()
	local r = R.canvas
	local aw = S.r - S.l - 8
	local ah = S.b - S.top - 4
	local tall = ah > aw
	r.s = 1
	if S.touch and PANEL_W * 2 <= ah and PANEL_W * 2 <= aw then
		r.s = 2
	end
	r.w = PANEL_W * r.s
	if tall then
		-- the SAVE button and the gear keep the bottom
		local foot = S.b - S.gy
		if foot < 20 then
			foot = 20
		end
		ah = ah - r.w - foot - 8
	else
		aw = aw - r.w - 6
	end
	local avail = ah
	if aw < avail then
		avail = aw
	end
	local big = F.tw
	if F.th > big then
		big = F.th
	end
	local s = avail // big
	if s < 1 then
		s = 1
	end
	C.scale = s
	C.w = F.tw * s
	C.h = F.th * s
	C.x = S.l + 6
	C.y = S.top + 2
	if tall then
		local spare = (S.r - S.l - C.w) // 2
		if spare > 6 then
			C.x = S.l + spare
		end
	end
	if not r.user then
		if tall then
			r.x = S.l + (S.r - S.l - r.w) // 2
			r.y = C.y + C.h + 8
		else
			r.x = S.r - r.w - 2
			r.y = S.top + 2
		end
	end
	rect_clamp(r)
	-- whole pixels: this one is drawn on the gui
	r.x = flr(r.x)
	r.y = flr(r.y)
end

function canvas_update(m, click)
	canvas_layout()
	local mx, my = gui_xy(m.x, m.y)
	mx = flr(mx)
	my = flr(my)

	-- panel
	local r = R.canvas
	local inpx = (mx - r.x) // r.s
	local inpy = (my - r.y) // r.s
	if inpx >= 0 and inpy >= 0 and inpx < PANEL_W and inpy < PANEL_W then
		panel_hover(inpx, inpy)
		if click and not panel_click(inpx, inpy) then
			drag_begin(m)
		end
		if P.mode == "canvas" then
			canvas_draw(-1, -1)
		end
		return
	end
	panel_tip("")

	-- canvas
	local hu = -1
	local hv = -1
	local cx = mx - C.x
	local cy = my - C.y
	if cx >= 0 and cy >= 0 and cx < C.w and cy < C.h then
		hu = cx // C.scale
		hv = cy // C.scale
		local im = F.img
		local here = im:get(hu, hv)
		if click then
			stroke_begin()
			paint_at(hu, hv, here, true)
		elseif m.m1 and U.painting then
			paint_at(hu, hv, here, false)
		end
	end
	-- the panel's DONE may have dropped focus mid-frame
	if P.mode == "canvas" then
		canvas_draw(hu, hv)
	end
end

function canvas_draw(hu, hv)
	clr()
	local bw = S.r - S.l
	gui:rect(S.l, S.t, bw, 11, "151722ff")
	local title = short(F.tex, 24)
	local s = "ZOOM  "
	s = s .. title
	if hu >= 0 then
		s = s .. "  " .. tostring(hu) .. "," .. tostring(hv)
	end
	local tx = S.l + 3
	local ty = S.t + 2
	local hint = "ESC: BACK"
	if S.touch then
		hint = ""
	end
	local hx = S.r - 4 - string.len(hint) * GLYPH
	-- stop short of the hint on the right
	local room = (hx - tx - 8) // GLYPH
	s = string.sub(s, 1, room)
	gui:text(s, tx, ty, "e8e8f0")
	gui:text(hint, hx, ty, "8a8fa8")

	-- frame, a mid grey under transparent texels, then the texture itself
	local fx = C.x - 2
	local fy = C.y - 2
	local fw = C.w + 4
	local fh = C.h + 4
	gui:rect(fx, fy, fw, fh, "0a0b12ff")
	gui:rect(C.x, C.y, C.w, C.h, "5a5a66ff")
	gui:blit(F.img, C.x, C.y, C.scale)

	-- the hovered texel, outlined
	if hu >= 0 and C.scale >= 3 then
		local s2 = C.scale
		local ox = C.x + hu * s2
		local oy = C.y + hv * s2
		local ox2 = ox + s2 - 1
		local oy2 = oy + s2 - 1
		gui:rect(ox, oy, s2, 1, "ffffffff")
		gui:rect(ox, oy2, s2, 1, "ffffffff")
		gui:rect(ox, oy, 1, s2, "ffffffff")
		gui:rect(ox2, oy, 1, s2, "ffffffff")
	end

	local r = R.canvas
	gui:blit(PANEL_IMG, flr(r.x), flr(r.y), r.s)
end
