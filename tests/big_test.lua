-- Test: grosse Ansicht (MailBig.lua 0.4.0): Groesse, Ordner, Umschalten, Skin aus in gross   texlua tests/big_test.lua
local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1 print("FEHLER: " .. msg) end end

-- Frame-Attrappe: merkt Groesse, Sichtbarkeit und Skripte; alles andere tut nichts
local function Frame()
    local f = { shown = true, w = 0, h = 0, scripts = {} }
    return setmetatable(f, { __index = function(t, k)
        if k == "SetSize" then return function(self, w, h) self.w, self.h = w, h end end
        if k == "SetWidth" then return function(self, w) self.w = w end end
        if k == "GetWidth" then return function(self) return self.w end end
        if k == "GetHeight" then return function(self) return self.h end end
        if k == "Show" then return function(self) self.shown = true end end
        if k == "Hide" then return function(self) self.shown = false end end
        if k == "IsShown" then return function(self) return self.shown end end
        if k == "SetScript" then return function(self, n, fn) self.scripts[n] = fn end end
        if k == "GetFrameLevel" then return function() return 1 end end
        if k == "CreateTexture" then return function() return Frame() end end
        return function() end
    end })
end
_G.CreateFrame = function() return Frame() end
_G.UIParent = Frame()
UIParent:SetSize(1920, 1080)
local UI = setmetatable({
    CreatePanel = function() return Frame() end,
    CreateButton = function(_, _, _, _, fn) local b = Frame() b.click = fn return b end,
    CreateLabel = function() return Frame() end,
    Color = function() return 1, 1, 1, 1 end,
}, { __index = function() return function() return Frame() end end })
local FW = { L = setmetatable({}, { __index = function(_, k) return k end }), UI = UI }
function FW:On() end
function FW:Fire() end
_G.Freewood = FW

local Mail = { db = { settings = { big = false, skin = "legion" }, archive = { {}, {} }, sent = { {} }, lists = { {}, {}, {} } } }
Mail.InboxCount = function() return 7 end
Mail.Purge = function() end
local archiveMode
Mail.BuildArchiveView = function() local v = Frame() v.shown = false v.SetMode = function(m) archiveMode = m end v.Refresh = function() end return v end
local selected
local panes = { inbox = Frame(), send = Frame(), lists = Frame() }
local w = Frame()
w:SetSize(660, 560)
Mail.ui = { window = w, title = Frame(), close = Frame(), archive = Frame(), divider = Frame(), content = Frame(), footer = Frame(),
    tabs = { inbox = Frame(), send = Frame(), lists = Frame() }, panes = panes, W = 660, H = 560,
    select = function(id) selected = id for k, p in pairs(panes) do p.shown = (k == id) end if Mail.Big then Mail.Big.OnTab(id) end end,
    current = function() return selected or "inbox" end }
local skinCalls = 0
Mail.Skin = { Apply = function() skinCalls = skinCalls + 1 Mail.Big.After() end }

assert(loadfile("MailBig.lua"))("Freewood-Mail", { Mail = Mail })
local B = Mail.Big
assert(B, "geladen")

-- Groesse
local bw, bh = B.Size()
check(bw == 990 and bh == 840, "1,5-fach auf Full HD: " .. bw .. "x" .. bh)
UIParent:SetSize(1024, 768)
bw, bh = B.Size()
check(bw == 984 and bh == 708, "kleiner Bildschirm begrenzt: " .. bw .. "x" .. bh)
UIParent:SetSize(600, 500)
bw, bh = B.Size()
check(bw == 660 and bh == 560, "nie kleiner als normal")
UIParent:SetSize(1920, 1080)

-- Ordner
check(B.PaneFor("inbox") == "inbox" and B.PaneFor("lists") == "lists" and B.PaneFor("archive-out") == nil, "Ordner -> Reiter")
check(B.Count("inbox") == 7 and B.Count("archive-in") == 2 and B.Count("archive-out") == 1 and B.Count("lists") == 3, "Zaehler")

-- Umschalten
B.Toggle(true)
check(Mail.db.settings.big == true and skinCalls == 1, "gross gespeichert, Skin neu gesetzt")
check(w.w == 990 and w.h == 840, "Fenster gross: " .. w.w)
check(not Mail.ui.tabs.inbox.shown and not Mail.ui.archive.shown, "Reiter und Archiv-Knopf weg")
check(Mail.ui.content.shown, "Inhalt da")
B.Select("archive-out")
check(archiveMode == "out", "Archiv Gesendet")
for k, p in pairs(panes) do check(not p.shown, "Reiter versteckt: " .. k) end
B.Select("send")
check(selected == "send" and panes.send.shown, "Neue Mail = Senden")
-- Reiterwechsel von aussen (z. B. Item gezogen) schliesst das Archiv
B.Select("archive-in")
Mail.ui.select("send")
check(archiveMode == "in" and selected == "send", "Archiv in, dann Senden")
B.Toggle(false)
check(Mail.db.settings.big == false and Mail.ui.archive.shown, "zurueck klein, Archiv-Knopf wieder da")
B.Toggle(false)
check(skinCalls == 2, "zweimal klein: nichts passiert")

if fails > 0 then error(fails .. " Fehler") end
print("big_test OK")
