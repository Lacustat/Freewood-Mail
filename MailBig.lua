-- Freewood-Mail: Grosse Ansicht (seit 0.4.0)
-- Knopf oben rechts (Rechteck = gross, zwei Rechtecke = wieder klein). Gross: 1,5-fache Fenstergroesse (990 x 840, passend
-- auf den Bildschirm verkleinert), links Ordner (Neue Mail, Posteingang, Archiv: Eingang / Gesendet, Mailinglisten),
-- in der Mitte die Liste, rechts der Inhalt. Die Reiter oben fallen weg. Im Legion-Design wird gross das normale Aussehen
-- benutzt (das Rahmenbild hat eine feste Groesse); zurueck auf klein kommt das Legion-Design wieder.
-- Gespeichert: settings.big, settings.bigPos. UNGEPRUEFT im Spiel.

local ADDON, NS = ...

local FW = _G.Freewood
local Mail = NS.Mail
if not FW or not Mail then
    return
end

local UI = FW.UI
local B = {}
Mail.Big = B

B.W, B.H = 990, 840
local FOLDER_W = 180
local ROW_H = 28

local function T(key) return FW.L[key] or key end

local built        -- Teile der grossen Ansicht
local folder = "inbox"   -- inbox | send | lists | archive-in | archive-out

function B.On()
    return Mail.db and Mail.db.settings and Mail.db.settings.big == true or false
end

-- Groesse: hoechstens 990 x 840, sonst so gross wie der Bildschirm (mit Rand)
function B.Size()
    local sw = UIParent and UIParent.GetWidth and UIParent:GetWidth() or 0
    local sh = UIParent and UIParent.GetHeight and UIParent:GetHeight() or 0
    local w, h = B.W, B.H
    if sw > 0 then w = math.min(w, sw - 40) end
    if sh > 0 then h = math.min(h, sh - 60) end
    local ui = Mail.ui
    w = math.max(w, ui and ui.W or 660)
    h = math.max(h, ui and ui.H or 560)
    return w, h
end

-- Ordner -> Reiter des Fensters (Archiv hat eine eigene Ansicht)
function B.PaneFor(id)
    if id == "inbox" or id == "send" or id == "lists" then return id end
    return nil
end

