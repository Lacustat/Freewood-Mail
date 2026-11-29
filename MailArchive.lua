-- Freewood-Mail: Archiv (seit 0.4.0 zwei Teile: "Empfangen" = entfernte Briefe, "Gesendet" = verschickte Briefe).
-- Geoeffnet ueber den Knopf "Archiv" im Briefkasten-Fenster, in den Einstellungen oder mit /fwmail archive; in der grossen
-- Ansicht (MailBig.lua) als Ordner links. Gleiche Ansicht in beiden Faellen: Mail.BuildArchiveView(parent, mode).
-- Eintraege Empfangen: { t, sender, subject, body, money, items = { "Name xN" }, char }
-- Eintraege Gesendet:  { t, to, subject, body, money, cod, items = { { id, n, name, q } }, char, kind }
-- Aufbewahrung: Einstellungen archiveDays / sentDays (30, 60, 90, 180, 365 Tage oder fuer immer).

local ADDON, NS = ...

local FW = _G.Freewood
local Mail = NS.Mail
if not FW or not Mail then
    return
end

local UI = FW.UI
local W, H = 720, 520
local ROW_H, ROW_GAP = 40, 4

local function T(key) return FW.L[key] or key end
local function Stamp(t) return date and date("%d.%m.%y %H:%M", t or 0) or "" end

local function SentItemText(it)
    if type(it) ~= "table" then return tostring(it) end
    local name = it.name or ("#" .. tostring(it.id))
    if it.q and UI.RarityHex then name = "|cff" .. UI.RarityHex(it.q) .. name .. "|r" end
    return (it.n or 1) > 1 and (name .. " x" .. it.n) or name
end

local function Matches(e, q, mode)
    if q == "" then return true end
    q = q:lower()
    local who = mode == "out" and e.to or e.sender
    if tostring(e.subject or ""):lower():find(q, 1, true) or tostring(who or ""):lower():find(q, 1, true) then return true end
    for _, it in ipairs(e.items or {}) do
        local n = type(it) == "table" and it.name or it
        if tostring(n or ""):lower():find(q, 1, true) then return true end
    end
    return false
end

function Mail.ArchiveList(mode)
    if not Mail.db then return {} end
    if mode == "out" then
        Mail.db.sent = Mail.db.sent or {}
        return Mail.db.sent
    end
    return Mail.db.archive
end

