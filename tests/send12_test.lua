-- Test: 12 Anhaenge je Brief, Nachnahme, Mailinglisten-Buendel, Archiv "Gesendet", Aufbewahrung (Mail.lua 0.4.0)
-- texlua tests/send12_test.lua
local clock, now = 0, 1700000000
_G.GetTime = function() return clock end
_G.time = function() return now end
_G.date = function() return "01.01. 12:00" end
local function Obj() return setmetatable({}, { __index = function() return function() end end }) end
_G.CreateFrame = function() return Obj() end
_G.C_Timer = { After = function() end }
local modules, fired = {}, {}
local FW = { L = setmetatable({ MAIL_SUBJECT_ITEM_N = "%s (%d/%d)", MAIL_SUBJECT_N = "%s %d/%d", MAIL_SUBJECT_STAMP = "%s" },
    { __index = function(_, k) return k end }), Util = {}, UI = Obj() }
function FW:NewModule(name, def) local m = def or {} m.db = { settings = { cleanup = false }, char = {} } modules[name] = m return m end
function FW:Fire(ev) fired[ev] = (fired[ev] or 0) + 1 end
function FW:Print() end
function FW:On() end
function FW:RegisterEvent() end
function FW:RequireAPI() return true end
_G.Freewood = FW
_G.UnitName = function() return "Pinky Freewood" end