------------------------------------------------------------------------
-- Knopf mit selbst gezeichnetem Symbol
------------------------------------------------------------------------
local function Outline(parent, x, y, w, h)
    local e = {}
    for i, def in ipairs({ { "TOPLEFT", 0, 0, w, 1 }, { "BOTTOMLEFT", 0, -(h - 1), w, 1 }, { "TOPLEFT", 0, 0, 1, h }, { "TOPLEFT", w - 1, 0, 1, h } }) do
        local t = parent:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(0.97, 0.92, 0.78, 1)
        t:SetSize(def[4], def[5])
        t:SetPoint("TOPLEFT", parent, "CENTER", x + def[2], y + def[3])
        e[i] = t
    end
    -- obere Kante dicker (wie eine Fensterleiste)
    local bar = parent:CreateTexture(nil, "OVERLAY")
    bar:SetColorTexture(0.97, 0.92, 0.78, 1)
    bar:SetSize(w, 2)
    bar:SetPoint("TOPLEFT", parent, "CENTER", x, y)
    e[#e + 1] = bar
    return e
end

local function ShowAll(list, on)
    for _, t in ipairs(list) do if on then t:Show() else t:Hide() end end
end

local function BuildToggle(ui)
    local b = UI.CreateButton(ui.window, "", 28, 24, function() B.Toggle() end, "default")
    b.big = Outline(b, -6, 5, 12, 10)                                  -- ein Rechteck: gross machen
    b.small = {}
    for _, t in ipairs(Outline(b, -7, 6, 10, 8)) do b.small[#b.small + 1] = t end   -- zwei Rechtecke: wieder klein
    for _, t in ipairs(Outline(b, -3, 2, 10, 8)) do b.small[#b.small + 1] = t end
    UI.AttachTooltip(b, function() return T(B.On() and "MAIL_BIG_SMALL" or "MAIL_BIG_BIG") end, "")
    b:SetFrameLevel((ui.window:GetFrameLevel() or 1) + 9)
    return b
end

------------------------------------------------------------------------
-- Ordnerspalte
------------------------------------------------------------------------
local FOLDERS = {
    { id = "inbox", label = "MAIL_BIG_INBOX" },
    { header = "MAIL_BIG_ARCHIVE" },
    { id = "archive-in", label = "MAIL_BIG_ARCH_IN", indent = 14 },
    { id = "archive-out", label = "MAIL_BIG_ARCH_OUT", indent = 14 },
    { id = "lists", label = "MAIL_BIG_LISTS" },
}

function B.Count(id)
    local db = Mail.db
    if not db then return 0 end
    if id == "inbox" then return Mail.InboxCount() end
    if id == "archive-in" then return #(db.archive or {}) end
    if id == "archive-out" then return #(db.sent or {}) end
    if id == "lists" then return #(db.lists or {}) end
    return 0
end

local function BuildFolders(ui)
    local col = UI.CreatePanel(ui.window, "card", "bronze")
    col:SetWidth(FOLDER_W)
    col.rows = {}
    col.new = UI.CreateButton(col, T("MAIL_BIG_NEW"), FOLDER_W - 20, 28, function() B.Select("send") end, "primary")
    col.new:SetPoint("TOPLEFT", col, "TOPLEFT", 10, -10)
    local y = -50
    for _, def in ipairs(FOLDERS) do
        if def.header then
            local h = UI.CreateLabel(col, T(def.header), { size = 11, color = "textDim" })
            h:SetPoint("TOPLEFT", col, "TOPLEFT", 12, y - 8)
            y = y - 24
        else
            local row = UI.CreatePanel(col, "bgDeep", "bronze")
            row:SetHeight(ROW_H)
            row:SetPoint("TOPLEFT", col, "TOPLEFT", 8 + (def.indent or 0), y)
            row:SetPoint("RIGHT", col, "RIGHT", -8, 0)
            row:EnableMouse(true)
            row.label = UI.CreateLabel(row, T(def.label), { size = 12 })
            row.label:SetPoint("LEFT", row, "LEFT", 8, 0)
            row.count = UI.CreateLabel(row, "", { size = 11, color = "textDim", justify = "RIGHT" })
            row.count:SetPoint("RIGHT", row, "RIGHT", -8, 0)
            row.id = def.id
            row:SetScript("OnMouseUp", function() B.Select(def.id) end)
            col.rows[#col.rows + 1] = row
            y = y - ROW_H - 4
        end
    end
    function col.Refresh()
        for _, row in ipairs(col.rows) do
            local n = B.Count(row.id)
            row.count:SetText(n > 0 and tostring(n) or "")
            UI.SetBorderColor(row, row.id == folder and "gold" or "bronze")
            row.label:SetTextColor(UI.Color(row.id == folder and "goldLight" or "text"))
        end
        if col.new.SetStyle then col.new:SetStyle(folder == "send" and "default" or "primary") end
    end
    col:Hide()
    return col
end

local function Build()
    local ui = Mail.ui
    built = {}
    built.toggle = BuildToggle(ui)
    built.folders = BuildFolders(ui)
    built.archive = Mail.BuildArchiveView(ui.content, "in")
    built.archive:SetAllPoints(ui.content)
    built.archive:Hide()
    return built
end

------------------------------------------------------------------------
-- Auswahl
------------------------------------------------------------------------
function B.Select(id)
    local ui = Mail.ui
    if not ui then return end
    folder = id
    local pane = B.PaneFor(id)
    if pane then
        if built then built.archive:Hide() end
        ui.select(pane)          -- ruft B.OnTab
    else
        for _, p in pairs(ui.panes) do p:Hide() end
        if built then
            pcall(Mail.Purge, Mail)
            built.archive:Show()
            built.archive.SetMode(id == "archive-out" and "out" or "in")
        end
    end
    if built then built.folders.Refresh() end
end

-- Aufruf aus SelectTab (Reiter wurde gewechselt, z. B. Item auf "Senden" gezogen)
function B.OnTab(id)
    if not built then return end
    if built.archive:IsShown() then built.archive:Hide() end
    folder = id
    built.folders.Refresh()
end

------------------------------------------------------------------------
-- Layout
------------------------------------------------------------------------
local function SavePos()
    local w = Mail.ui and Mail.ui.window
    if not w or not B.On() then return end
    local left, top = w:GetLeft(), w:GetTop()
    if left and top then Mail.db.settings.bigPos = { x = left, y = top } end
end

local function PlaceWindow(w, big)
    local pos = big and Mail.db.settings.bigPos or Mail.db.settings.pos
    w:ClearAllPoints()
    if pos and pos.x and pos.y then
        w:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.x, pos.y)
    else
        w:SetPoint("CENTER", UIParent, "CENTER", big and 0 or -120, big and 0 or 40)
    end
end

-- Wird nach jedem Skin-Layout aufgerufen (MailSkin.Apply) und beim Umschalten
function B.After()
    local ui = Mail.ui
    if not ui or not ui.window then return end
    if not built then Build() end
    local w = ui.window
    local on = B.On()
    ShowAll(built.toggle.big, not on)
    ShowAll(built.toggle.small, on)
    built.toggle:ClearAllPoints()
    if on then
        local bw, bh = B.Size()
        w:SetScale(1)
        w:SetSize(bw, bh)
        for _, b in pairs(ui.tabs) do b:Hide() end
        ui.archive:Hide()
        built.toggle:SetPoint("RIGHT", ui.close, "LEFT", -6, 0)
        built.folders:ClearAllPoints()
        built.folders:SetPoint("TOPLEFT", w, "TOPLEFT", 16, -52)
        built.folders:SetPoint("BOTTOMLEFT", w, "BOTTOMLEFT", 16, 32)
        built.folders:Show()
        ui.content:ClearAllPoints()
        ui.content:SetPoint("TOPLEFT", w, "TOPLEFT", 16 + FOLDER_W + 12, -52)
        ui.content:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -16, 32)
        local keep = (folder == "archive-in" or folder == "archive-out") and folder or ui.current()
        B.Select(keep)
    else
        ui.archive:Show()
        built.toggle:SetPoint("RIGHT", ui.archive, "LEFT", -6, 0)
        built.folders:Hide()
        if built.archive:IsShown() then
            built.archive:Hide()
            ui.select(ui.current())
        end
    end
end

function B.Toggle(want)
    local ui = Mail.ui
    if not ui or not ui.window then return end
    if want == nil then want = not B.On() end
    if want == B.On() then return end
    SavePos()
    Mail.db.settings.big = want and true or false
    PlaceWindow(ui.window, want)
    -- Skin neu setzen: gross = normales Aussehen; Skin ruft danach B.After auf
    if Mail.Skin and Mail.Skin.Apply then pcall(Mail.Skin.Apply) else B.After() end
    if not built then B.After() end
end

-- Fensterposition der grossen Ansicht getrennt merken
FW:On("MAIL_WINDOW_SHOW", function()
    local w = Mail.ui and Mail.ui.window
    if w and not B.hooked then
        B.hooked = true
        w:HookScript("OnDragStop", function()
            if B.On() then
                SavePos()
                -- MailUI hat die Position als "klein" gespeichert: zuruecksetzen auf den alten Wert
                if B.smallPos then Mail.db.settings.pos = B.smallPos end
            end
        end)
        w:HookScript("OnDragStart", function() B.smallPos = Mail.db.settings.pos end)
        if B.On() then PlaceWindow(w, true) end
    end
    if built and built.folders:IsShown() then built.folders.Refresh() end
end, B)

local function RefreshFolders()
    if built and built.folders:IsShown() then built.folders.Refresh() end
    if built and built.archive:IsShown() then built.archive.Refresh() end
end
FW:On("MAIL_INBOX_CHANGED", RefreshFolders, B)
FW:On("MAIL_LISTS_CHANGED", RefreshFolders, B)
FW:On("MAIL_ARCHIVE_VIEWS", RefreshFolders, B)