-- Ansicht: Suche + Liste links, Lesefenster rechts. mode = "in" | "out"
function Mail.BuildArchiveView(parent, mode, opts)
    opts = opts or {}
    local LIST_W = opts.listW or 290
    local f = CreateFrame("Frame", nil, parent)
    f.mode = mode or "in"
    local rows, filter, selected, clearConfirm = {}, "", nil, false

    local box = UI.CreatePanel(f, "bgDeep", "bronze")
    box:SetSize(LIST_W, 26)
    box:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    local edit = CreateFrame("EditBox", nil, box)
    edit:SetAutoFocus(false)
    edit:SetPoint("TOPLEFT", box, "TOPLEFT", 8, -2)
    edit:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -8, 2)
    edit:SetMaxLetters(60)
    if not edit:SetFont(UI.GetFontPath("body"), 12, "") then edit:SetFont("Fonts\\FRIZQT__.TTF", 12, "") end
    edit:SetTextColor(UI.Color("text"))
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    local hint = UI.CreateLabel(box, "", { size = 12, color = "textDim" })
    hint:SetPoint("LEFT", box, "LEFT", 10, 0)
    edit:SetScript("OnTextChanged", function(self)
        filter = self:GetText() or ""
        if filter == "" then hint:Show() else hint:Hide() end
        if f.Refresh then f.Refresh() end
    end)
    f.count = UI.CreateLabel(f, "", { size = 11, color = "textDim" })
    f.count:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -32)

    f.scroll = UI.CreateScrollFrame(f)
    f.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -50)
    f.scroll:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
    f.scroll:SetWidth(LIST_W)
    f.empty = UI.CreateLabel(f.scroll.child, "", { size = 12, color = "textDim", justifyV = "TOP" })
    f.empty:SetPoint("TOPLEFT", f.scroll.child, "TOPLEFT", 4, -6)
    f.empty:SetWidth(LIST_W - 20)
    f.empty:SetWordWrap(true)

    local d = UI.CreatePanel(f, "card", "bronze")
    d:SetPoint("TOPLEFT", f, "TOPLEFT", LIST_W + 12, 0)
    d:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    f.detail = d
    d.subj = UI.CreateLabel(d, "", { font = "heading", size = 14, color = "goldLight" })
    d.subj:SetPoint("TOPLEFT", d, "TOPLEFT", 12, -10)
    d.subj:SetPoint("RIGHT", d, "RIGHT", -12, 0)
    d.subj:SetWordWrap(false)
    d.meta = UI.CreateLabel(d, "", { size = 11, color = "textDim" })
    d.meta:SetPoint("TOPLEFT", d, "TOPLEFT", 12, -32)
    d.meta:SetPoint("RIGHT", d, "RIGHT", -12, 0)
    d.meta:SetWordWrap(false)
    d.taken = UI.CreateLabel(d, "", { size = 12, justifyV = "TOP" })
    d.taken:SetPoint("TOPLEFT", d, "TOPLEFT", 12, -52)
    d.taken:SetPoint("RIGHT", d, "RIGHT", -12, 0)
    d.taken:SetWordWrap(true)
    d.bodyScroll = UI.CreateScrollFrame(d)
    d.bodyScroll:SetPoint("TOPLEFT", d, "TOPLEFT", 12, -96)
    d.bodyScroll:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", -12, 50)
    d.body = UI.CreateLabel(d.bodyScroll.child, "", { size = 12, justifyV = "TOP" })
    d.body:SetPoint("TOPLEFT", d.bodyScroll.child, "TOPLEFT", 2, -2)
    d.del = UI.CreateButton(d, T("MAIL_ARCH_DELETE"), 130, 26, function()
        if not selected then return end
        local a = Mail.ArchiveList(f.mode)
        for i, e in ipairs(a) do
            if e == selected then table.remove(a, i) break end
        end
        selected = nil
        FW:Fire("MAIL_ARCHIVE_CHANGED")
    end, "danger")
    d.del:SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT", 12, 12)
    d.clear = UI.CreateButton(d, T("MAIL_ARCH_CLEAR"), 210, 26, function()
        if not clearConfirm then
            clearConfirm = true
            f.Refresh()
            return
        end
        clearConfirm = false
        local a = Mail.ArchiveList(f.mode)
        for i = #a, 1, -1 do table.remove(a, i) end
        selected = nil
        FW:Fire("MAIL_ARCHIVE_CHANGED")
    end, "default")
    d.clear:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", -12, 12)

    local function Row(i)
        local row = rows[i]
        if row then return row end
        row = UI.CreatePanel(f.scroll.child, "card", "bronze")
        row:SetHeight(ROW_H)
        row:EnableMouse(true)
        row.l1 = UI.CreateLabel(row, "", { size = 12 })
        row.l1:SetPoint("TOPLEFT", row, "TOPLEFT", 10, -6)
        row.l1:SetPoint("RIGHT", row, "RIGHT", -10, 0)
        row.l1:SetWordWrap(false)
        row.l2 = UI.CreateLabel(row, "", { size = 11, color = "textDim" })
        row.l2:SetPoint("TOPLEFT", row, "TOPLEFT", 10, -22)
        row.l2:SetPoint("RIGHT", row, "RIGHT", -10, 0)
        row.l2:SetWordWrap(false)
        row:SetScript("OnMouseUp", function()
            selected = row.entry
            clearConfirm = false
            f.Refresh()
        end)
        rows[i] = row
        return row
    end

    function f.SetMode(m)
        if m ~= f.mode then selected, clearConfirm = nil, false end
        f.mode = m
        f.Refresh()
    end

    function f.Refresh()
        local out = f.mode == "out"
        hint:SetText(T(out and "MAIL_ARCH_SEARCH_OUT" or "MAIL_ARCH_SEARCH"))
        local all = Mail.ArchiveList(f.mode)
        local list = {}
        for _, e in ipairs(all) do
            if Matches(e, filter, f.mode) then list[#list + 1] = e end
        end
        local w = math.max(200, (f.scroll:GetWidth() or 0) - 14)
        for i, e in ipairs(list) do
            local row = Row(i)
            row.entry = e
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", f.scroll.child, "TOPLEFT", 0, -((i - 1) * (ROW_H + ROW_GAP)))
            row:SetWidth(w)
            local icons = ""
            if (e.items and #e.items > 0) then icons = icons .. "  |TInterface\\Icons\\INV_Misc_Bag_08:12|t" .. #e.items end
            if (e.money or 0) > 0 then icons = icons .. "  |TInterface\\MoneyFrame\\UI-GoldIcon:12|t" end
            if (e.cod or 0) > 0 then icons = icons .. "  " .. T("MAIL_ARCH_COD_SHORT") end
            row.l1:SetText((e.subject ~= "" and e.subject or T("MAIL_ARCH_NOSUBJECT")) .. icons)
            row.l2:SetText((out and (T("MAIL_ARCH_TO_SHORT") .. " ") or "") .. tostring((out and e.to or e.sender) or "?") .. "   " .. Stamp(e.t))
            UI.SetBorderColor(row, e == selected and "gold" or "bronze")
            row:Show()
        end
        for i = #list + 1, #rows do rows[i].entry = nil rows[i]:Hide() end
        local emptyText = T("MAIL_ARCH_EMPTY")
        if out and not Mail.db.settings.sentArchive then emptyText = T("MAIL_ARCH_SENT_OFF") end
        f.empty:SetText(emptyText)
        f.empty:SetShown(#list == 0)
        f.scroll:SetContentHeight(#list * (ROW_H + ROW_GAP) + 4)
        local days = out and Mail.db.settings.sentDays or Mail.db.settings.archiveDays
        f.count:SetText(string.format(T("MAIL_ARCH_COUNT"), #list, #all) .. "   " ..
            ((tonumber(days) or 0) > 0 and string.format(T("MAIL_ARCH_KEEP_N"), days) or T("MAIL_ARCH_KEEP_EVER")))

        if selected then
            local e = selected
            d.subj:SetText(e.subject ~= "" and e.subject or T("MAIL_ARCH_NOSUBJECT"))
            if out then
                d.meta:SetText(string.format(T("MAIL_ARCH_TO"), tostring(e.to or "?")) .. "   " .. Stamp(e.t) ..
                    (e.char and ("   " .. string.format(T("MAIL_ARCH_SENTBY"), e.char)) or "") ..
                    (e.kind and ("   " .. T("MAIL_ARCH_KIND_" .. string.upper(e.kind))) or ""))
            else
                d.meta:SetText(string.format(T("MAIL_DETAIL_FROM"), tostring(e.sender or "?")) .. "   " .. Stamp(e.t) ..
                    (e.char and ("   " .. string.format(T("MAIL_ARCH_CHAR"), e.char)) or ""))
            end
            local parts = {}
            if (e.money or 0) > 0 then parts[#parts + 1] = Mail.Money(e.money) end
            if (e.cod or 0) > 0 then parts[#parts + 1] = string.format(T("MAIL_ARCH_COD"), Mail.Money(e.cod)) end
            for _, it in ipairs(e.items or {}) do parts[#parts + 1] = SentItemText(it) end
            local fmt = out and T("MAIL_ARCH_SENT_ITEMS") or T("MAIL_ARCH_TAKEN")
            d.taken:SetText(#parts > 0 and string.format(fmt, table.concat(parts, ", ")) or "")
            local text = e.body or ""
            d.body:SetText(text ~= "" and text or "|cff8a8f9a" .. T("MAIL_DETAIL_NOTEXT") .. "|r")
            local bw = math.max(200, (d.bodyScroll:GetWidth() or 0) - 22)
            local h = UI.FitLabel and UI.FitLabel(d.body, bw, 20) or 100
            d.bodyScroll:SetContentHeight(h + 8)
        end
        for _, wdg in ipairs({ d.subj, d.meta, d.taken, d.bodyScroll, d.del }) do wdg:SetShown(selected ~= nil) end
        d.clear:SetLabel(clearConfirm and T("MAIL_ARCH_CLEAR_CONFIRM") or T("MAIL_ARCH_CLEAR"))
        d.clear:SetButtonEnabled(#all > 0)
    end

    f:SetScript("OnShow", function() f.Refresh() end)
    return f
end

------------------------------------------------------------------------
-- Eigenes Fenster (kleine Ansicht)
------------------------------------------------------------------------
local win

local function Build()
    local f = UI.CreatePanel(UIParent, "bgDeep", "gold")
    f:SetSize(W, H)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local left, top = self:GetLeft(), self:GetTop()
        if left and top then Mail.db.settings.archivePos = { x = left, y = top } end
    end)
    local pos = Mail.db.settings.archivePos
    f:ClearAllPoints()
    if pos and pos.x and pos.y then
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.x, pos.y)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 60, 0)
    end

    local title = UI.CreateLabel(f, T("MAIL_ARCH_TITLE"), { font = "heading", size = 16, color = "goldLight" })
    title:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -12)
    local close = UI.CreateButton(f, "X", 26, 24, function() f:Hide() end, "danger")
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -10)
    local div = UI.CreateDivider(f)
    div:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -40)
    div:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -40)

    f.view = Mail.BuildArchiveView(f, "in")
    f.view:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -84)
    f.view:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 16)

    f.tabs = {}
    local prev
    for _, def in ipairs({ { "in", "MAIL_ARCH_TAB_IN" }, { "out", "MAIL_ARCH_TAB_OUT" } }) do
        local b = UI.CreateTabButton(f, T(def[2]))
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -46) end
        b:SetScript("OnClick", function() f.view.SetMode(def[1]); f.Refresh() end)
        f.tabs[def[1]] = b
        prev = b
    end

    function f.Refresh()
        for m, b in pairs(f.tabs) do if b.SetActive then b:SetActive(f.view.mode == m) end end
        f.view.Refresh()
    end
    f:SetScript("OnShow", function() f.Refresh() end)
    f:Hide()
    return f
end

function Mail.OpenArchive(toggle, mode)
    if not win then
        local ok, err = pcall(function() win = Build() end)
        if not ok then
            if FW.Print then FW:Print("Mail archive: " .. tostring(err)) end
            return
        end
    end
    if toggle and win:IsShown() and not mode then
        win:Hide()
        return
    end
    pcall(Mail.Purge, Mail)
    if mode then win.view.SetMode(mode) end
    win:Show()
    win:Raise()
    win.Refresh()
end

FW:On("MAIL_ARCHIVE_CHANGED", function()
    if win and win:IsShown() then win.Refresh() end
    FW:Fire("MAIL_ARCHIVE_VIEWS")
end, {})
