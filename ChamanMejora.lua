-- ChamanMejora: avisos para chamán mejora y marcos de tanque y healer (WoW Forever).
-- En combate el cliente oculta datos ("valores secretos"): no se pueden comparar,
-- solo pasar a widgets. Por eso casi todo va dentro de try() y se anota el primer error
-- de cada sitio para el botón Diagnóstico.

local ADDON = ...
local LOGO = "Interface\\AddOns\\ChamanMejora\\logo.tga"
local PREFIJO = "|cff3399ffChamanMejora|r: "

local ESCUDO_IDS = { 324, 325, 905, 945, 8134, 10431, 10432 }
local VORAGINE_IDS = { 408498, 53817, 344179 }
local RAYO_ID = 403
local ARMA_ID = 8232

local db
local defaults = {
	modo = "mazmorra", -- siempre / mazmorra / nunca
	sonidos = true,
	escalaIconos = 1,
	escalaMarcos = 1,
	minimapa = 215,
	pos = {},
}

local errores = {}
local function try(sitio, fn, ...)
	local ok, a, b, c = pcall(fn, ...)
	if ok then return a, b, c end
	if not errores[sitio] then errores[sitio] = tostring(a) end
end

local essecreto = issecretvalue or function() return false end

local function aviso(msg) print(PREFIJO .. msg) end

local function nombreHechizo(id)
	if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
	if GetSpellInfo then return (GetSpellInfo(id)) end
end

local function texturaHechizo(id, reserva)
	local t = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)
	return t or reserva
end

local function sonar(kit, reserva)
	if not db.sonidos then return end
	try("sonido", PlaySound, (SOUNDKIT and SOUNDKIT[kit]) or reserva, "Master")
end

---------------------------------------------------------------------------
-- Anclas movibles
---------------------------------------------------------------------------
local anclas = {}
local desbloqueado = false

local function crearAncla(clave, etiqueta, ancho, alto, x, y)
	local m = CreateFrame("Frame", "ChamanMejoraAncla_" .. clave, UIParent)
	m:SetSize(ancho, alto)
	m:SetMovable(true)
	m:SetClampedToScreen(true)
	local p = db.pos[clave]
	if p then
		m:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	else
		m:SetPoint("CENTER", UIParent, "CENTER", x, y)
	end

	local tapa = CreateFrame("Frame", nil, m)
	tapa:SetAllPoints()
	tapa:SetFrameStrata("DIALOG")
	local fondo = tapa:CreateTexture(nil, "BACKGROUND")
	fondo:SetAllPoints()
	fondo:SetColorTexture(0, 0.8, 0.2, 0.45)
	local txt = tapa:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	txt:SetPoint("CENTER")
	txt:SetText(etiqueta)
	tapa:EnableMouse(true)
	tapa:RegisterForDrag("LeftButton")
	tapa:SetScript("OnDragStart", function()
		if not InCombatLockdown() then m:StartMoving() end
	end)
	tapa:SetScript("OnDragStop", function()
		m:StopMovingOrSizing()
		local punto, _, relativo, px, py = m:GetPoint()
		db.pos[clave] = { punto, relativo, px, py }
	end)
	tapa:Hide()
	m.tapa = tapa
	anclas[clave] = m
	return m
end

local function fijarDesbloqueo(valor)
	if valor and InCombatLockdown() then
		aviso("no se puede mover en combate.")
		valor = false
	end
	desbloqueado = valor
	for _, m in pairs(anclas) do m.tapa:SetShown(valor) end
end

local function aplicarEscalas()
	if InCombatLockdown() then return end
	if anclas.iconos then anclas.iconos:SetScale(db.escalaIconos) end
	if anclas.voragine then anclas.voragine:SetScale(db.escalaIconos) end
	if anclas.marcos then anclas.marcos:SetScale(db.escalaMarcos) end
end

