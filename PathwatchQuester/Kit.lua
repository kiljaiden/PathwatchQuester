--[[ Pathwatch Quester - Kit.lua
     Piezas de interfaz propias (pizarra oscura y acento dorado de Pathwatch), solo con texturas planas:
     sin plantillas ni Backdrop, para que funcionen igual de 1.12 a Retail.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local ADDON, ns = ...
local UI = {}
ns.UI = UI

local WHITE = "Interface\\Buttons\\WHITE8X8"
UI.WHITE = WHITE
UI.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
UI.FONT = "Fonts\\FRIZQT__.TTF"
UI.NUM = "Fonts\\ARIALN.TTF"

UI.C = {
	bg     = { 0.043, 0.051, 0.067 },
	rail   = { 0.031, 0.038, 0.050 },
	card   = { 0.071, 0.082, 0.106 },
	cardHi = { 0.098, 0.114, 0.145 },
	input  = { 0.035, 0.042, 0.055 },
	line   = { 0.150, 0.172, 0.212 },
	lineHi = { 0.250, 0.290, 0.350 },
	accent = { 1.00, 0.80, 0.28 },
	accentDim = { 0.46, 0.35, 0.10 },
	violet = { 0.58, 0.48, 1.00 },
	text   = { 0.92, 0.94, 0.96 },
	dim    = { 0.55, 0.60, 0.66 },
	faint  = { 0.36, 0.40, 0.46 },
	good   = { 0.36, 0.86, 0.46 },
	warn   = { 1.00, 0.74, 0.26 },
	bad    = { 1.00, 0.40, 0.40 },
}
local C = UI.C
UI.HEX = { accent = "|cffffcc47", dim = "|cff8c99a8", faint = "|cff5c6675", good = "|cff5cdb75", warn = "|cffffbd42", bad = "|cffff6666", violet = "|cff947aff", text = "|cffebeff5" }

function UI.Tex(parent, layer, c, a)
	local t = parent:CreateTexture(nil, layer or "BACKGROUND")
	t:SetTexture(WHITE)
	if c then t:SetVertexColor(c[1], c[2], c[3], a or 1) end
	return t
end

function UI.Border(f, c, a)
	local e = {}
	local function edge(p1, p2, horiz)
		local t = f:CreateTexture(nil, "BORDER")
		t:SetTexture(WHITE)
		t:SetPoint(p1); t:SetPoint(p2)
		if horiz then t:SetHeight(1) else t:SetWidth(1) end
		e[#e + 1] = t
	end
	edge("TOPLEFT", "TOPRIGHT", true); edge("BOTTOMLEFT", "BOTTOMRIGHT", true)
	edge("TOPLEFT", "BOTTOMLEFT", false); edge("TOPRIGHT", "BOTTOMRIGHT", false)
	function e:SetColor(cc, aa) for _, t in ipairs(self) do t:SetVertexColor(cc[1], cc[2], cc[3], aa or 1) end end
	e:SetColor(c or C.line, a)
	return e
end

function UI.Text(parent, size, color, layer, font)
	local fs = parent:CreateFontString(nil, layer or "OVERLAY")
	fs:SetFont(font or UI.FONT, size or 12, "")
	fs:SetShadowOffset(1, -1)
	fs:SetShadowColor(0, 0, 0, 0.8)
	color = color or C.text
	fs:SetTextColor(color[1], color[2], color[3])
	fs:SetJustifyH("LEFT")
	return fs
end

function UI.Show(f, on) if on then f:Show() else f:Hide() end end
function UI.Color(fs, c) fs:SetTextColor(c[1], c[2], c[3]) end

function UI.Shadow(f, size)
	size = size or 12
	local s = f:CreateTexture(nil, "BACKGROUND")
	s:SetTexture(UI.MEDIA .. "Shadow")
	s:SetPoint("TOPLEFT", -size, size); s:SetPoint("BOTTOMRIGHT", size, -size)
	s:SetVertexColor(0, 0, 0, 0.85)
	return s
end

function UI.Tip(owner, title, ...)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:AddLine(title, 1, 1, 1)
	for i = 1, select("#", ...) do
		local l = select(i, ...)
		if l then GameTooltip:AddLine(l, C.dim[1], C.dim[2], C.dim[3], true) end
	end
	GameTooltip:Show()
end

-------------------------------------------------------------------------------
-- Botón: kind = normal | accent | danger | ghost
-------------------------------------------------------------------------------
function UI.Button(parent, text, w, h, kind)
	local b = CreateFrame("Button", nil, parent)
	b:SetHeight(h or 24)
	b.bg = UI.Tex(b, "BACKGROUND"); b.bg:SetAllPoints()
	b.edge = UI.Border(b)
	b.txt = UI.Text(b, 11); b.txt:SetPoint("CENTER", 0, 0); b.txt:SetJustifyH("CENTER")
	b.kind = kind or "normal"
	b.active = true
	function b:Paint()
		local k, hov = self.kind, self.hover and self.active
		local fill, edge, tc, fa = C.card, C.line, C.text, 1
		if k == "accent" then fill, edge, tc = C.accentDim, C.accent, C.text
		elseif k == "danger" then fill, edge, tc = { 0.30, 0.09, 0.10 }, { 0.65, 0.22, 0.22 }, C.text
		elseif k == "ghost" then fill, edge, tc, fa = C.bg, C.line, C.dim, 0.6 end
		if hov then fill = (k == "normal" or k == "ghost") and C.cardHi or { fill[1] * 1.3, fill[2] * 1.3, fill[3] * 1.3 }; edge = (k == "normal" or k == "ghost") and C.lineHi or edge end
		if self.on then edge = C.accent; tc = C.accent end
		if not self.active then tc = C.faint; edge = C.line end
		self.bg:SetVertexColor(fill[1], fill[2], fill[3], fa)
		self.edge:SetColor(edge)
		self.txt:SetTextColor(tc[1], tc[2], tc[3])
	end
	function b:SetLabel(t)
		self.txt:SetText(t)
		if self.auto then self:SetWidth(math.floor(self.txt:GetStringWidth() + 22)) end
	end
	function b:SetActive(on) self.active = on and true or false; if on then self:Enable() else self:Disable() end; self:Paint() end
	function b:SetOn(on) self.on = on and true or false; self:Paint() end
	function b:SetKind(k) self.kind = k; self:Paint() end
	b:SetScript("OnEnter", function(self)
		self.hover = true; self:Paint()
		if self.tip then UI.Tip(self, self.tip[1], unpack(self.tip, 2)) end
	end)
	b:SetScript("OnLeave", function(self) self.hover = false; self:Paint(); if self.tip then GameTooltip:Hide() end end)
	b.auto = not w
	if w then b:SetWidth(w) end
	b:SetLabel(text or "")
	b:Paint()
	return b
end

--- Botón solo texto (enlaces, «x»)
function UI.Link(parent, text, size, color)
	local b = CreateFrame("Button", nil, parent)
	b.txt = UI.Text(b, size or 11, color or C.dim); b.txt:SetPoint("CENTER")
	b.txt:SetText(text)
	b:SetSize(b.txt:GetStringWidth() + 6, (size or 11) + 8)
	b.color = color or C.dim
	b:SetScript("OnEnter", function(self) self.txt:SetTextColor(1, 1, 1); if self.tip then UI.Tip(self, self.tip[1], unpack(self.tip, 2)) end end)
	b:SetScript("OnLeave", function(self) UI.Color(self.txt, self.color); GameTooltip:Hide() end)
	return b
end

-------------------------------------------------------------------------------
-- Casilla con tres estados: true, false, "half"
-------------------------------------------------------------------------------
function UI.Check(parent, size)
	size = size or 14
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(size, size)
	b.bg = UI.Tex(b, "BACKGROUND", C.input); b.bg:SetAllPoints()
	b.edge = UI.Border(b, C.lineHi)
	b.fill = UI.Tex(b, "ARTWORK", C.accent); b.fill:SetPoint("TOPLEFT", 3, -3); b.fill:SetPoint("BOTTOMRIGHT", -3, 3)
	b.half = UI.Tex(b, "ARTWORK", C.accent, 0.9); b.half:SetPoint("LEFT", 3, 0); b.half:SetPoint("RIGHT", -3, 0); b.half:SetHeight(2)
	function b:SetState(v, color)
		self.state = v
		local c = color or C.accent
		self.fill:SetVertexColor(c[1], c[2], c[3], 1)
		self.half:SetVertexColor(c[1], c[2], c[3], 0.9)
		UI.Show(self.fill, v == true)
		UI.Show(self.half, v == "half")
		self.edge:SetColor(v and c or C.lineHi, v and 0.9 or 1)
	end
	b:SetScript("OnEnter", function(self) self.bg:SetVertexColor(C.cardHi[1], C.cardHi[2], C.cardHi[3]); if self.tip then UI.Tip(self, self.tip[1], unpack(self.tip, 2)) end end)
	b:SetScript("OnLeave", function(self) self.bg:SetVertexColor(C.input[1], C.input[2], C.input[3]); GameTooltip:Hide() end)
	b:SetState(false)
	return b
end

--- Interruptor con texto y descripción para ajustes
function UI.Toggle(parent, label, desc, get, set, width)
	local f = CreateFrame("Button", nil, parent)
	f:SetSize(width or 380, desc and 38 or 22)
	f.check = UI.Check(f, 14); f.check:SetPoint("TOPLEFT", 0, -3)
	f.label = UI.Text(f, 12); f.label:SetPoint("TOPLEFT", 22, -3); f.label:SetText(label)
	if desc then
		f.desc = UI.Text(f, 10, C.dim); f.desc:SetPoint("TOPLEFT", 22, -19); f.desc:SetPoint("RIGHT", 0, 0); f.desc:SetText(desc)
	end
	local function click() set(not get()); f:Refresh() end
	f:SetScript("OnClick", click)
	f.check:SetScript("OnClick", click)
	function f:Refresh() self.check:SetState(get() and true or false) end
	f:Refresh()
	return f
end

-------------------------------------------------------------------------------
-- Campo de texto con texto de ayuda
-------------------------------------------------------------------------------
function UI.Edit(parent, w, h, placeholder)
	local e = CreateFrame("EditBox", nil, parent)
	e:SetSize(w or 200, h or 24)
	e:SetAutoFocus(false)
	e:SetFont(UI.FONT, 12, "")
	e:SetTextColor(C.text[1], C.text[2], C.text[3])
	e:SetTextInsets(8, 8, 0, 0)
	e.bg = UI.Tex(e, "BACKGROUND", C.input); e.bg:SetAllPoints()
	e.edge = UI.Border(e, C.line)
	e.ph = UI.Text(e, 11, C.faint); e.ph:SetPoint("LEFT", 8, 0); e.ph:SetText(placeholder or "")
	local function ph() UI.Show(e.ph, (e:GetText() or "") == "" and not e.focus) end
	e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	e:SetScript("OnEnterPressed", function(self) self:ClearFocus(); if self.onEnter then self.onEnter(self:GetText()) end end)
	e:SetScript("OnEditFocusGained", function(self) self.focus = true; self.edge:SetColor(C.accentDim); ph() end)
	e:SetScript("OnEditFocusLost", function(self) self.focus = false; self.edge:SetColor(C.line); ph() end)
	e:SetScript("OnTextChanged", function(self) ph(); if self.onChange then self.onChange(self:GetText()) end end)
	e.Placeholder = ph
	return e
end

-------------------------------------------------------------------------------
-- Menú desplegable compartido: items = { { text, func, checked, disabled, title } }
-------------------------------------------------------------------------------
local menu, catcher
local function MenuFrame()
	if menu then return menu end
	catcher = CreateFrame("Button", nil, UIParent)
	catcher:SetAllPoints(UIParent); catcher:SetFrameStrata("FULLSCREEN_DIALOG"); catcher:Hide()
	catcher:RegisterForClicks("AnyUp")
	catcher:SetScript("OnClick", function() menu:Hide() end)
	menu = CreateFrame("Frame", nil, catcher)
	menu:SetFrameStrata("FULLSCREEN_DIALOG"); menu:SetFrameLevel(catcher:GetFrameLevel() + 5)
	menu:EnableMouse(true); menu:SetClampedToScreen(true)
	menu.bg = UI.Tex(menu, "BACKGROUND", C.card, 0.98); menu.bg:SetAllPoints()
	UI.Border(menu, C.lineHi)
	UI.Shadow(menu, 8)
	menu.rows = {}
	menu:SetScript("OnHide", function() catcher:Hide() end)
	return menu
end

function UI.Menu(anchor, items, width)
	local m = MenuFrame()
	local w = width or 180
	local y = -4
	for i, it in ipairs(items) do
		local r = m.rows[i]
		if not r then
			r = CreateFrame("Button", nil, m)
			r:SetHeight(20)
			r.hl = UI.Tex(r, "BACKGROUND", C.cardHi); r.hl:SetAllPoints(); r.hl:Hide()
			r.mark = UI.Tex(r, "ARTWORK", C.accent); r.mark:SetSize(6, 6); r.mark:SetPoint("LEFT", 8, 0)
			r.txt = UI.Text(r, 11); r.txt:SetPoint("LEFT", 20, 0); r.txt:SetPoint("RIGHT", -6, 0)
			r:SetScript("OnEnter", function(self) if not self.it.title and not self.it.disabled then self.hl:Show() end end)
			r:SetScript("OnLeave", function(self) self.hl:Hide() end)
			r:SetScript("OnClick", function(self)
				local it = self.it
				if it.title or it.disabled then return end
				m:Hide()
				if it.func then it.func() end
			end)
			m.rows[i] = r
		end
		r.it = it
		r:ClearAllPoints(); r:SetPoint("TOPLEFT", 1, y); r:SetPoint("RIGHT", m, "RIGHT", -1, 0)
		r.txt:SetText(it.text)
		UI.Color(r.txt, it.title and C.accent or (it.disabled and C.faint or (it.color or C.text)))
		r.txt:SetFont(UI.FONT, it.title and 10 or 11, "")
		UI.Show(r.mark, it.checked)
		w = math.max(w, r.txt:GetStringWidth() + 36)
		r:Show()
		y = y - 20
	end
	for i = #items + 1, #m.rows do m.rows[i]:Hide() end
	m:SetSize(w, -y + 4)
	m:ClearAllPoints()
	m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
	catcher:Show(); m:Show()
end

--- Botón desplegable: getLabel() y getItems()
function UI.Dropdown(parent, w, getLabel, getItems, prefix)
	local b = UI.Button(parent, "", w, 24)
	b.txt:ClearAllPoints(); b.txt:SetPoint("LEFT", 8, 0); b.txt:SetPoint("RIGHT", -18, 0); b.txt:SetJustifyH("LEFT")
	-- flecha hecha con tres barritas
	for i, ww in ipairs({ 7, 5, 3, 1 }) do
		local t = UI.Tex(b, "ARTWORK", C.dim); t:SetSize(ww, 1); t:SetPoint("RIGHT", -8 - (7 - ww) / 2, 2 - i)
	end
	function b:Refresh() self.txt:SetText((prefix and (UI.HEX.dim .. prefix .. "|r ") or "") .. (getLabel() or "")) end
	b:SetScript("OnClick", function(self) UI.Menu(self, getItems(), self:GetWidth()) end)
	b:Refresh()
	return b
end

-------------------------------------------------------------------------------
-- Lista virtual con rueda y barra: make(row) crea la fila, update(row, item, index) la pinta
-------------------------------------------------------------------------------
function UI.List(parent, rowH, make, update)
	local f = CreateFrame("Frame", nil, parent)
	f.rows, f.items, f.offset, f.rowH = {}, {}, 0, rowH
	f:EnableMouseWheel(true)
	local s = CreateFrame("Slider", nil, f)
	s:SetOrientation("VERTICAL")
	s:SetWidth(6)
	s:SetPoint("TOPRIGHT", 0, -2); s:SetPoint("BOTTOMRIGHT", 0, 2)
	s.track = UI.Tex(s, "BACKGROUND", C.input); s.track:SetAllPoints()
	s:SetThumbTexture(WHITE)
	local th = s:GetThumbTexture()
	th:SetVertexColor(C.lineHi[1], C.lineHi[2], C.lineHi[3], 1)
	th:SetWidth(6); th:SetHeight(30)
	s:SetMinMaxValues(0, 0); s:SetValueStep(1); s:SetValue(0)
	s:SetScript("OnValueChanged", function(_, v)
		v = math.floor(v + 0.5)
		if v ~= f.offset then f.offset = v; f:Refresh() end
	end)
	f.bar = s

	function f:Visible() return math.max(1, math.floor((self:GetHeight() or 0) / self.rowH)) end
	function f:Layout()
		local n = self:Visible()
		for i = 1, n do
			if not self.rows[i] then
				local r = CreateFrame("Button", nil, self)
				r:SetHeight(self.rowH)
				r:SetPoint("TOPLEFT", 0, -(i - 1) * self.rowH)
				r:SetPoint("RIGHT", s, "LEFT", -4, 0)
				r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
				make(r)
				self.rows[i] = r
			end
		end
		for i = n + 1, #self.rows do self.rows[i]:Hide() end
		self:Refresh()
	end
	function f:Refresh()
		local n = self:Visible()
		local total = #self.items
		local max = math.max(0, total - n)
		if self.offset > max then self.offset = max end
		s:SetMinMaxValues(0, max)
		s:SetValue(self.offset)
		UI.Show(s, max > 0)
		if max > 0 then th:SetHeight(math.max(20, (self:GetHeight() - 4) * n / total)) end
		for i = 1, math.min(n, #self.rows) do
			local r = self.rows[i]
			local idx = self.offset + i
			local it = self.items[idx]
			if it then r.item = it; r.index = idx; r:Show(); update(r, it, idx) else r.item = nil; r:Hide() end
		end
	end
	function f:SetItems(items, keep)
		self.items = items or {}
		if not keep then self.offset = 0 end
		self:Refresh()
	end
	function f:ScrollTo(idx)
		local n = self:Visible()
		if idx <= self.offset then self.offset = idx - 1 elseif idx > self.offset + n then self.offset = idx - n end
		self:Refresh()
	end
	f:SetScript("OnMouseWheel", function(self, d)
		local max = math.max(0, #self.items - self:Visible())
		self.offset = math.max(0, math.min(max, self.offset - d * 3))
		self:Refresh()
	end)
	f:SetScript("OnSizeChanged", function(self) self:Layout() end)
	f:SetScript("OnShow", function(self) self:Layout() end)
	return f
end

-------------------------------------------------------------------------------
-- Diálogo propio: botones = { { texto, función, kind } }; opts = { edit = valor, multi = texto, readOnly, noClose, onAccept }
-------------------------------------------------------------------------------
local dlg
local function DialogFrame()
	if dlg then return dlg end
	dlg = CreateFrame("Frame", "PathwatchQuesterDialog", UIParent)
	dlg:SetFrameStrata("DIALOG"); dlg:SetToplevel(true); dlg:SetClampedToScreen(true)
	dlg:EnableMouse(true); dlg:SetMovable(true); dlg:RegisterForDrag("LeftButton")
	dlg:SetScript("OnDragStart", dlg.StartMoving); dlg:SetScript("OnDragStop", dlg.StopMovingOrSizing)
	dlg.bg = UI.Tex(dlg, "BACKGROUND", C.bg, 0.98); dlg.bg:SetAllPoints()
	UI.Border(dlg, C.accentDim)
	UI.Shadow(dlg, 16)
	dlg.bar = UI.Tex(dlg, "ARTWORK", C.accent); dlg.bar:SetPoint("TOPLEFT", 1, -1); dlg.bar:SetPoint("TOPRIGHT", -1, -1); dlg.bar:SetHeight(2)
	dlg.logo = dlg:CreateTexture(nil, "ARTWORK"); dlg.logo:SetTexture(UI.MEDIA .. "Logo"); dlg.logo:SetSize(28, 28); dlg.logo:SetPoint("TOPLEFT", 14, -12)
	dlg.title = UI.Text(dlg, 14, C.text); dlg.title:SetPoint("LEFT", dlg.logo, "RIGHT", 8, 0)
	dlg.text = UI.Text(dlg, 12, C.dim); dlg.text:SetPoint("TOPLEFT", 16, -50); dlg.text:SetPoint("RIGHT", -16, 0)
	dlg.edit = UI.Edit(dlg, 100, 26)
	-- caja grande de texto (exportar e importar)
	local sf = CreateFrame("ScrollFrame", nil, dlg)
	sf.bg = UI.Tex(sf, "BACKGROUND", C.input); sf.bg:SetPoint("TOPLEFT", -6, 6); sf.bg:SetPoint("BOTTOMRIGHT", 6, -6)
	local eb = CreateFrame("EditBox", nil, sf)
	eb:SetMultiLine(true); eb:SetAutoFocus(false); eb:SetFont(UI.NUM, 12, "")
	eb:SetTextColor(C.text[1], C.text[2], C.text[3])
	eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	eb:SetScript("OnTextChanged", function(self, user)
		if dlg.readOnly and user then self:SetText(dlg.multiText or ""); self:HighlightText() end
	end)
	eb:SetScript("OnCursorChanged", function(_, _, y, _, h)
		local off = sf:GetVerticalScroll()
		if -y < off then sf:SetVerticalScroll(-y) elseif -y + h > off + sf:GetHeight() then sf:SetVerticalScroll(-y + h - sf:GetHeight()) end
	end)
	sf:SetScrollChild(eb)
	sf:EnableMouseWheel(true)
	sf:SetScript("OnMouseWheel", function(self, d)
		local max = math.max(0, eb:GetHeight() - self:GetHeight())
		self:SetVerticalScroll(math.max(0, math.min(max, self:GetVerticalScroll() - d * 20)))
	end)
	sf:SetScript("OnMouseDown", function() eb:SetFocus() end)
	dlg.sf, dlg.multi = sf, eb
	dlg.btns = {}
	dlg.close = UI.Link(dlg, "x", 14, C.dim); dlg.close:SetPoint("TOPRIGHT", -6, -6)
	dlg.close:SetScript("OnClick", function() dlg:Hide() end)
	tinsert(UISpecialFrames, "PathwatchQuesterDialog")
	dlg:Hide()
	return dlg
end

function UI.Dialog(title, text, buttons, opts)
	local d = DialogFrame()
	opts = opts or {}
	local w = opts.width or ((opts.multi ~= nil) and 460 or 400)
	d:SetWidth(w)
	d.title:SetText(title or "")
	d.text:SetText(text or "")
	local y = 50 + d.text:GetStringHeight() + 14
	d.edit:Hide(); d.sf:Hide()
	d.readOnly = opts.readOnly
	if opts.edit ~= nil then
		d.edit:ClearAllPoints(); d.edit:SetPoint("TOPLEFT", 16, -y); d.edit:SetWidth(w - 32)
		d.edit:SetText(opts.edit); d.edit:Show(); d.edit:SetFocus(); d.edit:HighlightText()
		d.edit.onEnter = function(v) if d.accept then d.accept() end end
		y = y + 26 + 14
	elseif opts.multi ~= nil then
		d.sf:ClearAllPoints(); d.sf:SetPoint("TOPLEFT", 22, -y - 6); d.sf:SetSize(w - 44, 130)
		d.multi:SetWidth(w - 44)
		d.multiText = opts.multi
		d.multi:SetText(opts.multi)
		d.sf:Show(); d.sf:SetVerticalScroll(0)
		d.multi:SetFocus(); d.multi:HighlightText()
		y = y + 130 + 26
	end
	d.accept = nil
	local x = w - 16
	for i = #d.btns, 1, -1 do d.btns[i]:Hide() end
	for i = #buttons, 1, -1 do
		local bt = buttons[i]
		local b = d.btns[i]
		if not b then b = UI.Button(d, "", nil, 26); d.btns[i] = b end
		b:SetKind(bt[3] or "normal"); b:SetLabel(bt[1]); b:SetActive(true)
		b:ClearAllPoints(); b:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", -(w - x), 14)
		x = x - b:GetWidth() - 8
		local fn = bt[2]
		local function run()
			local val = (opts.edit ~= nil and d.edit:GetText()) or (opts.multi ~= nil and d.multi:GetText()) or nil
			d:Hide()
			if fn then fn(val) end
		end
		b:SetScript("OnClick", run)
		if i == 1 then d.accept = run end
		b:Show()
	end
	UI.Show(d.close, not opts.noClose)
	d:SetHeight(y + 26 + 28)
	d:ClearAllPoints(); d:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
	d:Show()
	return d
end