-- Taschen: 15 Stapel Silberblatt (Id 765) und 2 Erdwurzel (Id 2449)
local bags = {}
for s = 1, 15 do bags[#bags + 1] = { bag = 0, slot = s, id = 765, count = 20 } end
bags[#bags + 1] = { bag = 1, slot = 1, id = 2449, count = 5 }
bags[#bags + 1] = { bag = 1, slot = 2, id = 2449, count = 5 }
local function At(bag, slot) for _, b in ipairs(bags) do if b.bag == bag and b.slot == slot then return b end end end
local sendSlots, sentMails, cursor = {}, {}, nil
_G.C_Container = {
    GetContainerNumSlots = function(bag) return bag <= 1 and 16 or 0 end,
    GetContainerNumFreeSlots = function() return 5, 0 end,
    GetContainerItemInfo = function(bag, slot)
        local b = At(bag, slot)
        if not b or b.mailed then return nil end
        return { iconFileID = 1, stackCount = b.count, isLocked = b.locked or false, quality = 1, itemID = b.id, hyperlink = "item:" .. b.id }
    end,
    GetContainerItemID = function(bag, slot) local b = At(bag, slot) return b and not b.mailed and b.id or nil end,
    UseContainerItem = function(bag, slot)
        local b = At(bag, slot)
        if not b then return end
        for i = 1, 12 do if not sendSlots[i] then sendSlots[i] = b b.mailed = true return end end
    end,
    PickupContainerItem = function(bag, slot) cursor = At(bag, slot) end,
}
_G.NUM_BAG_SLOTS = 4
_G.GetSendMailItem = function(i)
    local b = sendSlots[i]
    if not b then return nil end
    return b.id == 765 and "Silberblatt" or "Erdwurzel", b.id, 1, b.count, 1
end
_G.ClickSendMailItemButton = function(i)
    if cursor then sendSlots[i] = cursor cursor.mailed = true cursor = nil
    elseif sendSlots[i] then sendSlots[i].mailed = nil sendSlots[i] = nil end
end
_G.ClearSendMail = function() for i, b in pairs(sendSlots) do b.mailed = nil sendSlots[i] = nil end end
_G.GetCursorInfo = function() return cursor and "item" or nil end
_G.ClearCursor = function() cursor = nil end
local money, cod = 0, 0
_G.SetSendMailMoney = function(v) money = v end
_G.SetSendMailCOD = function(v) cod = v end
_G.GetSendMailMoney = function() return money end
_G.GetSendMailCOD = function() return cod end
_G.GetMoney = function() return 50000 end
_G.SendMail = function(to, subject, body)
    local n = 0
    for _ in pairs(sendSlots) do n = n + 1 end
    sentMails[#sentMails + 1] = { to = to, subject = subject, n = n, money = money }
    if _G.__hook then _G.__hook(to, subject, body) end
end
_G.SendMailFrame = { IsShown = function() return true end }

assert(loadfile("Mail.lua"))("Freewood-Mail", {})
local Mail = modules.Mail or FW.Mail
assert(Mail and Mail.BuildCompose, "Mail geladen")
Mail.db.settings.sentArchive = false
Mail.db.archive = Mail.db.archive or {}
Mail.db.lists = Mail.db.lists or {}
assert(Mail.MAX_SEND == 12, "12 Plaetze")

local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1 print("FEHLER: " .. msg) end end

-- 1) BuildCompose: 15 Stapel -> 2 Briefe (12 + 3), Gold nur im ersten
local picks = {}
for i = 1, 15 do picks[i] = { id = 765, count = 20 } end
local jobs, why = Mail:BuildCompose({ to = "Pinky Silberrücken", subject = "Kraeuter", body = "", picks = picks, money = 500 })
check(jobs and #jobs == 2, "zwei Briefe: " .. tostring(jobs and #jobs or why))
check(#jobs[1].items == 12 and #jobs[2].items == 3, "12 + 3 Items")
check(jobs[1].money == 500 and not jobs[2].money, "Gold im ersten Brief")
check(jobs[1].manual and jobs[2].manual, "von Hand")
check(jobs[1].subject == "Kraeuter (1/2)", "Betreff mit Nummer: " .. tostring(jobs[1].subject))
-- 12 Stapel -> ein Brief
local twelve = {}
for i = 1, 12 do twelve[i] = picks[i] end
jobs = Mail:BuildCompose({ to = "Pinky Silberrücken", subject = "x", picks = twelve })
check(#jobs == 1 and jobs[1].subject == "x", "12 Items = ein Brief ohne Nummer")
-- Nachnahme: nur ein Brief
local j2, err = Mail:BuildCompose({ to = "Pinky Silberrücken", subject = "x", picks = picks, money = 100, cod = true })
check(j2 == nil and err == "codMany", "Nachnahme mit 15 Items abgelehnt: " .. tostring(err))
j2 = Mail:BuildCompose({ to = "Pinky Silberrücken", subject = "x", picks = twelve, money = 100, cod = true })
check(j2 and #j2 == 1 and j2[1].cod == 100 and not j2[1].money, "Nachnahme mit 12 Items")

-- 2) BuildList: 17 Stapel -> 2 Briefe (12 + 5), Ueberschuss im ersten
local entry = { name = "Pinky Silberrücken", ids = { 765, 2449 }, gold = true, keep = 10000 }
local lj = Mail:BuildList(entry, {})
check(#lj == 2 and #lj[1].items == 12 and #lj[2].items == 5, "Liste gebuendelt: " .. #lj)
check(lj[1].money and lj[1].money == 50000 - 10000 - 18 * 30, "Ueberschuss im ersten Brief: " .. tostring(lj[1].money))
check(not lj[2].money, "kein Gold im zweiten")

-- 3) Senden: 15 Stapel, beide Briefe ohne Pause
Mail.open = true
Mail.driver = Obj()
jobs = Mail:BuildCompose({ to = "Pinky Silberrücken", subject = "Kraeuter", picks = picks, money = 500 })
check(Mail:StartSend(jobs), "gestartet")
for _ = 1, 30 do
    if Mail.busy ~= "send" then break end
    Mail:StepSend()
    if Mail.send and Mail.send.stage == "wait" then
        -- Server nimmt an: Blizzard leert das Fenster (SendMailFrame_Reset)
        for i, b in pairs(sendSlots) do b.gone = true sendSlots[i] = nil end
        for k = #bags, 1, -1 do if bags[k].gone then table.remove(bags, k) end end
        Mail.send.ok = true
    end
    clock = clock + 0.1
end
check(#sentMails == 2, "zwei Briefe gesendet: " .. #sentMails)
check(sentMails[1] and sentMails[1].n == 12 and sentMails[1].money == 500, "erster Brief 12 Items + Gold")
check(sentMails[2] and sentMails[2].n == 3 and sentMails[2].money == 0, "zweiter Brief 3 Items, kein Gold")
check(clock < 1.5, "ohne Wartezeit: " .. clock)
check(Mail.busy == nil, "fertig")

-- 4) "Benutzen" haengt nichts an -> Aufnehmen und Klick
local realUse = C_Container.UseContainerItem
C_Container.UseContainerItem = function() end
Mail.attachWay = nil
sentMails = {}
jobs = Mail:BuildCompose({ to = "Pinky Silberrücken", subject = "Wurzel", picks = { { id = 2449, count = 5 }, { id = 2449, count = 5 } } })
Mail:StartSend(jobs)
for _ = 1, 40 do
    if Mail.busy ~= "send" then break end
    Mail:StepSend()
    if Mail.send and Mail.send.stage == "wait" then
        for i, b in pairs(sendSlots) do b.gone = true sendSlots[i] = nil end
        Mail.send.ok = true
    end
    clock = clock + 0.1
end
check(#sentMails == 1 and sentMails[1].n == 2, "Aufnehmen statt Benutzen: " .. tostring(sentMails[1] and sentMails[1].n))
check(Mail.attachWay == "pick", "Weg gemerkt")
C_Container.UseContainerItem = realUse

-- 5) Archiv "Gesendet": aus = nichts, an = Eintrag erst bei Erfolg
Mail.db.sent = {}
check(Mail:CaptureSend("Pinky Silberrücken", "a", "b") == nil, "aus: nichts gemerkt")
Mail.db.settings.sentArchive = true
bags[#bags + 1] = { bag = 2, slot = 1, id = 765, count = 7 }
C_Container.UseContainerItem(2, 1)
money = 1234
local e = Mail:CaptureSend("Pinky Silberrücken-Server", "Hallo", "Text")
check(e and e.kind == "blizzard" and e.to == Mail.CleanName("Pinky Silberrücken-Server"), "Blizzard-Brief erkannt")
check(#e.items == 1 and e.items[1].n == 7 and e.items[1].name == "Silberblatt", "Item gemerkt")
check(e.money == 1234 and e.char, "Gold und Absender")
check(#Mail.db.sent == 0, "noch nicht gespeichert")
Mail:CommitSent()
check(#Mail.db.sent == 1 and Mail.db.sent[1] == e, "nach Erfolg gespeichert")
check(Mail:CommitSent() == nil and #Mail.db.sent == 1, "nicht doppelt")

-- 6) Aufbewahrung
check(Mail.ValidDays(7, 0) == 30 and Mail.ValidDays(0, 30) == 0 and Mail.ValidDays(nil, 30) == 30 and Mail.ValidDays(365, 0) == 365, "ValidDays")
Mail.db.settings.archiveDays, Mail.db.settings.sentDays = 14, 60
Mail.db.archive = { { t = now - 10 * 86400 }, { t = now - 40 * 86400 } }
Mail.db.sent = { { t = now - 59 * 86400 }, { t = now - 61 * 86400 } }
Mail:Purge()
check(Mail.db.settings.archiveDays == 30, "14 Tage -> 30")
check(#Mail.db.archive == 1 and #Mail.db.sent == 1, "alte Eintraege geloescht")
Mail.db.settings.sentDays = 0
Mail.db.sent = { { t = 1 } }
Mail:Purge()
check(#Mail.db.sent == 1, "fuer immer = nichts loeschen")

if fails > 0 then error(fails .. " Fehler") end
print("send12_test OK")