---------------------------------------------------------------------------
-- Marcos de tanque, objetivo del tanque y healer
---------------------------------------------------------------------------
local FONDO = {
	bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	edgeSize = 12,
	insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
local BARRA = "Interface\\TargetingFrame\\UI-StatusBar"
local curva100 = CurveConstants and CurveConstants.ScaleTo100

local marcoTanque, marcoObjetivo, marcoHealer
local pendiente = false

local function crearBarra(padre, r, g, b)
	local barra = CreateFrame("StatusBar", nil, padre)
	barra:SetStatusBarTexture(BARRA)
	barra:SetStatusBarColor(r, g, b)
	barra:SetMinMaxValues(0, 1)
	barra:SetValue(1)
	local fondo = barra:CreateTexture(nil, "BACKGROUND")
	fondo:SetAllPoints()
	fondo:SetColorTexture(0, 0, 0, 0.6)
	barra.pct = barra:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	barra.pct:SetPoint("RIGHT", -4, 0)
	return barra
end

local function crearMarco(nombre, padre, ancho, alto, rol, conMana)
	local b = CreateFrame("Button", nombre, padre, "SecureUnitButtonTemplate,BackdropTemplate")
	b:SetSize(ancho, alto)
	b:RegisterForClicks("AnyUp")
	b:SetAttribute("type1", "target")
	b:SetBackdrop(FONDO)
	b:SetBackdropColor(0, 0, 0, 0.85)

	local altoMana = conMana and math.floor((alto - 8) * 0.38) or 0
	b.vida = crearBarra(b, 0.1, 0.8, 0.1)
	b.vida:SetPoint("TOPLEFT", 4, -4)
	b.vida:SetPoint("BOTTOMRIGHT", -4, 4 + altoMana)
	b.nombre = b.vida:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	b.nombre:SetPoint("LEFT", 4, 0)
	b.nombre:SetPoint("RIGHT", b.vida.pct, "LEFT", -4, 0)
	b.nombre:SetJustifyH("LEFT")
	b.nombre:SetWordWrap(false)

	if conMana then
		b.mana = crearBarra(b, 0.15, 0.45, 1)
		b.mana:SetPoint("TOPLEFT", b.vida, "BOTTOMLEFT", 0, -1)
		b.mana:SetPoint("BOTTOMRIGHT", -4, 4)
	end

	b.rol = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	b.rol:SetPoint("BOTTOMLEFT", b, "TOPLEFT", 2, 1)
	b.rol:SetText(rol)

	RegisterUnitWatch(b)
	return b
end

-- Escribe un porcentaje. Primero con la API que admite valores secretos, luego a mano.
local function ponerPorcentaje(fs, unidad, mana)
	local ok = false
	if curva100 then
		ok = pcall(function()
			local v
			if mana then
				v = UnitPowerPercent(unidad, 0, false, curva100)
			else
				v = UnitHealthPercent(unidad, false, curva100)
			end
			fs:SetText(string.format("%.0f%%", v))
		end)
	end
	if not ok then
		ok = pcall(function()
			local actual, maximo
			if mana then
				actual, maximo = UnitPower(unidad, 0), UnitPowerMax(unidad, 0)
			else
				actual, maximo = UnitHealth(unidad), UnitHealthMax(unidad)
			end
			if maximo > 0 then
				fs:SetText(string.format("%.0f%%", actual / maximo * 100))
			else
				fs:SetText("")
			end
		end)
	end
	if not ok then fs:SetText("") end
end

local function actualizarMarco(b)
	local u = b.unidad
	if not u or not b:IsVisible() then return end
	try("vida", function()
		b.vida:SetMinMaxValues(0, UnitHealthMax(u))
		b.vida:SetValue(UnitHealth(u))
	end)
	try("nombre", function()
		local n = UnitName(u)
		b.nombre:SetText(n)
	end)
	ponerPorcentaje(b.vida.pct, u, false)
	if b.mana then
		try("mana", function()
			b.mana:SetMinMaxValues(0, UnitPowerMax(u, 0))
			b.mana:SetValue(UnitPower(u, 0))
		end)
		ponerPorcentaje(b.mana.pct, u, true)
	end
	if not b.enemigo then
		local ok = pcall(function()
			local _, clase = UnitClass(u)
			local c = RAID_CLASS_COLORS[clase]
			b.vida:SetStatusBarColor(c.r, c.g, c.b)
		end)
		if not ok then b.vida:SetStatusBarColor(0.1, 0.8, 0.1) end
	end
end

local function unidadesGrupo()
	local t = {}
	if IsInRaid() then
		for i = 1, GetNumGroupMembers() do t[#t + 1] = "raid" .. i end
	elseif IsInGroup() then
		for i = 1, GetNumSubgroupMembers() do t[#t + 1] = "party" .. i end
	end
	return t
end

local function nombresGrupo()
	local nombres = {}
	for _, u in ipairs(unidadesGrupo()) do
		if not UnitIsUnit(u, "player") then
			local n = GetUnitName(u, true)
			if n then nombres[#nombres + 1] = n end
		end
	end
	return nombres
end

-- Devuelve la unidad del rol: primero la asignada a mano, luego el rol del juego.
local function resolver(rol, guardado)
	local unidades = unidadesGrupo()
	if guardado then
		for _, u in ipairs(unidades) do
			if GetUnitName(u, true) == guardado then return u end
		end
	end
	for _, u in ipairs(unidades) do
		if not UnitIsUnit(u, "player") and UnitGroupRolesAssigned(u) == rol then return u end
	end
	if rol == "TANK" and IsInRaid() then
		for i = 1, GetNumGroupMembers() do
			local rolBanda = select(10, GetRaidRosterInfo(i))
			if rolBanda == "MAINTANK" and not UnitIsUnit("raid" .. i, "player") then return "raid" .. i end
		end
	end
end

local function ponerUnidad(b, u)
	b.unidad = u
	b:SetAttribute("unit", u)
end

local function aplicarMarcos()
	if not marcoTanque then return end
	if InCombatLockdown() then
		pendiente = true
		return
	end
	pendiente = false
	local dentro, tipo = IsInInstance()
	local enMazmorra = dentro and (tipo == "party" or tipo == "raid")
	local mostrar = db.modo == "siempre" or (db.modo == "mazmorra" and enMazmorra)
	local tanque = mostrar and try("resolverTanque", resolver, "TANK", db.tanque) or nil
	local healer = mostrar and try("resolverHealer", resolver, "HEALER", db.healer) or nil
	ponerUnidad(marcoTanque, tanque)
	ponerUnidad(marcoObjetivo, tanque and (tanque .. "target") or nil)
	ponerUnidad(marcoHealer, healer)
end

local function crearMarcos()
	local ancla = crearAncla("marcos", "Marcos tanque y healer", 300, 112, -360, 0)
	marcoTanque = crearMarco("ChamanMejoraTanque", ancla, 152, 38, "TANQUE", false)
	marcoTanque:SetPoint("TOPLEFT", 0, -12)
	marcoObjetivo = crearMarco("ChamanMejoraObjetivo", ancla, 146, 38, "ATACA A", false)
	marcoObjetivo:SetPoint("TOPLEFT", marcoTanque, "TOPRIGHT", 2, 0)
	marcoObjetivo.enemigo = true
	marcoObjetivo.vida:SetStatusBarColor(0.85, 0.15, 0.15)
	marcoHealer = crearMarco("ChamanMejoraHealer", ancla, 300, 50, "HEALER", true)
	marcoHealer:SetPoint("TOPLEFT", marcoTanque, "BOTTOMLEFT", 0, -12)
end

---------------------------------------------------------------------------
-- Iconos del chamán
---------------------------------------------------------------------------
local esChaman = false
local iconoEscudo, iconoArma, iconoVoragine
local estadoEscudo
local brilloJuego = false
local nombreRayo

local function crearIcono(padre, lado, textura)
	local f = CreateFrame("Frame", nil, padre)
	f:SetSize(lado, lado)
	f.tex = f:CreateTexture(nil, "ARTWORK")
	f.tex:SetAllPoints()
	f.tex:SetTexture(textura)
	f.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	f.num = f:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
	f.num:SetPoint("BOTTOMRIGHT", -1, 2)
	f.parpadeo = f:CreateAnimationGroup()
	f.parpadeo:SetLooping("BOUNCE")
	local a = f.parpadeo:CreateAnimation("Alpha")
	a:SetFromAlpha(1)
	a:SetToAlpha(0.25)
	a:SetDuration(0.5)
	return f
end

local function estadoIcono(f, falta)
	if f.falta == falta then return end
	f.falta = falta
	if falta then
		f.tex:SetDesaturated(true)
		f.tex:SetVertexColor(1, 0.15, 0.15)
		f.parpadeo:Play()
	else
		f.parpadeo:Stop()
		f:SetAlpha(1)
		f.tex:SetDesaturated(false)
		f.tex:SetVertexColor(1, 1, 1)
	end
end

local function buscarAura(ids)
	for _, id in ipairs(ids) do
		local a = C_UnitAuras.GetPlayerAuraBySpellID(id)
		if a then return a end
	end
	local vistos = {}
	for _, id in ipairs(ids) do
		local n = nombreHechizo(id)
		if n and not vistos[n] then
			vistos[n] = true
			local a = C_UnitAuras.GetAuraDataBySpellName("player", n, "HELPFUL")
			if a then return a end
		end
	end
end

-- true si ahora mismo el juego oculta esa aura a los addons.
local function auraOculta(id)
	if not C_Secrets then return false end
	local ahora
	if C_Secrets.ShouldAurasBeSecret then ahora = C_Secrets.ShouldAurasBeSecret() end
	if ahora == nil then ahora = InCombatLockdown() end
	if not ahora then return false end
	if C_Secrets.ShouldSpellAuraBeSecret then
		return C_Secrets.ShouldSpellAuraBeSecret(id) and true or false
	end
	return true
end

local function actualizarEscudo()
	local a = buscarAura(ESCUDO_IDS)
	if a then
		estadoIcono(iconoEscudo, false)
		estadoEscudo = "activo"
		local n = a.applications
		if essecreto(n) then
			iconoEscudo.num:SetText(n)
		elseif n and n > 0 then
			iconoEscudo.num:SetText(n)
		else
			iconoEscudo.num:SetText("")
		end
	elseif auraOculta(ESCUDO_IDS[1]) then
		-- El juego no deja leerlo ahora: se mantiene el último estado conocido.
		iconoEscudo.num:SetText("?")
	else
		estadoIcono(iconoEscudo, true)
		iconoEscudo.num:SetText("")
		if estadoEscudo == "activo" and UnitAffectingCombat("player") then
			sonar("ALARM_CLOCK_WARNING_3", 12889)
		end
		estadoEscudo = "falta"
	end
end

local function encantamiento(ranura)
	if C_PaperDollInfo and C_PaperDollInfo.GetTemporaryEnchantmentInfo then
		local i = C_PaperDollInfo.GetTemporaryEnchantmentInfo(ranura)
		if i then return true, i.remainingTimeMs, i.enchantID end
		return false
	end
	local tieneP, msP, _, idP, tieneS, msS, _, idS = GetWeaponEnchantInfo()
	if ranura == 16 then return tieneP, msP, idP end
	return tieneS, msS, idS
end

local function manoSecundariaEsArma()
	local id = GetInventoryItemID("player", 17)
	if not id then return false end
	local _, _, _, sitio = C_Item.GetItemInfoInstant(id)
	return sitio == "INVTYPE_WEAPON" or sitio == "INVTYPE_WEAPONOFFHAND"
end

local function actualizarArma()
	local falta, menor = false, nil
	local ranuras = {}
	if GetInventoryItemID("player", 16) then ranuras[#ranuras + 1] = 16 end
	if manoSecundariaEsArma() then ranuras[#ranuras + 1] = 17 end
	for _, ranura in ipairs(ranuras) do
		local tiene, ms = encantamiento(ranura)
		if not tiene then
			falta = true
		elseif ms and ms > 0 and (not menor or ms < menor) then
			menor = ms
		end
	end
	estadoIcono(iconoArma, falta)
	if falta or not menor then
		iconoArma.num:SetText("")
	else
		iconoArma.num:SetText(math.ceil(menor / 60000))
	end
end

local function rayoInstantaneo()
	local info = nombreRayo and C_Spell.GetSpellInfo(nombreRayo) or C_Spell.GetSpellInfo(RAYO_ID)
	if not info then return false end
	local t = info.castTime
	return not essecreto(t) and t == 0
end

local function actualizarVoragine()
	local listo = brilloJuego
	if not listo then
		local a = buscarAura(VORAGINE_IDS)
		if a then
			local n = a.applications
			if not essecreto(n) and n and n >= 5 then listo = true end
		end
	end
	if not listo then listo = try("rayo", rayoInstantaneo) or false end
	if listo and not iconoVoragine:IsShown() then
		iconoVoragine:Show()
		iconoVoragine.pulso:Play()
		sonar("RAID_WARNING", 8959)
	elseif not listo and iconoVoragine:IsShown() then
		iconoVoragine.pulso:Stop()
		iconoVoragine:Hide()
	end
end

local function crearIconos()
	local ancla = crearAncla("iconos", "Escudo y arma", 88, 42, 0, -150)
	iconoEscudo = crearIcono(ancla, 42, texturaHechizo(ESCUDO_IDS[1], "Interface\\Icons\\Spell_Nature_LightningShield"))
	iconoEscudo:SetPoint("LEFT")
	iconoArma = crearIcono(ancla, 42, texturaHechizo(ARMA_ID, "Interface\\Icons\\Spell_Nature_Cyclone"))
	iconoArma:SetPoint("RIGHT")

	local anclaV = crearAncla("voragine", "Vorágine", 64, 64, 0, 130)
	iconoVoragine = crearIcono(anclaV, 64, texturaHechizo(RAYO_ID, "Interface\\Icons\\Spell_Nature_Lightning"))
	iconoVoragine:SetPoint("CENTER")
	local brillo = iconoVoragine:CreateTexture(nil, "OVERLAY")
	brillo:SetTexture("Interface\\SpellActivationOverlay\\IconAlert")
	brillo:SetTexCoord(0.00781250, 0.50781250, 0.27734375, 0.52734375)
	brillo:SetBlendMode("ADD")
	brillo:SetPoint("CENTER")
	brillo:SetSize(90, 90)
	iconoVoragine.pulso = brillo:CreateAnimationGroup()
	iconoVoragine.pulso:SetLooping("BOUNCE")
	local a = iconoVoragine.pulso:CreateAnimation("Alpha")
	a:SetFromAlpha(1)
	a:SetToAlpha(0.3)
	a:SetDuration(0.4)
	iconoVoragine:Hide()

	nombreRayo = nombreHechizo(RAYO_ID)
end

---------------------------------------------------------------------------
-- Diagnóstico
---------------------------------------------------------------------------
local ventanaDiag
local diagEnCombate = false

local function d(v)
	if essecreto(v) then return "SECRETO" end
	return tostring(v)
end

local function linea(etiqueta, fn)
	local ok, r = pcall(fn)
	return etiqueta .. ": " .. (ok and tostring(r) or ("ERROR " .. tostring(r):sub(1, 90)))
end

local function describirAura(ids)
	local a = buscarAura(ids)
	if not a then return "no encontrada" end
	return "encontrada, cargas=" .. d(a.applications)
end

local function capturar()
	local t = {}
	t[#t + 1] = linea("Cliente", function()
		local version, compilacion, _, interfaz = GetBuildInfo()
		return version .. " (" .. compilacion .. ") interfaz " .. interfaz .. " proyecto " .. tostring(WOW_PROJECT_ID)
	end)
	t[#t + 1] = linea("Personaje", function()
		local _, clase = UnitClass("player")
		return clase .. " nivel " .. UnitLevel("player") .. ", combate=" .. tostring(InCombatLockdown())
	end)
	t[#t + 1] = linea("Secretos", function()
		if not C_Secrets then return "sin C_Secrets, issecretvalue=" .. tostring(issecretvalue ~= nil) end
		local s = "auras=" .. d(C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret())
		if C_Secrets.ShouldSpellAuraBeSecret then
			s = s .. " escudo=" .. d(C_Secrets.ShouldSpellAuraBeSecret(ESCUDO_IDS[1]))
			s = s .. " voragine=" .. d(C_Secrets.ShouldSpellAuraBeSecret(VORAGINE_IDS[1]))
		end
		return s
	end)
	t[#t + 1] = linea("Escudo", function() return describirAura(ESCUDO_IDS) end)
	t[#t + 1] = linea("Voragine", function() return describirAura(VORAGINE_IDS) .. ", brillo del juego=" .. tostring(brilloJuego) end)
	t[#t + 1] = linea("Rayo", function()
		local info = nombreRayo and C_Spell.GetSpellInfo(nombreRayo) or C_Spell.GetSpellInfo(RAYO_ID)
		return tostring(nombreRayo) .. " id=" .. d(info and info.spellID) .. " lanzamiento=" .. d(info and info.castTime)
	end)
	t[#t + 1] = linea("Arma", function()
		local api = (C_PaperDollInfo and C_PaperDollInfo.GetTemporaryEnchantmentInfo) and "nueva" or "antigua"
		local t1, ms1, id1 = encantamiento(16)
		local t2, ms2, id2 = encantamiento(17)
		return "api " .. api .. "; principal " .. d(t1) .. "/" .. d(id1) .. "/" .. d(ms1)
			.. "; secundaria " .. d(t2) .. "/" .. d(id2) .. "/" .. d(ms2)
	end)
	t[#t + 1] = linea("Grupo", function()
		local s = ""
		for _, u in ipairs(unidadesGrupo()) do
			s = s .. u .. "=" .. d(UnitGroupRolesAssigned(u)) .. " vida=" .. d(UnitHealth(u)) .. "  "
		end
		return s == "" and "sin grupo" or s
	end)
	t[#t + 1] = linea("Porcentajes", function()
		return "UnitHealthPercent=" .. tostring(UnitHealthPercent ~= nil) .. " UnitPowerPercent=" .. tostring(UnitPowerPercent ~= nil)
			.. " curva=" .. tostring(curva100 ~= nil)
	end)
	t[#t + 1] = linea("API de sonidos de aura", function()
		local s = ""
		for nombre in pairs(C_UnitAuras) do
			if nombre:find("Sound") or nombre:find("Container") then s = s .. nombre .. " " end
		end
		return s == "" and "ninguna" or s
	end)
	local s = ""
	for sitio, msg in pairs(errores) do s = s .. "\n  " .. sitio .. ": " .. msg:sub(1, 110) end
	t[#t + 1] = "Errores:" .. (s == "" and " ninguno" or s)
	return table.concat(t, "\n")
end

local function mostrarDiagnostico()
	if not ventanaDiag then
		local f = CreateFrame("Frame", "ChamanMejoraDiagnostico", UIParent, "BackdropTemplate")
		f:SetSize(640, 560)
		f:SetPoint("CENTER")
		f:SetFrameStrata("FULLSCREEN_DIALOG")
		f:SetBackdrop(FONDO)
		f:SetBackdropColor(0, 0, 0, 0.95)
		f:EnableMouse(true)
		local cerrar = CreateFrame("Button", nil, f, "UIPanelCloseButton")
		cerrar:SetPoint("TOPRIGHT", 0, 0)
		f.texto = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		f.texto:SetPoint("TOPLEFT", 12, -12)
		f.texto:SetPoint("BOTTOMRIGHT", -12, 12)
		f.texto:SetJustifyH("LEFT")
		f.texto:SetJustifyV("TOP")
		ventanaDiag = f
	end
	local reposo = db.diagReposo or "(pendiente: pulsa Diagnóstico fuera de combate)"
	local combate = db.diagCombate or "(pendiente: pega a un muñeco unos segundos y vuelve a abrir esta ventana)"
	ventanaDiag.texto:SetText("ChamanMejora 1.0.0 - haz una captura de pantalla de esta ventana\n\n"
		.. "|cffffd100FUERA DE COMBATE|r\n" .. reposo .. "\n\n|cffffd100EN COMBATE|r\n" .. combate)
	ventanaDiag:Show()
end

local function diagnostico()
	if InCombatLockdown() then
		db.diagCombate = capturar()
	else
		db.diagReposo = capturar()
		diagEnCombate = true
		aviso("ahora pega a un muñeco unos segundos y vuelve a pulsar Diagnóstico.")
	end
	mostrarDiagnostico()
end

---------------------------------------------------------------------------
-- Panel de opciones
---------------------------------------------------------------------------
local panel
local refrescarPanel = function() end

local function boton(padre, texto, ancho, alClic)
	local b = CreateFrame("Button", nil, padre, "UIPanelButtonTemplate")
	b:SetSize(ancho, 24)
	b:SetText(texto)
	b:SetScript("OnClick", alClic)
	return b
end

local function casilla(padre, texto, alCambiar)
	local c = CreateFrame("CheckButton", nil, padre, "UICheckButtonTemplate")
	c:SetSize(26, 26)
	local fs = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	fs:SetPoint("LEFT", c, "RIGHT", 2, 0)
	fs:SetText(texto)
	c:SetScript("OnClick", function(self) alCambiar(self:GetChecked() and true or false) end)
	return c
end

local function titulo(padre, texto, y)
	local fs = padre:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	fs:SetPoint("TOPLEFT", 16, y)
	fs:SetText(texto)
	return fs
end

local function menuAsignar(propietario, clave, rotulo)
	local nombres = nombresGrupo()
	local function elegir(nombre)
		db[clave] = nombre
		refrescarPanel()
		aplicarMarcos()
	end
	if MenuUtil and MenuUtil.CreateContextMenu then
		MenuUtil.CreateContextMenu(propietario, function(_, raiz)
			raiz:CreateTitle(#nombres > 0 and rotulo or "No hay nadie más en el grupo")
			raiz:CreateButton("Automático (rol del juego)", function() elegir(nil) end)
			for _, n in ipairs(nombres) do
				raiz:CreateButton(n, function() elegir(n) end)
			end
		end)
		return
	end
	-- Sin menús: cada clic pasa al siguiente del grupo.
	local siguiente = nombres[1]
	for i, n in ipairs(nombres) do
		if n == db[clave] then siguiente = nombres[i + 1] end
	end
	elegir(siguiente)
end

local function cambiarEscala(clave, paso)
	if InCombatLockdown() then
		aviso("no se puede cambiar el tamaño en combate.")
		return
	end
	db[clave] = math.max(0.5, math.min(2, db[clave] + paso))
	aplicarEscalas()
	refrescarPanel()
end

local function crearPanel()
	local f = CreateFrame("Frame", "ChamanMejoraOpciones", UIParent, "BackdropTemplate")
	f:SetSize(380, 430)
	f:SetPoint("CENTER")
	f:SetFrameStrata("DIALOG")
	f:SetBackdrop(FONDO)
	f:SetBackdropColor(0, 0, 0, 0.92)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	tinsert(UISpecialFrames, "ChamanMejoraOpciones")

	local logo = f:CreateTexture(nil, "ARTWORK")
	logo:SetSize(32, 32)
	logo:SetPoint("TOPLEFT", 14, -12)
	logo:SetTexture(LOGO)
	local cabecera = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	cabecera:SetPoint("LEFT", logo, "RIGHT", 8, 0)
	cabecera:SetText("ChamanMejora")
	local cerrar = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	cerrar:SetPoint("TOPRIGHT", 0, 0)

	titulo(f, "Mostrar marcos de tanque y healer", -58)
	local modos = { { "siempre", "Siempre" }, { "mazmorra", "En mazmorra" }, { "nunca", "Nunca" } }
	local botonesModo = {}
	for i, m in ipairs(modos) do
		local b = boton(f, m[2], 110, function()
			db.modo = m[1]
			refrescarPanel()
			aplicarMarcos()
			if pendiente then aviso("el cambio se aplicará al salir de combate.") end
		end)
		b:SetPoint("TOPLEFT", 16 + (i - 1) * 116, -76)
		botonesModo[m[1]] = b
	end

	titulo(f, "Asignar tanque y healer", -116)
	local bTanque = boton(f, "", 348, function(self) menuAsignar(self, "tanque", "Quién es el tanque") end)
	bTanque:SetPoint("TOPLEFT", 16, -134)
	local bHealer = boton(f, "", 348, function(self) menuAsignar(self, "healer", "Quién es el healer") end)
	bHealer:SetPoint("TOPLEFT", 16, -162)

	titulo(f, "Posición y tamaño", -202)
	local cMover = casilla(f, "Desbloquear para mover (arrastra los recuadros verdes)", fijarDesbloqueo)
	cMover:SetPoint("TOPLEFT", 14, -218)

	local filas = {}
	for i, fila in ipairs({ { "escalaIconos", "Tamaño de iconos" }, { "escalaMarcos", "Tamaño de marcos" } }) do
		local y = -250 - (i - 1) * 28
		local fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		fs:SetPoint("TOPLEFT", 20, y - 5)
		local menos = boton(f, "-", 28, function() cambiarEscala(fila[1], -0.1) end)
		menos:SetPoint("TOPLEFT", 280, y)
		local mas = boton(f, "+", 28, function() cambiarEscala(fila[1], 0.1) end)
		mas:SetPoint("TOPLEFT", 312, y)
		filas[i] = { fs = fs, clave = fila[1], rotulo = fila[2] }
	end

	titulo(f, "Avisos", -316)
	local cSonido = casilla(f, "Sonidos de aviso", function(v) db.sonidos = v end)
	cSonido:SetPoint("TOPLEFT", 14, -332)

	local bDiag = boton(f, "Diagnóstico", 348, diagnostico)
	bDiag:SetPoint("BOTTOMLEFT", 16, 16)

	refrescarPanel = function()
		for clave, b in pairs(botonesModo) do
			if clave == db.modo then b:LockHighlight() else b:UnlockHighlight() end
		end
		bTanque:SetText("Tanque: " .. (db.tanque or "automático"))
		bHealer:SetText("Healer: " .. (db.healer or "automático"))
		cMover:SetChecked(desbloqueado)
		cSonido:SetChecked(db.sonidos)
		for _, fila in ipairs(filas) do
			fila.fs:SetText(string.format("%s: %d%%", fila.rotulo, db[fila.clave] * 100 + 0.5))
		end
	end
	f:SetScript("OnShow", refrescarPanel)
	f:Hide()
	panel = f
end

local function alternarPanel()
	if not panel then crearPanel() end
	panel:SetShown(not panel:IsShown())
end

function ChamanMejora_Abrir() alternarPanel() end

---------------------------------------------------------------------------
-- Botón del minimapa
---------------------------------------------------------------------------
local function crearBotonMinimapa()
	local b = CreateFrame("Button", "ChamanMejoraMinimapa", Minimap)
	b:SetSize(31, 31)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	local icono = b:CreateTexture(nil, "BACKGROUND")
	icono:SetSize(20, 20)
	icono:SetPoint("CENTER")
	icono:SetTexture(LOGO)
	local borde = b:CreateTexture(nil, "OVERLAY")
	borde:SetSize(53, 53)
	borde:SetPoint("TOPLEFT")
	borde:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

	local function colocar()
		local a = math.rad(db.minimapa)
		local radio = Minimap:GetWidth() / 2 + 5
		b:ClearAllPoints()
		b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * radio, math.sin(a) * radio)
	end
	colocar()

	b:RegisterForClicks("AnyUp")
	b:RegisterForDrag("LeftButton")
	b:SetScript("OnClick", alternarPanel)
	b:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", function()
			local mx, my = Minimap:GetCenter()
			local cx, cy = GetCursorPosition()
			local escala = Minimap:GetEffectiveScale()
			db.minimapa = math.deg(math.atan2(cy / escala - my, cx / escala - mx))
			colocar()
		end)
	end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine("ChamanMejora")
		GameTooltip:AddLine("Clic: abrir opciones", 1, 1, 1)
		GameTooltip:AddLine("Arrastrar: mover este botón", 1, 1, 1)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

---------------------------------------------------------------------------
-- Arranque y eventos
---------------------------------------------------------------------------
local function tic()
	if marcoTanque then
		actualizarMarco(marcoTanque)
		actualizarMarco(marcoObjetivo)
		actualizarMarco(marcoHealer)
	end
	if esChaman then
		try("escudo", actualizarEscudo)
		try("arma", actualizarArma)
		try("voragine", actualizarVoragine)
	end
end

local function iniciar()
	local _, clase = UnitClass("player")
	esChaman = clase == "SHAMAN"
	try("marcos", crearMarcos)
	if esChaman then try("iconos", crearIconos) end
	try("minimapa", crearBotonMinimapa)
	aplicarEscalas()
	aplicarMarcos()
	C_Timer.NewTicker(0.2, tic)
end

local function asignarObjetivo(clave, rotulo)
	local n = UnitExists("target") and GetUnitName("target", true)
	if not n then
		aviso("selecciona primero a un jugador de tu grupo.")
		return
	end
	db[clave] = n
	aviso(rotulo .. ": " .. n)
	refrescarPanel()
	aplicarMarcos()
end

SLASH_CHAMANMEJORA1 = "/chaman"
SLASH_CHAMANMEJORA2 = "/chamanmejora"
SlashCmdList.CHAMANMEJORA = function(msg)
	msg = (msg or ""):lower():match("^%s*(.-)%s*$")
	if msg == "tanque" then
		asignarObjetivo("tanque", "Tanque")
	elseif msg == "healer" then
		asignarObjetivo("healer", "Healer")
	elseif msg == "diag" then
		diagnostico()
	else
		alternarPanel()
	end
end

local eventos = CreateFrame("Frame")
for _, e in ipairs({
	"ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE",
	"PLAYER_ROLES_ASSIGNED", "ROLE_CHANGED_INFORM", "ZONE_CHANGED_NEW_AREA",
	"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
	"SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE",
}) do
	pcall(eventos.RegisterEvent, eventos, e)
end

eventos:SetScript("OnEvent", function(_, evento, arg1)
	if evento == "ADDON_LOADED" then
		if arg1 ~= ADDON then return end
		ChamanMejoraDB = ChamanMejoraDB or {}
		db = ChamanMejoraDB
		for k, v in pairs(defaults) do
			if db[k] == nil then db[k] = v end
		end
	elseif not db then
		return
	elseif evento == "PLAYER_LOGIN" then
		iniciar()
	elseif evento == "PLAYER_REGEN_DISABLED" then
		fijarDesbloqueo(false)
		refrescarPanel()
		if diagEnCombate then
			diagEnCombate = false
			C_Timer.After(3, function()
				db.diagCombate = capturar()
				aviso("diagnóstico de combate guardado. Pulsa Diagnóstico otra vez y haz la captura.")
			end)
		end
	elseif evento == "PLAYER_REGEN_ENABLED" then
		if pendiente then aplicarMarcos() end
	elseif evento == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" or evento == "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE" then
		try("brillo", function()
			if nombreRayo and nombreHechizo(arg1) == nombreRayo then
				brilloJuego = evento == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW"
			end
		end)
	else
		aplicarMarcos()
	end
end)
