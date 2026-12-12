script_name("Prekeivių meniu")
script_author("Dex")
script_version("1.13.7")

require "lib.moonloader"
local sampev = require "lib.samp.events"
local imgui  = require "mimgui"
local ffi    = require "ffi"
local new    = imgui.new

---------------------------------------------------------------- SULIETUVINIMAS
function ltu(text)
    local encoding = require 'encoding'
    encoding.default = 'cp1257'
    local u8 = encoding.UTF8
    local ltu = {
        "\xc4\x85", -- ą
        "\xc4\x8d", "\xc4\x99", "\xc4\x97", "\xc4\xaf", "\xc5\xa1", "\xc5\xb3",
        "\xc5\xab", "\xc5\xbe", "\xc4\x84", "\xc4\x8c", "\xc4\x98", "\xc4\x96",
        "\xc4\xae", "\xc5\xa0", "\xc5\xb2", "\xc5\xaa", "\xc5\xbd"
    }
    -- ąčęėįšųūž ĄČĘĖĮŠŲŪŽ
    if string.find(text, "ą") then text = string.gsub(text, "ą", ltu[1]) end
    if string.find(text, "č") then text = string.gsub(text, "č", ltu[2]) end
    if string.find(text, "ę") then text = string.gsub(text, "ę", ltu[3]) end
    if string.find(text, "ė") then text = string.gsub(text, "ė", ltu[4]) end
    if string.find(text, "į") then text = string.gsub(text, "į", ltu[5]) end
    if string.find(text, "š") then text = string.gsub(text, "š", ltu[6]) end
    if string.find(text, "ų") then text = string.gsub(text, "ų", ltu[7]) end
    if string.find(text, "ū") then text = string.gsub(text, "ū", ltu[8]) end
    if string.find(text, "ž") then text = string.gsub(text, "ž", ltu[9]) end
    if string.find(text, "Ą") then text = string.gsub(text, "Ą", ltu[10]) end
    if string.find(text, "Č") then text = string.gsub(text, "Č", ltu[11]) end
    if string.find(text, "Ę") then text = string.gsub(text, "Ę", ltu[12]) end
    if string.find(text, "Ė") then text = string.gsub(text, "Ė", ltu[13]) end
    if string.find(text, "Į") then text = string.gsub(text, "Į", ltu[14]) end
    if string.find(text, "Š") then text = string.gsub(text, "Š", ltu[15]) end
    if string.find(text, "Ų") then text = string.gsub(text, "Ų", ltu[16]) end
    if string.find(text, "Ū") then text = string.gsub(text, "Ū", ltu[17]) end
    if string.find(text, "Ž") then text = string.gsub(text, "Ž", ltu[18]) end
    text = u8:decode(text)
    return text
end

-- cp1257 (žaidimo / serverio tekstas) -> UTF-8 (imgui ir failai): u8(tekstas)
local koduote = require 'encoding'
koduote.default = 'cp1257'
local u8 = koduote.UTF8

-- retai naudojamos konstantos vienoje lentelėje (Lua leidžia ne daugiau kaip 200 lokalių kintamųjų)
local KONST = {}

---------------------------------------------------------------- NUSTATYMAI
-- Komandos (vienoje lentelėje: Lua leidžia ne daugiau kaip 200 lokalių kintamųjų)
local KOMANDOS = {
    pardavimai      = "/visipardavimai",      -- "Paskutiniai pardavimai" langas (prekeivių pardavimai, 7 d.)
    visidarbuotojai = "/visidarbuotojai %s",  -- darbuotojai konkrečiai dienai (data MMMM-MM-DD)
    pardavimaiZaidejo = "/pardavimai %s",     -- „Paskutiniai <nickas> pardavimai“ (po 20, „Toliau“)
    dstatistika     = "/dstatistika %s %s",   -- darbuotojo statistika: nickas, data MMMM-MM-DD (veikia ir atsijungusiems)
    statistika      = "/statistika %s",       -- „Statistika“: ką visas darbas pardavė tą dieną (data MMMM-MM-DD)
    dirbau          = "/dirbau %s",           -- „<Nickas> darbų istorija“ (naujausi viršuje, „Toliau“)
}

-- Pauzė tarp komandų (ms), kad neišmestų už flood.
local PAUZE = 750

local DATOS_FORMATAS = "%Y-%m-%d"   -- 2026-12-01

-- Kiek laukti serverio atsakymo (sekundėmis).
local LAUKTI_ILGIAUSIAI = 0.5  -- ilgiausiai vienai komandai (vienam puslapiui)

local DUOMENU_APLANKAS = getWorkingDirectory() .. "\\config\\prekeiviai"
-- duomenų failai
local FAILAI = {
    nustatymai  = DUOMENU_APLANKAS .. "\\nustatymai.json",
    pliusai     = DUOMENU_APLANKAS .. "\\pliusai.json",      -- paskutinis pliusų skaičiavimas
    rlogas      = DUOMENU_APLANKAS .. "\\rlogas.json",       -- paskutinis /rlogas nuskaitymas
    dzinutes    = DUOMENU_APLANKAS .. "\\dzinutes.json",     -- /dzinute, /dzinute2 ankstesnės versijos
    misijos     = DUOMENU_APLANKAS .. "\\misijos.json",      -- dienos misijų anketos ir /dstatistika rezultatai
    paketai     = DUOMENU_APLANKAS .. "\\paketai.json",      -- visų darbuotojų paketai pagal dieną
    apzvalga    = DUOMENU_APLANKAS .. "\\apzvalga.json",     -- savaitės apžvalga: /statistika, /dirbau
    atnaujinta  = DUOMENU_APLANKAS .. "\\atnaujinta.txt",   -- po atnaujinimo: iš kurios versijos
}

---------------------------------------------------------------- VARTOTOJO NUSTATYMAI
-- Keičiami lange "Nustatymai", saugomi config\prekeiviai\nustatymai.json
local NUMATYTI_NUSTATYMAI = {
    dev = false,                 -- Dev režimas: atsitiktiniai duomenys, kol nėra tikrų
    sriftas = 17,                -- šrifto dydis (taikoma perkrovus scriptą)
    langoAlfa = 1.0,             -- lango nepermatomumas (1 = visiškai nepermatomas)
    tema = 2,                    -- 1 klasikinė, 2 mėlyna, 3 smaragdinė, 4-7 kitų akcentų
    laukti = 0.5,                -- s, kiek laukti serverio atsakymo
    pauze = 750,                 -- ms tarp komandų
    slepti = true,               -- slėpti chate eilutes, kurias renka scriptas
    chate = false,               -- pranešimus rodyti ir chate (ne tik skiltyje "Statusas")
    pasveikinimas = true,        -- "Prekeivių meniu įkeltas" žinutė
    zurnalas = false,            -- derinimo žurnalas (config\prekeiviai\zurnalai), pagal nutylėjimą išjungtas
    nustVersija = 1,             -- nustatymų failo versija (senų nustatymų perkėlimui)
    autoAtnaujinimai = true,     -- įkėlus scriptą tikrinti GitHub ir atsinaujinti
    -- Reklama: į /r parašius "reklama" - nustatyta žinutė į /d
    reklama = false,             -- įjungta
    reklamaTekstas = "",         -- žinutė į /d
    reklamaCd = 5,               -- min tarp reklamų (1-15)
    reklamaAtsakyti = true,      -- per cooldown atsakyti į /r
    reklamaAtsakymas = "Per greit prašote reklamos! Kita reklama galima po {liko}.",
    reklamaPaskutine = 0,        -- kada paskutinį kartą išsiųsta (os.time)
    reklamaKas = "",             -- kas tada paprašė
    reklamaAuto = false,         -- auto skelbimas: pačiam rašyti reklamą kas reklamaAutoMin min
    reklamaAutoMin = 15,         -- min tarp auto skelbimų (1-60)
    -- Respawn: į /r parašius "respawn" - /respawn 10
    respawn = false,
    respawnKomanda = "/respawn 10",
    respawnCd = 5,
    respawnAtsakyti = true,
    respawnAtsakymas = "Per greit prašote respawn! Kitas galimas po {liko}.",
    respawnPaskutine = 0,
    respawnKas = "",
    misijosPuslapiu = 3,         -- kiek paskutinių dienos misijų temos puslapių siųstis
}
local nust = {}
local nustatymaiPakeisti = false

local function pritaikytiNustatymus()
    LAUKTI_ILGIAUSIAI = nust.laukti
    PAUZE = nust.pauze
end

local function ikeltiNustatymus()
    for k, v in pairs(NUMATYTI_NUSTATYMAI) do nust[k] = v end
    local f = io.open(FAILAI.nustatymai, "r")
    if f then
        local pavyko, d = pcall(decodeJson, f:read("*a"))
        f:close()
        if pavyko and type(d) == "table" then
            for k, v in pairs(d) do
                if NUMATYTI_NUSTATYMAI[k] ~= nil and type(v) == type(NUMATYTI_NUSTATYMAI[k]) then nust[k] = v end
            end
        end
    end
    pritaikytiNustatymus()
end

local function issaugotiNustatymus()
    local config = getWorkingDirectory() .. "\\config"
    if not doesDirectoryExist(config) then createDirectory(config) end
    if not doesDirectoryExist(DUOMENU_APLANKAS) then createDirectory(DUOMENU_APLANKAS) end
    local f = io.open(FAILAI.nustatymai, "w")
    if f then f:write(encodeJson(nust)) f:close() end
end

ikeltiNustatymus()

---------------------------------------------------------------- PAGALBINĖS
local ZALIA   = 0x33AA33
KONST.RAUDONA = 0xFF0000

-- ltu(), bet niekada negrąžina nil
-- Derinimo žurnalas (Nustatymai, pagal nutylėjimą išjungtas). Kai įjungtas, į
-- moonloader\config\prekeiviai\zurnalai\MMMM-MM-DD.txt rašoma: scripto komandos, serverio atsakymai
-- (chatas ir langai) patikrų metu ir kelias sekundes po kiekvienos scripto komandos, statuso
-- pranešimai, patikrų pradžia ir pabaiga. Įrašai kaupiami ir kas sekundę prirašomi į failą,
-- seni (senesni nei 7 d.) failai ištrinami.
local derinimas = { APLANKAS = DUOMENU_APLANKAS .. "\\zurnalai", DIENU = 7, buferis = {}, iki = 0, patikra = nil }

-- ar dabar rašyti serverio output'ą (vyksta patikra arba ką tik išsiųsta scripto komanda)
function derinimas.aktyvus()
    return nust.zurnalas and (derinimas.patikra ~= nil or localClock() < derinimas.iki)
end

-- tekstas: UTF-8 iš scripto, cp = true - cp1257 iš serverio
function derinimas.rasyti(tekstas, cp)
    if not nust.zurnalas then return end
    tekstas = tostring(tekstas or "")
    if cp then
        local pavyko, r = pcall(u8, tekstas)
        tekstas = pavyko and r or tekstas
    end
    derinimas.buferis[#derinimas.buferis + 1] = string.format("[%s.%03d] %s", os.date("%H:%M:%S"),
        math.floor((localClock() % 1) * 1000), tekstas)
end

function derinimas.issaugoti()
    if #derinimas.buferis == 0 then return end
    for _, a in ipairs({ getWorkingDirectory() .. "\\config", DUOMENU_APLANKAS, derinimas.APLANKAS }) do
        if not doesDirectoryExist(a) then createDirectory(a) end
    end
    local f = io.open(derinimas.APLANKAS .. "\\" .. os.date("%Y-%m-%d") .. ".txt", "a")
    if not f then return end
    f:write(table.concat(derinimas.buferis, "\n"), "\n")
    f:close()
    derinimas.buferis = {}
end

-- ištrina senesnius nei 7 d. žurnalus (visus = true - visus)
function derinimas.valyti(visus)
    pcall(function()
        local riba = os.date("%Y-%m-%d", os.time() - derinimas.DIENU * 86400)
        local trinti = {}
        local h, failas = findFirstFile(derinimas.APLANKAS .. "\\*.txt")
        while failas do
            local data = failas:match("^(%d%d%d%d%-%d%d%-%d%d)%.txt$")
            if data and (visus or data < riba) then trinti[#trinti + 1] = failas end
            failas = findNextFile(h)
        end
        if h then findClose(h) end
        for _, x in ipairs(trinti) do os.remove(derinimas.APLANKAS .. "\\" .. x) end
    end)
    if visus then derinimas.buferis = {} end
end

local function saugusLtu(tekstas)
    tekstas = tostring(tekstas or "")
    local pavyko, rezultatas = pcall(ltu, tekstas)
    if pavyko and type(rezultatas) == "string" then return rezultatas end
    return (tekstas:gsub("[\x80-\xFF]+", "?"))
end

-- Visi scripto pranešimai rodomi meniu skiltyje "Statusas", ne chate
-- (chate lieka tik žinutė įkėlus scriptą; nustatymuose galima įjungti dubliavimą į chatą).
KONST.MAX_STATUSO_IRASU = 300
local statusas = {
    irasai = {},      -- { laikas = "12:34:56", tekstas = "...", tipas = "info" | "klaida" | "ispejimas" | "antraste" }
    patikra = nil,    -- { pavadinimas, pradzia = "12:34:56", t0, busena = "vyksta" | "baigta" | "nutraukta", trukme }
    naujas = nil,     -- paskutinis pranešimas apatinei juostai { tekstas, tipas, t }
    slinkti = false,  -- naujas įrašas: nuslinkti sąrašą į apačią
    perjungti = false -- prasidėjo patikra: atidaryti skiltį "Statusas"
}

local function statusoIrasas(tekstas, tipas)
    tipas = tipas or "info"
    -- tipas "serveris": serverio atsakymas scripto komandai (paslėptas chate), rodomas tik čia
    local e = { laikas = os.date("%H:%M:%S"), tekstas = tostring(tekstas or ""), tipas = tipas }
    statusas.irasai[#statusas.irasai + 1] = e
    if #statusas.irasai > KONST.MAX_STATUSO_IRASU then table.remove(statusas.irasai, 1) end
    statusas.slinkti = true
    if tipas ~= "serveris" then derinimas.rasyti("STATUSAS [" .. tipas .. "] " .. e.tekstas) end
    if tipas ~= "antraste" and tipas ~= "serveris" then
        statusas.naujas = { tekstas = e.tekstas, tipas = tipas, t = localClock() }
        if nust.chate then
            sampAddChatMessage(saugusLtu("* Prekeivių meniu - " .. e.tekstas), tipas == "ispejimas" and KONST.RAUDONA or ZALIA)
        end
    end
end

local function pranesimas(tekstas) statusoIrasas(tekstas, "info") end
local function klaida(tekstas) statusoIrasas(tekstas, "klaida") end
local function perspejimas()
    statusoIrasas("Rekomenduojama nedaryti jokių veiksmų (teleportų ar pnš.) kol vyksta patikra.", "ispejimas")
end

-- Paskutinė scripto išsiųsta komanda: jei serveris atsako "Tokios komandos nėra",
-- žinom, kuriai komandai trūksta prieigos.
local prieiga = { klaida = nil, komanda = nil, laikas = 0 }

-- Pauzė tarp komandų skaičiuojama nuo paskutinės išsiųstos komandos: jei laukėm serverio atsakymo,
-- tas laikas įsiskaičiuoja (nebesusideda pauzė + atsakymo laukimas). Kviečiama iš lua_thread.
function prieiga.pauze()
    local liko = PAUZE - (localClock() - (prieiga.laikas or 0)) * 1000
    if liko > 0 then wait(math.ceil(liko)) end
end

-- UTF-8 tekstas -> serveriui (cp1257)
local function siusti(komanda)
    derinimas.rasyti("> " .. komanda)
    derinimas.iki = math.max(derinimas.iki, localClock() + LAUKTI_ILGIAUSIAI + 2)
    prieiga.komanda, prieiga.laikas = komanda, localClock()
    sampSendChat(saugusLtu(komanda))
end

local function apkarpyti(tekstas)
    return (tekstas or ""):match("^%s*(.-)%s*$")
end

local function nuimtiSpalvas(tekstas)
    return (tostring(tekstas or ""):gsub("{%x%x%x%x%x%x}", ""))
end

local function tekst(reiksme) return reiksme ~= nil and tostring(reiksme) or "?" end

-- 427612456 -> "427.612.456"
local function formatuotiSuma(suma)
    local s = tostring(math.floor(tonumber(suma) or 0))
    local rezultatas = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
    return (rezultatas:gsub("^%.", ""))
end

-- "427.612.456" -> 427612456
local function sumaIsTeksto(tekstas)
    return tonumber((tostring(tekstas or ""):gsub("[%.,]", ""))) or 0
end

-- "2026-10-29" -> laikas (vidurdienis, kad vasaros laikas nesumaišytų dienų)
local function datosLaikas(tekstas)
    local m, men, d = apkarpyti(tekstas):match("^(%d%d%d%d)-(%d%d)-(%d%d)$")
    if not m then return nil end
    m, men, d = tonumber(m), tonumber(men), tonumber(d)
    local laikas = os.time({ year = m, month = men, day = d, hour = 12 })
    local patikra = os.date("*t", laikas)
    if patikra.year ~= m or patikra.month ~= men or patikra.day ~= d then return nil end
    return laikas
end

local function skaitytiJson(kelias)
    local f = io.open(kelias, "r")
    if not f then return nil end
    local pavyko, duomenys = pcall(decodeJson, f:read("*a"))
    f:close()
    if pavyko and type(duomenys) == "table" then return duomenys end
    return nil
end

local function rasytiJson(kelias, duomenys)
    local config = getWorkingDirectory() .. "\\config"
    if not doesDirectoryExist(config) then createDirectory(config) end
    if not doesDirectoryExist(DUOMENU_APLANKAS) then createDirectory(DUOMENU_APLANKAS) end
    local f = io.open(kelias, "w")
    if not f then return false end
    f:write(encodeJson(duomenys))
    f:close()
    return true
end

---------------------------------------------------------------- BŪSENA
local uzimtas = false
-- vykstančio veiksmo eiga, rodoma lange
local eiga = { tekstas = nil, dabar = 0, viso = 0 }

-- rodytiStatusa: atidaryti skiltį "Statusas" (ilgoms patikroms)
local function pradetiEiga(tekstas, viso, rodytiStatusa)
    eiga.tekstas, eiga.dabar, eiga.viso = tekstas, 0, viso
    statusas.patikra = { pavadinimas = tekstas, pradzia = os.date("%H:%M:%S"), t0 = localClock(), busena = "vyksta" }
    derinimas.patikra = tekstas
    derinimas.rasyti("========== PRADŽIA: " .. tekstas .. " ==========")
    statusoIrasas(tekstas, "antraste")
    if rodytiStatusa then statusas.perjungti = true end
end

-- Ilgai patikrai (> 120 s) - vienas linksmas perspėjimas. Kviečiama su įvertinimu patikros pradžioje
-- ir kas sekundę iš main() (be įvertinimo - kai patikra jau tiek trunka).
KONST.KAVOS_RIBA = 120
function statusas.kava(sekundziu)
    local p = statusas.patikra
    if not p or p.busena ~= "vyksta" or p.kava then return end
    if (sekundziu or (localClock() - p.t0)) > KONST.KAVOS_RIBA then
        p.kava = true
        statusoIrasas("Geriau kavos eik pasiimt... užtruksim...", "info")
    end
end

-- busena: "baigta" (numatyta) arba "nutraukta"
local function baigtiEiga(busena)
    eiga.tekstas, eiga.dabar, eiga.viso = nil, 0, 0
    local p = statusas.patikra
    if p and p.busena == "vyksta" then
        p.busena = busena or "baigta"
        p.trukme = localClock() - p.t0
        derinimas.rasyti(string.format("========== PABAIGA: %s - %s, %.1f s ==========", p.pavadinimas, p.busena, p.trukme))
    end
    derinimas.patikra = nil
    derinimas.iki = localClock() + 3   -- dar kelias sekundes rašom vėluojančius atsakymus
end

---------------------------------------------------------------- ATSITIKTINIAI DUOMENYS (Dev režimui)
local VARDAI = {
    "Jonas", "Tomas", "Lukas", "Mantas", "Paulius", "Rokas", "Dovydas", "Matas",
    "Karolis", "Domas", "Ignas", "Arnas", "Deividas", "Gytis", "Edvinas", "Justas",
}
local PAVARDES = {
    "Petraitis", "Kazlauskas", "Jankauskas", "Butkus", "Paulauskas", "Urbonas",
    "Navickas", "Rimkus", "Silver", "Adams", "Bayern", "Capela", "Vendetta", "Huawei",
    "Rule", "Shot",
}

---------------------------------------------------------------- RINKIMO BŪSENA (hookams)
local rinkimas = {
    pardavimai = nil,   -- { irasai, matyti, puslapiai, paskutinis, baigta } kol renkami /visipardavimai puslapiai
    darbuotojai = nil,  -- { eilutes = {}, paskutine, langas } kol laukiama /visidarbuotojai <data>
}

KONST.TOKIOS_KOMANDOS_NERA = ltu("Tokios komandos nėra")

---------------------------------------------------------------- PREKEIVIŲ PARDAVIMAI (/visipardavimai)
-- Serverio langas „Paskutiniai pardavimai“ (po 20 eilučių, mygtukas „Toliau“), serveris saugo 7 dienas:
--   "1. [2026-11-29 17:13:01] Pardavejas pardavė Sniper Rifle su 100 kulkų už 40.000€ žaidėjui Pirkejas[P] (237405 XP)"
-- Pirkėjo nicko gale: [N] - nalogas, [P] - paslaugos, [N][P] - nalogas + paslaugos (nalogo kainos).
-- Kiekviena kaina palyginama su kainoraščiu. Vielos už 20.000€ (bendradarbiui) ir paketai nežymimi.
local pardavimai = {
    duomenys = nil,      -- { irasai = {...}, gauta, puslapiai, atsitiktiniai }
    kraunama = false, klaida = nil, matomas = false,
    paieska = new.char[32](), tikBlogi = new.bool(false), rodytiKainorasti = false,
    PUSLAPIU_RIBA = 300, PAUZE_MS = 250,

    -- kainos: { iprasta, paslaugu, nalogo } (nil = nalogui neparduodama)
    VIELA = { 300000, 150000, 500000 }, VIELA_BENDRADARBIUI = 20000,
    NARKOTIKAI = {
        zole     = { pav = "Žolė",     vnt = "g",  kainos = { 400, 200, 800 } },
        heroinas = { pav = "Heroinas", vnt = "mg", kainos = { 500, 250, 1000 } },
        kokainas = { pav = "Kokainas", vnt = "mg", kainos = { 300, 150, 600 } },
    },
    -- ginklai: kulka = kaina už kulką; kitaip - už vienetą; pakuote = { kiek kulkų, kaina } (mažiausiai tiek)
    -- paslaugų kainos ginklams tokios pat kaip įprastos
    GINKLAI = {
        baseballbat   = { pav = "Beisbolo lazda", kainos = { 20000, 20000, 40000 } },
        golfclub      = { pav = "Golfo lazda",    kainos = { 20000, 20000, 40000 } },
        katana        = { pav = "Katana",         kainos = { 30000, 30000, 60000 } },
        colt45        = { pav = "Colt",           kulka = true, kainos = { 100, 100, 200 } },
        silenced9mm   = { pav = "Silenced Pistol", kulka = true, kainos = { 200, 200, 400 } },
        deserteagle   = { pav = "Desert Eagle",   kulka = true, kainos = { 300, 300, 600 } },
        shotgun       = { pav = "Shotgun",        kulka = true, kainos = { 300, 300, 600 } },
        ak47          = { pav = "AK-47",          kulka = true, kainos = { 300, 300, 600 } },
        sniperrifle   = { pav = "Sniper Rifle",   kulka = true, kainos = { 400, 400, 800 } },
        tec9          = { pav = "Tec-9",          kulka = true, kainos = { 400, 400, 800 } },
        brassknuckles = { pav = "Brass Knuckles", kainos = { 60000, 60000 } },
        shovel        = { pav = "Shovel",         kainos = { 60000, 60000 } },
        cane          = { pav = "Cane",           kainos = { 60000, 60000 } },
        purpledildo   = { pav = "Purple Dildo",   kainos = { 60000, 60000 } },
        dildo         = { pav = "Dildo",          kainos = { 60000, 60000 } },
        vibrator      = { pav = "Vibrator",       kainos = { 60000, 60000 } },
        nitestick     = { pav = "Nite Stick",     kainos = { 60000, 60000 } },
        poolcue       = { pav = "Pool Cue",       kainos = { 60000, 60000 } },
        flowers       = { pav = "Flowers",        kainos = { 10000, 10000, 20000 } },
        fireextinguisher = { pav = "Fire Extinguisher", pakuote = 1000, kainos = { 400000, 400000 } },
        spraycan      = { pav = "Spraycan",       pakuote = 500, kainos = { 300000, 300000 } },
    },
    -- kiti to paties ginklo pavadinimai (be tarpų, mažosiomis)
    SINONIMAI = {
        baseball = "baseballbat", bat = "baseballbat", beisbololazda = "baseballbat",
        golf = "golfclub", golfolazda = "golfclub",
        colt = "colt45", pistol = "colt45", ["9mm"] = "colt45",
        silencedpistol = "silenced9mm", silenced = "silenced9mm",
        deagle = "deserteagle", ak = "ak47", tec = "tec9", sniper = "sniperrifle",
        brassknuckle = "brassknuckles", knuckles = "brassknuckles",
        nightstick = "nitestick", poolcues = "poolcue", flower = "flowers",
        extinguisher = "fireextinguisher", spray = "spraycan",
    },
    LYGIAI = { "įprasta", "paslaugų", "nalogo" },
}

-- "Vardas_Pavarde[N][P]" -> "Vardas_Pavarde", "[N][P]", lygis (1 įprasta, 2 paslaugos, 3 nalogas)
function pardavimai.pirkejoLygis(nickas)
    -- žymės nuimamos nuo galo po vieną (Lua šablonai neleidžia kartoti grupės)
    local vardas, zymes = tostring(nickas or ""), ""
    while true do
        local pries, zyme = vardas:match("^(.-)(%[[NnPp]%])$")
        if not pries then break end
        vardas, zymes = pries, zyme:upper() .. zymes
    end
    if zymes:find("[N]", 1, true) then return vardas, zymes, 3 end
    if zymes:find("[P]", 1, true) then return vardas, zymes, 2 end
    return vardas, zymes, 1
end

-- prekė -> kokia turėtų būti kaina. Grąžina { tikimasi, busena, pastaba }:
--   busena: "gerai" | "pigiau" | "brangiau" | "neparduodama" | "per_mazai" | "praleista" | "nezinoma"
function pardavimai.ivertinti(e)
    local P = pardavimai
    local preke, mazos = e.preke, e.preke:lower()
    local L = e.lygis
    local function palyginti(tikimasi, pastaba)
        if e.suma == tikimasi then return { tikimasi = tikimasi, busena = "gerai", pastaba = pastaba } end
        return { tikimasi = tikimasi, busena = e.suma < tikimasi and "pigiau" or "brangiau", pastaba = pastaba }
    end
    local lygioTekstas = P.LYGIAI[L] .. " kaina"

    -- paketai nežymimi
    if mazos:find("^paket") then return { busena = "praleista", pastaba = "paketas" } end

    -- viela
    if mazos:find("^viel") then
        if e.suma == P.VIELA_BENDRADARBIUI then return { busena = "praleista", pastaba = "viela bendradarbiui" } end
        return palyginti(P.VIELA[L], lygioTekstas)
    end

    -- narkotikai: kiekis - pirmas skaičius prekės pavadinime
    for raktas, n in pairs(P.NARKOTIKAI) do
        local rasta
        if raktas == "zole" then          -- žolė, Žolės, zole (lower() lietuviškų raidžių nekeičia)
            rasta = mazos:find("žol", 1, true) or preke:find("Žol", 1, true) or mazos:find("^zol") or mazos:find("%szol")
        else
            rasta = mazos:find(raktas:sub(1, 5), 1, true)                    -- "heroi", "kokai"
        end
        if rasta then
            local kiekis = tonumber(((preke:match("(%d+[%.,]?%d*)") or ""):gsub(",", ".")))
            if not kiekis then return { busena = "nezinoma", pastaba = n.pav .. ": neatpažintas kiekis" } end
            return palyginti(math.floor(kiekis * n.kainos[L] + 0.5),
                string.format("%s: %s %s × %s € (%s)", n.pav, tostring(kiekis), n.vnt, formatuotiSuma(n.kainos[L]), lygioTekstas))
        end
    end

    -- ginklai: "Sniper Rifle su 100 kulkų", "Katana su 1 kulkų"
    local pavadinimas, kulkos = preke:match("^(.-)%s+su%s+(%d+)%s+kulk")
    pavadinimas, kulkos = pavadinimas or preke, tonumber(kulkos)
    local raktas = pavadinimas:lower():gsub("[^%w]", "")
    raktas = P.SINONIMAI[raktas] or raktas
    local g = P.GINKLAI[raktas]
    if not g then return { busena = "nezinoma", pastaba = "nėra kainoraštyje" } end
    local kaina = g.kainos[L]
    if not kaina then return { busena = "neparduodama", pastaba = g.pav .. " nalogui neparduodama" } end
    if g.kulka then
        if not kulkos then return { busena = "nezinoma", pastaba = g.pav .. ": nežinomas kulkų kiekis" } end
        return palyginti(kulkos * kaina, string.format("%s: %d kulkų × %s € (%s)", g.pav, kulkos, formatuotiSuma(kaina), lygioTekstas))
    end
    if g.pakuote then
        kulkos = kulkos or 0
        if kulkos < g.pakuote then
            return { busena = "per_mazai", pastaba = string.format("%s: mažiausiai %d kulkų (parduota %d)", g.pav, g.pakuote, kulkos) }
        end
        return palyginti(math.floor(kulkos / g.pakuote * kaina + 0.5),
            string.format("%s: %s € / %d kulkų (%s)", g.pav, formatuotiSuma(kaina), g.pakuote, lygioTekstas))
    end
    return palyginti(kaina, g.pav .. " (" .. lygioTekstas .. ")")
end

function pardavimai.blogas(e)
    return e.busena == "pigiau" or e.busena == "brangiau" or e.busena == "neparduodama" or e.busena == "per_mazai"
end

-- viena lango eilutė (cp1257) -> įrašas arba nil
function pardavimai.atpazintiEilute(eilute)
    local pavyko, u = pcall(u8, nuimtiSpalvas(eilute))
    local e = apkarpyti(pavyko and u or nuimtiSpalvas(eilute))
    local nr, data, pardavejas, preke, suma, pirkejas, xp =
        e:match("^(%d+)%.%s*%[(%d%d%d%d%-%d%d%-%d%d%s+%d%d:%d%d:%d%d)%]%s*(%S+)%s+pardavė%s+(.-)%s+už%s+([%d%.,]+)%S*%s+žaidėjui%s+(%S+)%s*(.*)$")
    if not nr then return nil end
    local vardas, zymes, lygis = pardavimai.pirkejoLygis(pirkejas)
    local r = { nr = tonumber(nr), data = data, pardavejas = pardavejas, preke = apkarpyti(preke),
        suma = sumaIsTeksto(suma), pirkejas = vardas, zymes = zymes, lygis = lygis,
        xp = tonumber((xp or ""):match("%(%s*(%d+)%s*XP")), eilute = (e:gsub("^%d+%.%s*", "")) }
    local v = pardavimai.ivertinti(r)
    r.tikimasi, r.busena, r.pastaba = v.tikimasi, v.busena, v.pastaba
    return r
end

-- iš onShowDialog: vienas puslapis; grąžina, kiek naujų įrašų pridėta
-- (pagal turinį, ne pagal numerį: kol verčiami puslapiai, atsiradus naujam pardavimui visi
--  numeriai pasislenka per vieną, ir tas pats pardavimas kitame puslapyje būna kitu numeriu)
function pardavimai.puslapis(r, tekstas)
    local nauju = 0
    for eilute in (tostring(tekstas or "") .. "\n"):gmatch("(.-)\n") do
        local e = pardavimai.atpazintiEilute(eilute)
        local raktas = e and table.concat({ e.data, e.pardavejas, e.preke, e.suma, e.pirkejas, e.zymes, tostring(e.xp) }, "|")
        if e and not r.matyti[raktas] then
            r.matyti[raktas] = true
            r.irasai[#r.irasai + 1] = e
            nauju = nauju + 1
        end
    end
    return nauju
end

-- onShowDialog dalis: perima „Paskutiniai pardavimai“ langą, kol renkama
function pardavimai.langas(id, antraste, mygtukas1, mygtukas2, tekstas)
    local r = rinkimas.pardavimai
    if not r or not tostring(antraste):lower():find("pardavim", 1, true) then return nil end
    local nauju = pardavimai.puslapis(r, tekstas)
    r.puslapiai, r.paskutinis = r.puslapiai + 1, localClock()
    -- kuris mygtukas „Toliau“: 1 mygtukas = 1, 2 mygtukas = 0
    local toliau
    if tostring(mygtukas1):find("Toliau", 1, true) then toliau = 1
    elseif tostring(mygtukas2):find("Toliau", 1, true) then toliau = 0 end
    if toliau and nauju > 0 and r.puslapiai < pardavimai.PUSLAPIU_RIBA and not r.stabdyti then
        lua_thread.create(function()
            wait(pardavimai.PAUZE_MS)
            r.paskutinis = localClock()
            sampSendDialogResponse(id, toliau, 0, "")
        end)
    else
        local uzdaryti = toliau == 1 and 0 or (toliau == 0 and 1 or 0)
        lua_thread.create(function() wait(0) sampSendDialogResponse(id, uzdaryti, 0, "") end)
        r.baigta = true
    end
    return false
end

-- Dev režimui
function pardavimai.atsitiktiniai()
    local PREKES = {
        { "vielą", 20000 }, { "vielą", 300000 }, { "vielą", 150000 }, { "vielą", 500000 }, { "vielą", 200000 },
        { "paketą Shadow Arsenal", 45000 }, { "paketą Reporteriai", 225000 },
        { "Desert Eagle su 100 kulkų", 30000 }, { "Desert Eagle su 100 kulkų", 60000 }, { "AK47 su 200 kulkų", 60000 },
        { "Sniper Rifle su 100 kulkų", 40000 }, { "Shotgun su 100 kulkų", 25000 }, { "Katana su 1 kulkų", 30000 },
        { "Katana su 1 kulkų", 60000 }, { "Brass Knuckles su 1 kulkų", 60000 }, { "Flowers su 1 kulkų", 10000 },
        { "Fire Extinguisher su 500 kulkų", 200000 }, { "Spraycan su 500 kulkų", 300000 },
        { "Žolė 50 g", 20000 }, { "Kokainas 100 mg", 30000 },
    }
    local ZYMES = { "", "", "", "[P]", "[N]", "[N][P]" }
    local r = { irasai = {}, gauta = os.date("%Y-%m-%d %H:%M"), puslapiai = 0, atsitiktiniai = true }
    local laikas = os.time()
    local pardavejai = {}
    for i = 1, 5 do pardavejai[i] = VARDAI[math.random(#VARDAI)] .. "_" .. PAVARDES[math.random(#PAVARDES)] end
    for nr = 1, math.random(40, 90) do
        laikas = laikas - math.random(60, 10000)
        local p = PREKES[math.random(#PREKES)]
        local eilute = string.format("%d. [%s] %s pardavė %s už %s€ žaidėjui %s%s (%d XP)", nr,
            os.date("%Y-%m-%d %H:%M:%S", laikas), pardavejai[math.random(#pardavejai)], p[1], formatuotiSuma(p[2]),
            VARDAI[math.random(#VARDAI)] .. "_" .. PAVARDES[math.random(#PAVARDES)], ZYMES[math.random(#ZYMES)],
            math.random(10000, 6000000))
        local e = pardavimai.atpazintiEilute(saugusLtu(eilute))
        if e then r.irasai[#r.irasai + 1] = e end
    end
    r.puslapiai = math.ceil(#r.irasai / 20)
    return r
end

function pardavimai.atnaujinti()
    local P = pardavimai
    if uzimtas or rinkimas.pardavimai then
        klaida("Palauk, kol baigsis ankstesnis veiksmas.") return
    end
    P.kraunama, P.klaida = true, nil
    prieiga.klaida = nil
    local r = { irasai = {}, matyti = {}, puslapiai = 0, paskutinis = localClock() }
    rinkimas.pardavimai = r
    siusti(KOMANDOS.pardavimai)
    lua_thread.create(function()
        -- laukiam, kol ateis visi puslapiai (po kiekvieno puslapio laikas skaičiuojamas iš naujo)
        while rinkimas.pardavimai == r and not r.baigta and not prieiga.klaida
                and localClock() - r.paskutinis < LAUKTI_ILGIAUSIAI + 2 do
            wait(100)
        end
        if rinkimas.pardavimai == r then rinkimas.pardavimai = nil end
        P.kraunama = false
        if prieiga.klaida then
            P.klaida = "Neturi prieigos prie " .. KOMANDOS.pardavimai .. "."
        elseif r.puslapiai > 0 then
            -- naujausi viršuje (kaip serverio lange)
            table.sort(r.irasai, function(a, b)
                if a.data ~= b.data then return a.data > b.data end
                return a.nr < b.nr
            end)
            P.duomenys = { irasai = r.irasai, gauta = os.date("%Y-%m-%d %H:%M"), puslapiai = r.puslapiai, laikas = os.time() }
            local blogu = 0
            for _, e in ipairs(r.irasai) do if P.blogas(e) then blogu = blogu + 1 end end
            pranesimas(string.format("Pardavimai: %d įrašų (%d psl.), blogų kainų: %d.", #r.irasai, r.puslapiai, blogu))
        else
            P.klaida = "Negautas atsakymas į " .. KOMANDOS.pardavimai .. "."
            klaida(P.klaida)
        end
    end)
end

---------------------------------------------------------------- PLIUSAI (/visidarbuotojai <data>)
-- Kiekvienai laikotarpio dienai: /visidarbuotojai <data>. Praeitos dienos eilutė:
--   "1. Pauliux_Sauliuxx Prisijungė 2026-12-01 19:48 | Šiandien 847 847min | Iškvietimai 0 | Pardavimai 1 | D. p. 300.000€"
--   "Šiandien A Bmin": A - iš viso pražaista, B - su darbine uniforma. Nickas gali būti su "[10]" gale.
-- Pliusai skaičiuojami kiekvienai dienai atskirai ir sudedami:
--   kas 2 iškvietimai - 1, kas 3 pardavimai - 1, kas 100 min su uniforma - 1, bet minutės skaičiuojamos
--   tik tą dieną, kai surinko bent 2 iškvietimus ARBA 3 pardavimus.
local pliusai = {
    duomenys = nil,       -- { datos = {...}, darbuotojai = { {nickas, dienos = { [data] = d }} }, neatsake = {data = true}, gauta, atsitiktiniai }
    vyksta = nil,         -- kol renkama: { datos, dabar }
    stabdyti = false, klaida = nil,
    nuo = new.char[16](), iki = new.char[16](), paieska = new.char[32](),
    isskleista = {},      -- nickas -> true (rodomos dienos)
    ISKV = 2, PARD = 3, MIN = 100, MAX_DIENU = 31,
}

-- viena eilutė (cp1257, iš chato ar lango) -> { nickas, viso, uniforma, iskv, pard, dp } arba nil
function pliusai.eilute(tekstas)
    local pavyko, u = pcall(u8, nuimtiSpalvas(tekstas))
    local t = apkarpyti(pavyko and u or nuimtiSpalvas(tekstas))
    local nickas, likutis = t:match("^%d+%.%s+(%S+)%s+Prisijungė%s+(.*)$")
    if not nickas then return nil end
    nickas = nickas:gsub("%[%d+%]$", "")
    local d = { nickas = nickas }
    local a, b = likutis:match("Šiandien%s+(%d+)%s+(%d+)%s*min")
    if a then
        d.viso, d.uniforma = tonumber(a), tonumber(b)
    else
        -- šiandienos formatas: vienas skaičius ("Šiandien 48min") - uniformos minučių serveris neatskiria
        local x = likutis:match("Šiandien%s+(%d+)%s*min")
        if x then d.viso, d.uniforma, d.vienasSkaicius = tonumber(x), tonumber(x), true end
    end
    d.iskv = tonumber(likutis:match("Iškvietimai%s+(%d+)")) or 0
    d.pard = tonumber(likutis:match("Pardavimai%s+(%d+)")) or 0
    local dp = likutis:match("D%.%s*p%.%s*([%d%.,]*)")
    d.dp = dp and sumaIsTeksto(dp) or nil
    d.uniforma, d.viso = d.uniforma or 0, d.viso or 0
    return d
end

-- vienos dienos pliusai: iškvietimai, pardavimai, minutės, ar minutės skaičiuotos
function pliusai.dienos(d)
    local P = pliusai
    local pi, pp = math.floor(d.iskv / P.ISKV), math.floor(d.pard / P.PARD)
    local tinka = d.iskv >= P.ISKV or d.pard >= P.PARD
    local pm = tinka and math.floor(d.uniforma / P.MIN) or 0
    return pi, pp, pm, tinka
end

-- darbuotojo sumos per laikotarpį
function pliusai.sumos(x, datos)
    local s = { iskv = 0, pard = 0, uniforma = 0, viso = 0, pi = 0, pp = 0, pm = 0, dienu = 0, dp = 0 }
    for _, data in ipairs(datos) do
        local d = x.dienos[data]
        if d then
            local pi, pp, pm = pliusai.dienos(d)
            s.iskv, s.pard, s.uniforma, s.viso = s.iskv + d.iskv, s.pard + d.pard, s.uniforma + d.uniforma, s.viso + d.viso
            s.pi, s.pp, s.pm, s.dp = s.pi + pi, s.pp + pp, s.pm + pm, s.dp + (d.dp or 0)
            if d.viso > 0 or d.iskv > 0 or d.pard > 0 then s.dienu = s.dienu + 1 end
        end
    end
    s.is = s.pi + s.pp + s.pm
    return s
end

-- dienų sąrašas "nuo".."iki" (MMMM-MM-DD) arba nil, klaida
function pliusai.datos(nuoT, ikiT)
    local nuo, iki = datosLaikas(nuoT or ""), datosLaikas(ikiT or "")
    if not nuo then return nil, "Netinkama pradžios data. Formatas MMMM-MM-DD." end
    if not iki then return nil, "Netinkama pabaigos data. Formatas MMMM-MM-DD." end
    if nuo > datosLaikas(os.date(DATOS_FORMATAS)) then return nil, "Pradžios data negali būti ateityje." end
    if iki < nuo then return nil, "Pabaigos data negali būti ankstesnė už pradžios." end
    local dienu = math.floor((iki - nuo) / 86400 + 0.5) + 1
    if dienu > pliusai.MAX_DIENU then return nil, string.format("Daugiausia %d dienų vienu kartu.", pliusai.MAX_DIENU) end
    local datos = {}
    for i = 0, dienu - 1 do datos[#datos + 1] = os.date(DATOS_FORMATAS, nuo + i * 86400) end
    return datos
end

-- surinktos dienos eilutės -> P.duomenys
local function pliusuIrasyti(R, data, eilutes)
    for _, d in ipairs(eilutes) do
        local x = R.pagalNicka[d.nickas:lower()]
        if not x then
            x = { nickas = d.nickas, dienos = {} }
            R.pagalNicka[d.nickas:lower()] = x
            R.darbuotojai[#R.darbuotojai + 1] = x
        end
        x.dienos[data] = d
    end
end

-- vienos dienos /visidarbuotojai <data> (kviečiama iš lua_thread): eilutės arba nil, kai nėra prieigos
function pliusai.diena(data)
    prieiga.pauze()
    local pradzia = localClock()
    rinkimas.darbuotojai = { eilutes = {}, paskutine = pradzia }
    siusti(string.format(KOMANDOS.visidarbuotojai, data))
    while true do
        wait(100)
        local r, dabar = rinkimas.darbuotojai, localClock()
        -- langas ateina po visų chato eilučių, tad tai pabaigos ženklas
        if r.langas or (#r.eilutes > 0 and dabar - r.paskutine >= 0.6)
                or (#r.eilutes == 0 and dabar - pradzia >= LAUKTI_ILGIAUSIAI + 1) or prieiga.klaida then
            break
        end
    end
    local r = rinkimas.darbuotojai
    rinkimas.darbuotojai = nil
    if prieiga.klaida then return nil end
    -- langas turi pilnas eilutes (chate jos gali būti nukirptos), tad jei jis atėjo - imam iš jo
    local eilutes = r.eilutes
    if r.langas then
        local isLango = {}
        for eil in (tostring(r.langas) .. "\n"):gmatch("(.-)\n") do
            local d = pliusai.eilute(eil)
            if d then isLango[#isLango + 1] = d end
        end
        if #isLango > 0 then eilutes = isLango end
    end
    return eilutes
end

function pliusai.tikrinti(nuoT, ikiT)
    local P = pliusai
    local datos, kl = P.datos(nuoT, ikiT)
    P.klaida = kl
    if not datos then return end
    if uzimtas or rinkimas.pardavimai then klaida("Palauk, kol baigsis ankstesnis veiksmas.") return end
    uzimtas, P.stabdyti = true, false
    pradetiEiga("Pliusai " .. datos[1] .. (#datos > 1 and (" - " .. datos[#datos]) or ""), #datos, false)   -- lieka savo skiltyje
    prieiga.klaida = nil
    local R = { datos = datos, darbuotojai = {}, pagalNicka = {}, neatsake = {} }
    P.vyksta = { R = R, dabar = 0 }
    lua_thread.create(function()
        for i, data in ipairs(datos) do
            if P.stabdyti then break end
            eiga.dabar, eiga.tekstas = i - 1, "Pliusai: /visidarbuotojai " .. data
            P.vyksta.dabar = i - 1
            local eilutes = P.diena(data)
            if not eilutes then
                P.vyksta, uzimtas = nil, false
                P.klaida = "Neturi prieigos prie " .. (tostring(prieiga.klaida):match("^(/%S+)") or tostring(prieiga.klaida)) .. " (reikia būti prekeivių direktoriumi ar pavaduotoju)."
                baigtiEiga("nutraukta")
                return
            end
            if #eilutes == 0 then R.neatsake[data] = true end
            pliusuIrasyti(R, data, eilutes)
            P.vyksta.dabar = i
        end
        R.gauta, R.sustabdyta = os.date("%Y-%m-%d %H:%M"), P.stabdyti
        R.pagalNicka = nil
        P.duomenys, P.vyksta = R, nil
        rasytiJson(FAILAI.pliusai, R)
        local viso = 0
        for _, x in ipairs(R.darbuotojai) do viso = viso + P.sumos(x, datos).is end
        pranesimas(string.format("Pliusai %s%s: %d darbuotojų, iš viso %d pliusų%s.", datos[1],
            #datos > 1 and (" - " .. datos[#datos]) or "", #R.darbuotojai, viso, P.stabdyti and " (sustabdyta)" or ""))
        uzimtas = false
        baigtiEiga(P.stabdyti and "nutraukta" or nil)
    end)
end

-- Dev režimui
function pliusai.atsitiktiniai(datos)
    local R = { datos = datos, darbuotojai = {}, neatsake = {}, gauta = os.date("%Y-%m-%d %H:%M"), atsitiktiniai = true }
    for _ = 1, math.random(8, 16) do
        local x = { nickas = VARDAI[math.random(#VARDAI)] .. "_" .. PAVARDES[math.random(#PAVARDES)], dienos = {} }
        for _, data in ipairs(datos) do
            if math.random() < 0.7 then
                local viso = math.random(0, 600)
                x.dienos[data] = { nickas = x.nickas, viso = viso, uniforma = math.random() < 0.3 and 0 or math.random(0, viso),
                    iskv = math.random() < 0.6 and 0 or math.random(0, 7), pard = math.random() < 0.5 and 0 or math.random(0, 12),
                    dp = math.random(0, 40) * 50000 }
            end
        end
        R.darbuotojai[#R.darbuotojai + 1] = x
    end
    return R
end

---------------------------------------------------------------- DIREKTORIAUS ŽINUTĖS (/dzinute, /dzinute2)
-- Serverio eiga: /dzinute -> langas "Atnaujinta ..." [Keisti] -> sąrašas "Direktoriaus žinutės"
-- ("1. tekstas", ..., "13. nėra") -> pasirinkus eilutę [Redaguoti] -> įvedimo langas (visa eilutė iš naujo).
-- /dzinute2 tas pats, tik sąrašo viršuje "Žinutė nuo <rangas> rango" -> rangų sąrašas, nuo kurio leidžiama žiūrėti.
-- Scriptas tuos langus pereina pats (jų nerodo): nuskaito eilutes su spalvų kodais, o išsaugant
-- kiekvienai pakeistai eilutei paspaudžia Redaguoti ir įveda naują tekstą.
local dzinutes = {
    laukiama = nil,     -- kol scriptas vaikšto po langus: { eile = { dialogai } }
    { id = "dzinute",  komanda = "/dzinute",  pavadinimas = "/dzinute", rodytiPerziura = new.bool(true) },
    { id = "dzinute2", komanda = "/dzinute2", pavadinimas = "/dzinute2", suRangu = true, rodytiPerziura = new.bool(true) },
    TUSCIA = "nėra", BUFERIS = 512,
    MAX_ILGIS = 128,    -- SA-MP įvedimo lauko riba (cp1257 simboliais, su spalvų kodais); ilgesnę serveris ištrina
    MAX_VERSIJU = 20,
    istorija = {},      -- [id] = { {laikas, eilutes = {tekstai}, rangas} } naujausia pirma (išsaugoma faile)
}
-- kiekvienai: eilutes = { {nr, idx (sąrašo eilutė), tekstas (UTF-8 su {RRGGBB}), buf} }, rangai, rangas,
-- rangoIdx, gauta, klaida, perziura (lango "Atnaujinta" tekstas), info (įvedimo lango tekstas), skiriasi

-- cp1257 -> UTF-8
local function dzU8(t)
    local pavyko, r = pcall(u8, tostring(t or ""))
    return pavyko and r or tostring(t or "")
end

-- sąrašo lango tekstas -> { eilutes = {nr, idx, tekstas, zalias}, rangoIdx, rangas }
function dzinutes.isskaidyti(tekstas)
    local r = { eilutes = {}, visos = {} }
    local idx = -1
    for eil in (tostring(tekstas) .. "\n"):gmatch("(.-)\n") do
        eil = eil:gsub("\r$", "")
        idx = idx + 1
        local u = dzU8(eil)
        r.visos[idx] = eil
        local svarus = apkarpyti(nuimtiSpalvas(u))
        local nr, likutis = u:match("^(%d+)%. (.*)$")
        if not nr then nr, likutis = u:match("^{%x%x%x%x%x%x}(%d+)%. (.*)$") end
        local rangas = svarus:match("^Žinutė nuo (.-) rango")
        if rangas then
            r.rangoIdx, r.rangas = idx, rangas
        elseif nr then
            if apkarpyti(nuimtiSpalvas(likutis)) == dzinutes.TUSCIA then likutis = "" end
            r.eilutes[#r.eilutes + 1] = { nr = tonumber(nr), idx = idx, tekstas = likutis }
        end
    end
    return r
end

-- rangų lango tekstas -> { {idx, pavadinimas (be spalvų), tekstas} }
function dzinutes.rangai(tekstas)
    local r, idx = {}, -1
    for eil in (tostring(tekstas) .. "\n"):gmatch("(.-)\n") do
        idx = idx + 1
        r[#r + 1] = { idx = idx, pavadinimas = apkarpyti(nuimtiSpalvas(dzU8(eil:gsub("\r$", "")))), tekstas = eil }
    end
    return r
end

-- laukia kito serverio lango (hook'as juos deda į eilę); nil - neatėjo
-- Jei serveris atsiuntė kelis langus iš eilės (pvz. sąrašas atėjo pavėlavęs ir dar kartą po komandos),
-- galioja tik paskutinis - žaidime irgi matytųsi tik jis. Todėl gavus langą trumpai palaukiam ir imam naujausią.
local function dzLaukti(sek)
    local L, t0 = dzinutes.laukiama, localClock()
    while localClock() - t0 < sek do
        if L.eile[1] then
            wait(250)
            local d
            while L.eile[1] do d = table.remove(L.eile, 1) end
            return d
        end
        if prieiga.klaida then return nil end
        wait(50)
    end
    return nil
end

local function dzAtsakyti(d, mygtukas, eilute, tekstas)
    wait(200)
    sampSendDialogResponse(d.id, mygtukas, eilute or -1, tekstas or "")
end

-- uždaro visus likusius langus (Atšaukti), kol nebeateina naujų
local function dzUzdaryti(d)
    for _ = 1, 5 do
        if not d then return end
        dzAtsakyti(d, 0)
        d = dzLaukti(1.0)
    end
end

local function dzSarasas(d)  -- ar tai žinučių sąrašas (ne rangų)
    return d and d.stilius == 2 and not d.antraste:find("nuo rango", 1, true)
end

-- atidaro žinučių sąrašą: komanda -> [Keisti] -> sąrašas; grąžina sąrašo langą arba nil, klaida
local function dzAtidaryti(Z)
    prieiga.klaida = nil
    prieiga.pauze()
    siusti(Z.komanda)
    local d = dzLaukti(LAUKTI_ILGIAUSIAI + 3)
    for _ = 1, 3 do
        if prieiga.klaida then return nil, "Neturi prieigos prie " .. Z.komanda .. "." end
        if not d then return nil, "Serveris neatsakė į " .. Z.komanda .. "." end
        if dzSarasas(d) then return d end
        if d.stilius == 0 and nuimtiSpalvas(d.m1):find("Keisti", 1, true) then
            Z.perziura = d.tekstas
            dzAtsakyti(d, 1)
            d = dzLaukti(3)
        else
            local antraste = d.antraste
            dzUzdaryti(d)
            return nil, "Netikėtas serverio langas: " .. antraste
        end
    end
    dzUzdaryti(d)
    return nil, "Nepavyko atidaryti žinučių sąrašo."
end

-- serverio būsena -> versijų istorija (jei skiriasi nuo paskutinės)
local function dzIsaugotiVersija(Z, eilutes, rangas)
    local tekstai = {}
    for i, e in ipairs(eilutes) do tekstai[i] = e.tekstas end
    local ist = dzinutes.istorija[Z.id] or {}
    dzinutes.istorija[Z.id] = ist
    local p = ist[1]
    if p and #p.eilutes == #tekstai and p.rangas == rangas then
        local tas = true
        for i, t in ipairs(tekstai) do if p.eilutes[i] ~= t then tas = false break end end
        if tas then return end
    end
    table.insert(ist, 1, { laikas = os.date("%Y-%m-%d %H:%M:%S"), eilutes = tekstai, rangas = rangas })
    while #ist > dzinutes.MAX_VERSIJU do table.remove(ist) end
    rasytiJson(FAILAI.dzinutes, dzinutes.istorija)
end

-- tekstas į eilutės laukelį (ne ilgesnis nei buferis)
local function dzIrasyti(buf, t)
    ffi.copy(buf, tostring(t or ""):sub(1, dzinutes.BUFERIS - 1))
end

-- ilgis serveriui (cp1257, su spalvų kodais)
local function dzIlgis(t)
    return #saugusLtu(t)
end

local function dzPritaikyti(Z, s)
    if not Z.dev then dzIsaugotiVersija(Z, s.eilutes, s.rangas) end
    Z.eilutes, Z.rangoIdx, Z.rangas = {}, s.rangoIdx, s.rangas
    for _, e in ipairs(s.eilutes) do
        local buf = new.char[dzinutes.BUFERIS]()
        ffi.copy(buf, e.tekstas:sub(1, dzinutes.BUFERIS - 1))
        Z.eilutes[#Z.eilutes + 1] = { nr = e.nr, idx = e.idx, tekstas = e.tekstas, buf = buf }
    end
    Z.gauta = os.date("%Y-%m-%d %H:%M:%S")
end

-- vienas veiksmas su langais lua_thread'e: uzimtas, eiga, laukiama
local function dzVeiksmas(Z, pavadinimas, f)
    if uzimtas or rinkimas.pardavimai then klaida("Palauk, kol baigsis ankstesnis veiksmas.") return end
    uzimtas, Z.klaida = true, nil
    pradetiEiga(pavadinimas, 1, false)   -- vyksta fone, meniu lieka toje pačioje skiltyje
    dzinutes.laukiama = { eile = {} }
    lua_thread.create(function()
        local pavyko, kl = pcall(f)
        if not pavyko then kl = "Klaida: " .. tostring(kl) end
        dzinutes.laukiama = nil
        Z.klaida = kl
        if kl then klaida(Z.pavadinimas .. ": " .. kl) end
        uzimtas = false
        baigtiEiga(kl and "nutraukta" or nil)
    end)
end

-- nuskaito sąrašą (ir /dzinute2 rangus); grąžina klaidą arba nil. Naudojama ir po išsaugojimo.
local function dzNuskaityti(Z)
    local d, kl = dzAtidaryti(Z)
    if not d then return kl end
    local s = dzinutes.isskaidyti(d.tekstas)
    if #s.eilutes == 0 then dzUzdaryti(d) return "Sąraše nerasta žinutės eilučių." end
    dzPritaikyti(Z, s)
    if Z.suRangu and s.rangoIdx then
        dzAtsakyti(d, 1, s.rangoIdx, s.visos[s.rangoIdx])
        local r = dzLaukti(3)
        if r and r.stilius == 2 then
            Z.rangai = dzinutes.rangai(r.tekstas)
            dzUzdaryti(r)
        else
            dzUzdaryti(r)
        end
        return nil
    end
    dzUzdaryti(d)
    return nil
end

function dzinutes.nuskaityti(Z)
    if nust.dev then
        Z.dev = true
        local pav = {
            "[ {00FF00}>{FFFFFF} ] Svarbiausia darbo informacija{00FF00}:",
            "{00FF00}•{FFFFFF} Savaitinis minimumas - surinkti 4 procentus   [nuo 2026-03-20]",
            "{00FF00}•{FFFFFF} Darbo metu į visus iškvietimus turi būti sureaguota per 20 sek.",
            "", "[ {00FF00}>{FFFFFF} ] Kita informacija{00FF00}:",
            "{FF0000}Šios savaitės (12-07/12-13) savaitės paketas - Yoyo. Nalogams negalioja.",
        }
        local s = { eilutes = {} }
        for i = 1, 20 do s.eilutes[i] = { nr = i, idx = Z.suRangu and i or i - 1, tekstas = pav[i] or "" } end
        if Z.suRangu then
            s.rangoIdx, s.rangas = 0, "Pasiuntinys"
            Z.rangai = {}
            for i, p in ipairs({ "Pasiuntinys", "Gatvės Prekeivis", "Tiekėjas", "Psichas", "Profesorius", "El Patrón", "None" }) do
                Z.rangai[i] = { idx = i - 1, pavadinimas = p, tekstas = p }
            end
        end
        dzPritaikyti(Z, s)
        Z.perziura, Z.klaida = nil, nil
        return
    end
    Z.dev = nil
    dzVeiksmas(Z, Z.pavadinimas .. ": nuskaitoma", function()
        local kl = dzNuskaityti(Z)
        if not kl then pranesimas(string.format("%s nuskaityta: %d eilučių.", Z.pavadinimas, #Z.eilutes)) end
        return kl
    end)
end

-- pakeistos eilutės: { {e, naujas} }
function dzinutes.pakeitimai(Z)
    local r = {}
    for _, e in ipairs(Z.eilutes or {}) do
        local naujas = ffi.string(e.buf)
        if naujas ~= e.tekstas then r[#r + 1] = { e = e, naujas = naujas } end
    end
    return r
end

-- išsaugo pakeistas eilutes ir (jei pasirinktas) naują rangą, tada nuskaito iš naujo ir patikrina
function dzinutes.issaugoti(Z, naujasRangas)
    local pak = dzinutes.pakeitimai(Z)
    if Z.dev then
        for _, p in ipairs(pak) do p.e.tekstas = p.naujas end
        if naujasRangas then Z.rangas = naujasRangas.pavadinimas end
        pranesimas(string.format("%s (Dev): pakeista %d eilučių.", Z.pavadinimas, #pak))
        return
    end
    dzVeiksmas(Z, string.format("%s: išsaugoma %d eil.", Z.pavadinimas, #pak), function()
        eiga.viso = #pak + (naujasRangas and 1 or 0) + 1
        local d, kl = dzAtidaryti(Z)
        if not d then return kl end
        local siusta = {}
        -- būsena prieš išsaugojimą: į istoriją ir eilučių „Buvusi“ mygtukams
        local pries = dzinutes.isskaidyti(d.tekstas)
        dzIsaugotiVersija(Z, pries.eilutes, pries.rangas)
        Z.buvusios = {}
        for _, e in ipairs(pries.eilutes) do Z.buvusios[e.nr] = e.tekstas end

        if naujasRangas then
            local s = dzinutes.isskaidyti(d.tekstas)
            if not s.rangoIdx then dzUzdaryti(d) return "Sąraše nėra rango pasirinkimo eilutės." end
            dzAtsakyti(d, 1, s.rangoIdx, s.visos[s.rangoIdx])
            local r = dzLaukti(3)
            if not (r and r.stilius == 2) then dzUzdaryti(r) return "Neatsidarė rangų sąrašas." end
            local rangai = dzinutes.rangai(r.tekstas)
            local pasirinktas = rangai[naujasRangas.idx + 1]
            dzAtsakyti(r, 1, naujasRangas.idx, pasirinktas and pasirinktas.tekstas or "")
            eiga.dabar = eiga.dabar + 1
            d = dzLaukti(2)
            if d and not dzSarasas(d) then dzUzdaryti(d) d = nil end
        end

        for i, p in ipairs(pak) do
            eiga.tekstas = string.format("%s: %d eilutė (%d / %d)", Z.pavadinimas, p.e.nr, i, #pak)
            if not dzSarasas(d) then
                d, kl = dzAtidaryti(Z)
                if not d then return kl end
            end
            local e
            -- jei vietoj įvedimo lango vėl atėjo sąrašas (pavėlavęs ankstesnis), bandom dar kartą su juo
            for _ = 1, 3 do
                local s = dzinutes.isskaidyti(d.tekstas)
                dzAtsakyti(d, 1, p.e.idx, s.visos[p.e.idx] or "")
                e = dzLaukti(3)
                if not dzSarasas(e) then break end
                derinimas.rasyti(string.format("dzinutes: po Redaguoti (%d) vėl sąrašas - kartojam", p.e.nr))
                d = e
            end
            if not e then return string.format("Paspaudus Redaguoti (%d eilutė) serveris neatidarė įvedimo lango.", p.e.nr) end
            if e.stilius ~= 1 and e.stilius ~= 3 then
                local antraste = e.antraste
                dzUzdaryti(e)
                return string.format("Paspaudus Redaguoti (%d eilutė) atsidarė netikėtas langas: %s", p.e.nr, antraste)
            end
            Z.info = apkarpyti(nuimtiSpalvas(dzU8(e.tekstas)))
            dzAtsakyti(e, 1, -1, saugusLtu(p.naujas))
            siusta[p.e.nr] = p.naujas
            eiga.dabar = eiga.dabar + 1
            -- po įvedimo serveris gali vėl parodyti sąrašą arba langą "Atnaujinta" [Keisti]
            d = dzLaukti(3)
            if d and not dzSarasas(d) then
                if d.stilius == 0 and nuimtiSpalvas(d.m1):find("Keisti", 1, true) and i < #pak then
                    dzAtsakyti(d, 1)
                    d = dzLaukti(3)
                else
                    dzUzdaryti(d)
                    d = nil
                end
            end
        end
        dzUzdaryti(d)

        -- nuskaitom iš naujo ir patikrinam, ar serveryje tikrai tai, ką įvedėm
        eiga.tekstas = Z.pavadinimas .. ": tikrinama"
        kl = dzNuskaityti(Z)
        if kl then return "Išsaugota, bet nepavyko patikrinti: " .. kl end
        Z.skiriasi = {}
        local blogu = 0
        for _, e in ipairs(Z.eilutes) do
            local s = siusta[e.nr]
            if s and apkarpyti(s) ~= apkarpyti(e.tekstas) then
                Z.skiriasi[e.nr] = s
                dzIrasyti(e.buf, s)     -- įvestas tekstas lieka laukelyje: nereikia rašyti iš naujo
                blogu = blogu + 1
            end
        end
        if blogu > 0 then
            return string.format("%d eil. serveryje skiriasi nuo įvesto teksto (pažymėtos geltonai). Įvestas tekstas "
                .. "paliktas laukelyje – pataisyk ir išsaugok dar kartą, arba spausk „Buvusi“, kad grąžintum, kas buvo prieš "
                .. "išsaugojimą.", blogu)
        end
        pranesimas(string.format("%s: išsaugota %d eil.%s", Z.pavadinimas, #pak,
            naujasRangas and (" Rangas: " .. tostring(Z.rangas) .. ".") or ""))
        return nil
    end)
end

---------------------------------------------------------------- POKALBIŲ IŠRAŠAS (/rlogas)
-- /rlogas <data> -> langas "Pokalbių išrašas 1": ~20 eilučių "[2026-12-04 23:19:56] Nickas: tekstas"
-- (naujausios viršuje), apačioje "Galima įvesti puslapio numerį:", mygtukai Toliau / Atšaukti.
-- Kiekvienai pasirinktai dienai scriptas parašo /rlogas <data> ir verčia visus tos dienos puslapius
-- (įveda kito puslapio numerį), kol pasiekia paskutinį (jame mygtukas „Atgal“ vietoj „Toliau“) ar puslapiai
-- ima kartotis; tada - kita diena.
local rlogas = {
    id = "rlogas", komanda = "/rlogas", pavadinimas = "/rlogas",
    duomenys = nil,       -- { irasai = { {data, laikas, nickas, tekstas} } (seniausi pirmi), nuo, iki, puslapiu, gauta, ... }
    vyksta = nil, stabdyti = false, klaida = nil,
    nuo = new.char[16](), iki = new.char[16](), paieska = new.char[64](), nickas = new.char[32](),
    naujiVirsuje = new.bool(false),
    MAX_PUSLAPIU = 1000,
}

-- vieno puslapio tekstas (cp1257) -> įrašai puslapio tvarka (naujausi pirmi)
function rlogas.puslapis(tekstas)
    local r = {}
    for eil in (tostring(tekstas) .. "\n"):gmatch("(.-)\n") do
        local t = apkarpyti(nuimtiSpalvas(dzU8(eil:gsub("\r$", ""))))
        local data, laikas, likutis = t:match("^%[(%d%d%d%d%-%d%d%-%d%d)%s+(%d%d:%d%d:%d%d)%]%s*(.*)$")
        if data then
            local nickas, zinute = likutis:match("^([^%s:]+):%s?(.*)$")
            r[#r + 1] = { data = data, laikas = laikas, nickas = nickas or "", tekstas = nickas and zinute or likutis }
        end
    end
    return r
end

function rlogas.eilute(e)
    return string.format("[%s %s] %s%s", e.data, e.laikas, e.nickas ~= "" and (e.nickas .. ": ") or "", e.tekstas)
end

-- vienos dienos visi puslapiai: /rlogas <data> -> "Pokalbių išrašas 1" -> įvedam 2, 3, ... kol baigiasi
-- grąžina įrašus (seniausi pirmi), puslapių skaičių, pabaigos priežastį arba nil, klaida
local function rlDiena(R, data, diena, dienu)
    prieiga.klaida = nil
    prieiga.pauze()
    siusti(string.format("%s %s", R.komanda, data))
    local d = dzLaukti(LAUKTI_ILGIAUSIAI + 3)
    local matyta, atvirkstine = {}, {}
    local puslapiu, ankstesnis, ankstesnisTekstas, pabaiga = 0, 0, nil, nil
    while true do
        if prieiga.klaida then return nil, "Neturi prieigos prie " .. R.komanda .. "." end
        if not d then pabaiga = puslapiu > 0 and "baigėsi" or "serveris nieko neparodė" break end
        -- bet koks pokalbių išrašo langas (stilius nesvarbus)
        if not (d.antraste:find("išraš", 1, true) or dzU8(d.tekstas):find("puslapio numer", 1, true)) then
            local a = d.antraste
            dzUzdaryti(d)
            d = nil
            if puslapiu == 0 then return nil, "Netikėtas serverio langas: " .. a end
            pabaiga = "baigėsi"
            break
        end
        local nr = tonumber(d.antraste:match("(%d+)%s*$"))
        if (nr and puslapiu > 0 and nr <= ankstesnis) or d.tekstas == ankstesnisTekstas then pabaiga = "baigėsi" break end
        local irasai = rlogas.puslapis(d.tekstas)
        if #irasai == 0 then pabaiga = puslapiu > 0 and "baigėsi" or "žinučių nėra" break end
        ankstesnis, ankstesnisTekstas = nr or (ankstesnis + 1), d.tekstas
        puslapiu = puslapiu + 1
        for _, e in ipairs(irasai) do
            local raktas = e.data .. e.laikas .. e.nickas .. e.tekstas
            if not matyta[raktas] then
                matyta[raktas] = true
                atvirkstine[#atvirkstine + 1] = e
            end
        end
        R.vyksta.puslapis, R.vyksta.data = puslapiu, data
        eiga.tekstas = string.format("/rlogas %s (%d / %d d.): %d psl., %d žinučių", data, diena, dienu, puslapiu, #atvirkstine)
        -- paskutiniame puslapyje vietoj „Toliau“ yra „Atgal“: jį jau surinkom, toliau nebėra
        local m1 = nuimtiSpalvas(dzU8(d.m1))
        if m1:find("Atgal", 1, true) and not m1:find("Toliau", 1, true) then pabaiga = "baigėsi" break end
        if R.stabdyti then pabaiga = "sustabdyta" break end
        if puslapiu >= R.MAX_PUSLAPIU then pabaiga = "pasiektas " .. R.MAX_PUSLAPIU .. " psl. limitas" break end
        wait(math.max(math.floor(PAUZE * 0.3), 100))
        dzAtsakyti(d, 1, -1, tostring(ankstesnis + 1))
        d = dzLaukti(LAUKTI_ILGIAUSIAI + 3)
    end
    dzUzdaryti(d)
    -- puslapiuose naujausios viršuje: apverčiam
    local irasai = {}
    for i = #atvirkstine, 1, -1 do irasai[#irasai + 1] = atvirkstine[i] end
    return irasai, puslapiu, pabaiga
end

function rlogas.skaityti(nuoT, ikiT)
    local R = rlogas
    local datos, kl = pliusai.datos(nuoT, ikiT)
    if not datos then R.klaida = kl return end
    if nust.dev then
        R.klaida, R.duomenys = nil, R.atsitiktiniai(datos[1], datos[#datos])
        return
    end
    R.stabdyti = false
    R.vyksta = { puslapis = 0, irasu = 0, diena = 0, dienu = #datos }
    dzVeiksmas(R, "/rlogas " .. datos[1] .. (#datos > 1 and (" - " .. datos[#datos]) or ""), function()
        eiga.viso = #datos
        local D = { irasai = {}, nuo = datos[1], iki = datos[#datos], puslapiu = 0, dienos = {} }
        for i, data in ipairs(datos) do
            if R.stabdyti then break end
            R.vyksta.diena, R.vyksta.puslapis = i, 0
            eiga.dabar = i - 1
            local irasai, puslapiu, pabaiga = rlDiena(R, data, i, #datos)
            if not irasai then
                R.vyksta = nil
                return puslapiu     -- klaida
            end
            for _, e in ipairs(irasai) do D.irasai[#D.irasai + 1] = e end
            D.puslapiu = D.puslapiu + puslapiu
            D.dienos[#D.dienos + 1] = { data = data, puslapiu = puslapiu, irasu = #irasai, pabaiga = pabaiga }
            R.vyksta.irasu = #D.irasai
        end
        D.gauta, D.sustabdyta = os.date("%Y-%m-%d %H:%M"), R.stabdyti or nil
        R.duomenys, R.vyksta = D, nil
        rasytiJson(FAILAI.rlogas, D)
        pranesimas(string.format("/rlogas: %d žinučių iš %d psl. (%s%s)%s.", #D.irasai, D.puslapiu, datos[1],
            #datos > 1 and (" - " .. datos[#datos]) or "", R.stabdyti and ", sustabdyta" or ""))
        return nil
    end)
    if not uzimtas then R.vyksta = nil end
end

-- Dev režimui
function rlogas.atsitiktiniai(nuoT, ikiT)
    local D = { irasai = {}, nuo = nuoT, iki = ikiT, puslapiu = 0, gauta = os.date("%Y-%m-%d %H:%M"), atsitiktiniai = true }
    local nuo, iki = datosLaikas(nuoT), datosLaikas(ikiT)
    local nickai = {}
    for i = 1, 5 do nickai[i] = VARDAI[math.random(#VARDAI)] .. "_" .. PAVARDES[math.random(#PAVARDES)] end
    local frazes = { "labas", "kur esi?", "atvažiuoju", "turiu 20 kulkų", "ok", "ačiū", "kas turi žolės?", "būsiu po 5 min", ":D" }
    for diena = nuo, iki, 86400 do
        local laikas = os.time({ year = tonumber(os.date("%Y", diena)), month = tonumber(os.date("%m", diena)),
            day = tonumber(os.date("%d", diena)), hour = 0 })
        for _ = 1, math.random(15, 60) do
            laikas = laikas + math.random(60, 1500)
            if os.date(DATOS_FORMATAS, laikas) ~= os.date(DATOS_FORMATAS, diena) then break end
            D.irasai[#D.irasai + 1] = { data = os.date(DATOS_FORMATAS, laikas), laikas = os.date("%H:%M:%S", laikas),
                nickas = nickai[math.random(#nickai)], tekstas = frazes[math.random(#frazes)] }
        end
    end
    D.puslapiu = math.ceil(#D.irasai / 20)
    return D
end

---------------------------------------------------------------- AUTOMATINIAI ATSAKYMAI RACIJOJE (reklama, respawn)
-- Kai kas nors į darbo raciją parašo raktinį žodį:
--   "{E8E1B}[racija]{EBC1F} Vardas_Pavarde: („Rangas“): reklama"
-- scriptas parašo nustatytą komandą ("reklama" -> /d <žinutė>, "respawn" -> /respawn 10).
-- Po to - cooldown (1-15 min); jei per cooldown vėl prašo, į /r parašoma, kad per greit (ne dažniau nei kas 20 s).
-- Nustatymai: nust[id], nust[id .. "Cd"], ..."Atsakyti", ..."Atsakymas", ..."Paskutine", ..."Kas".
local automatai = {
    ATSAKYMO_PAUZE = 20,    -- s, kad /r atsakymai nefloodintų
    {
        id = "reklama", zodis = "reklama", pavadinimas = "Reklama", kilm = "reklamą",
        laukas = "reklamaTekstas", lauko = "Žinutė į /d:", priesdelis = "/d ",
        tuscia = "Žinutė nenustatyta – reklama nebus siunčiama.",
    },
    {
        id = "respawn", zodis = "respawn", pavadinimas = "Respawn", kilm = "respawn",
        laukas = "respawnKomanda", lauko = "Komanda:", priesdelis = "",
        tuscia = "Komanda nenustatyta – nieko nebus siunčiama.",
    },
}
for _, A in ipairs(automatai) do
    A.zurnalas, A.paskutinisAtsakymas, A.ikelta = {}, 0, false
    A.tekstas, A.atsakymas = new.char[256](), new.char[256]()
end

-- racijos eilutė -> nickas, žinutė (UTF-8) arba nil
function automatai.racija(tekstas)
    local pavyko, u = pcall(u8, nuimtiSpalvas(tekstas))
    local t = apkarpyti(pavyko and u or nuimtiSpalvas(tekstas))
    local nickas, likutis = t:match("^%[racija%]%s*([^%s:]+):%s*(.*)$")
    if not nickas then return nil end
    -- prieš žinutę - rangas skliaustuose: ("„rawr :3“): reklama"
    local zinute = likutis:match("^%(„.-“%):%s*(.*)$") or likutis:match("^%(.-%):%s*(.*)$") or likutis
    return nickas, apkarpyti(zinute)
end

-- ar žinutė yra tik raktinis žodis ("Reklama!", "/respawn" irgi tinka)
function automatai.atitinka(A, zinute)
    return (zinute:lower():gsub("^/", ""):gsub("[%p%s]+$", "")) == A.zodis
end

function automatai.liko(A)
    return math.max(0, (nust[A.id .. "Paskutine"] or 0) + nust[A.id .. "Cd"] * 60 - os.time())
end

function automatai.laikas(s)
    if s >= 60 then return string.format("%d min %02d s", math.floor(s / 60), s % 60) end
    return string.format("%d s", s)
end

local function autoIrasas(A, nickas, veiksmas)
    table.insert(A.zurnalas, 1, { laikas = os.date("%H:%M:%S"), nickas = nickas, veiksmas = veiksmas })
    while #A.zurnalas > 30 do table.remove(A.zurnalas) end
end

-- siunčia (Dev režime - tik parodo); vėluojama, kad nebūtų siunčiama iš hook'o vidaus
local function autoSiusti(komanda)
    if nust.dev then
        pranesimas("(Dev) būtų išsiųsta: " .. komanda)
        return
    end
    lua_thread.create(function()
        wait(math.random(700, 1300))
        siusti(komanda)
    end)
end

-- komanda, kurią siųsti (arba nil, jei nenustatyta)
function automatai.komanda(A)
    local t = apkarpyti(nust[A.laukas] or "")
    if t == "" then return nil end
    return A.priesdelis .. t
end

-- nickas = kas paprašė (nil - paspaustas mygtukas arba auto skelbimas: kas = "(automatiškai)")
function automatai.siusti(A, nickas, kas)
    local k = automatai.komanda(A)
    if not k then
        klaida(A.pavadinimas .. ": " .. A.tuscia)
        autoIrasas(A, nickas or "-", "nenustatyta")
        return
    end
    kas = nickas or kas or "(rankiniu būdu)"
    nust[A.id .. "Paskutine"], nust[A.id .. "Kas"] = os.time(), kas
    nustatymaiPakeisti = true
    autoSiusti(k)
    autoIrasas(A, kas, "išsiųsta: " .. k)
    pranesimas(string.format("%s: išsiųsta %s%s. Kitas – po %d min.", A.pavadinimas, k,
        nickas and (" (paprašė " .. nickas .. ")") or "", nust[A.id .. "Cd"]))
end

local function autoTikrinti(A, nickas, zinute)
    if not nust[A.id] or not automatai.atitinka(A, zinute) then return end
    local liko = automatai.liko(A)
    if liko <= 0 then
        automatai.siusti(A, nickas)
        return
    end
    if not nust[A.id .. "Atsakyti"] then
        autoIrasas(A, nickas, "cooldown, liko " .. automatai.laikas(liko))
        return
    end
    if os.time() - A.paskutinisAtsakymas < automatai.ATSAKYMO_PAUZE then
        autoIrasas(A, nickas, "cooldown, neatsakyta (ką tik atsakyta)")
        return
    end
    A.paskutinisAtsakymas = os.time()
    local atsakymas = apkarpyti(nust[A.id .. "Atsakymas"] or "")
    if atsakymas == "" then atsakymas = NUMATYTI_NUSTATYMAI[A.id .. "Atsakymas"] end
    atsakymas = atsakymas:gsub("{liko}", automatai.laikas(liko)):gsub("{nickas}", (nickas:gsub("%%", "%%%%")))
    autoSiusti("/r " .. atsakymas)
    autoIrasas(A, nickas, "per greit, atsakyta į /r (liko " .. automatai.laikas(liko) .. ")")
end

-- auto skelbimas (iš main ciklo kas sekundę): reklama į /d kas nust.reklamaAutoMin min.
-- Laikas skaičiuojamas nuo paskutinės bet kokios reklamos (ir paprašytos racijoje), kad nesidubliuotų.
function automatai.liko2()
    return math.max(0, (nust.reklamaPaskutine or 0) + nust.reklamaAutoMin * 60 - os.time())
end

function automatai.autoSkelbimas()
    local A = automatai[1]
    if not nust.reklamaAuto or not automatai.komanda(A) or automatai.liko2() > 0 then return end
    if uzimtas or not isSampAvailable() then return end   -- kol scriptas vaikšto po langus - palaukiam
    if sampIsLocalPlayerSpawned and not sampIsLocalPlayerSpawned() then return end
    automatai.siusti(A, nil, "(automatiškai)")
end

-- iš onServerMessage
function automatai.chatas(tekstas)
    local nickas, zinute
    for _, A in ipairs(automatai) do
        if nust[A.id] then
            if not nickas then
                nickas, zinute = automatai.racija(tekstas)
                if not nickas then return end
            end
            autoTikrinti(A, nickas, zinute)
        end
    end
end

---------------------------------------------------------------- SERVERIO ATSAKYMAI
function sampev.onServerMessage(spalva, tekstas)
    if derinimas.aktyvus() then
        derinimas.rasyti(string.format("CHAT 0x%08X | %s", (tonumber(spalva) or 0) % 0x100000000, tostring(tekstas)), true)
    end
    -- kol laukiama scripto komandos atsakymo langu - įsimenam ir chato eilutes (jei serveris atsako chate)
    if dzinutes.chatas and #dzinutes.chatas < 6 then
        local pavyko, u = pcall(u8, nuimtiSpalvas(tekstas))
        dzinutes.chatas[#dzinutes.chatas + 1] = apkarpyti(pavyko and u or nuimtiSpalvas(tekstas))
    end
    -- scripto komandai serveris atsakė "Tokios komandos nėra" = nėra prieigos
    if prieiga.komanda and localClock() - prieiga.laikas < 3
            and nuimtiSpalvas(tekstas):find(KONST.TOKIOS_KOMANDOS_NERA, 1, true) then
        local komanda = prieiga.komanda:match("^(/%S+)") or prieiga.komanda
        prieiga.klaida, prieiga.komanda = komanda, nil
        statusoIrasas("Neturi prieigos prie komandos " .. komanda .. ".", "ispejimas")
        return false
    end
    -- /visidarbuotojai <data> eilutės pliusams
    if rinkimas.darbuotojai then
        local d = pliusai.eilute(tekstas)
        if d then
            local r = rinkimas.darbuotojai
            r.eilutes[#r.eilutes + 1] = d
            r.paskutine = localClock()
            if nust.slepti then return false end
        end
    end
    -- "reklama" / "respawn" racijoje
    automatai.chatas(tekstas)
end

function sampev.onShowDialog(id, stilius, antraste, mygtukas1, mygtukas2, tekstas)
    if derinimas.aktyvus() then
        derinimas.rasyti(string.format("DIALOG id=%s stilius=%s mygtukai=[%s|%s] antraštė: %s",
            tostring(id), tostring(stilius), tostring(mygtukas1), tostring(mygtukas2), tostring(antraste)), true)
        for eilute in (tostring(tekstas) .. "\n"):gmatch("(.-)\n") do
            derinimas.rasyti("    | " .. eilute, true)
        end
    end
    -- /dzinute, /dzinute2: scriptas pats vaikšto po langus, jų nerodom
    if dzinutes.laukiama then
        local L = dzinutes.laukiama
        L.eile[#L.eile + 1] = { id = id, stilius = stilius, antraste = dzU8(antraste), m1 = tostring(mygtukas1 or ""),
            m2 = tostring(mygtukas2 or ""), tekstas = tostring(tekstas or "") }
        return false
    end
    -- /visidarbuotojai <data> langas pliusų rinkimo metu: pasiimam tekstą ir neberodom
    if rinkimas.darbuotojai and (tostring(antraste):find("Darbuotojai", 1, true)
            or tostring(antraste):match("^%s*%d%d%d%d%-%d%d%-%d%d%s*$")
            or tostring(tekstas):find(ltu("Prisijungė"), 1, true)) then
        rinkimas.darbuotojai.langas = tekstas
        if nust.slepti then
            lua_thread.create(function() wait(0) sampSendDialogResponse(id, 0, 0, "") end)
            return false
        end
        return
    end
    -- /visipardavimai: puslapius renkam ir verčiam patys, serverio lango nerodom
    if rinkimas.pardavimai then
        local r = pardavimai.langas(id, antraste, mygtukas1, mygtukas2, tekstas)
        if r ~= nil then return r end
    end
end

-- Automatiniai atnaujinimai iš GitHub:
--   version.json ({"versija": "1.0.0"}) -> jei naujesnė, parsisiunčiam prekeiviai.lua į laikiną failą,
--   patikrinam, ar jis užsikrauna, pasidarom atsarginę kopiją (.bak), pakeičiam ir persikraunam.
local atnaujinimai = {
    REPO = "https://raw.githubusercontent.com/twistedwhitebranch/prkv/main/",
    -- raw.githubusercontent.com "main" po įkėlimo iki ~5 min. rodo seną turinį, todėl pirma per
    -- GitHub API sužinom paskutinio commit'o SHA ir siunčiam failus būtent iš jo
    RAW = "https://raw.githubusercontent.com/twistedwhitebranch/prkv/",
    API = "https://api.github.com/repos/twistedwhitebranch/prkv/commits/main",
    busena = nil,        -- tekstas Nustatymams
    vyksta = false,
}

-- "2.10.4" -> { 2, 10, 4 }; grąžina true, jei a naujesnė už b
function atnaujinimai.naujesne(a, b)
    local function sk(v) local r = {} for x in tostring(v or ""):gmatch("%d+") do r[#r + 1] = tonumber(x) end return r end
    local x, y = sk(a), sk(b)
    for i = 1, math.max(#x, #y) do
        if (x[i] or 0) ~= (y[i] or 0) then return (x[i] or 0) > (y[i] or 0) end
    end
    return false
end

-- parsisiunčia failą; grąžina true, jei pavyko (laukia ne ilgiau kaip 20 s)
-- beLaiko: nepridėti ?t=... (adresams, kurie jau turi "?", pvz. sarg.lt)
function atnaujinimai.parsisiusti(url, kelias, beLaiko)
    -- į neegzistuojantį aplanką downloadUrlToFile nieko neįrašo (o config\\prekeiviai sukuriamas tik
    -- išsaugant nustatymus), todėl aplanką susikuriam čia
    local aplankas = kelias:match("^(.*)\\[^\\]+$")
    if aplankas and not doesDirectoryExist(aplankas) then
        local config = aplankas:match("^(.*)\\[^\\]+$")
        if config and not doesDirectoryExist(config) then createDirectory(config) end
        createDirectory(aplankas)
    end
    os.remove(kelias)
    local baigta = false
    local statusai = require("moonloader").download_status
    -- ?t=... kad Windows / GitHub nepateiktų senos (išsaugotos) versijos
    downloadUrlToFile(beLaiko and url or (url .. "?t=" .. os.time()), kelias, function(_, status)
        if status == statusai.STATUS_ENDDOWNLOADDATA then baigta = true end
    end)
    local pradzia = os.clock()
    while not baigta and os.clock() - pradzia < 20 do wait(100) end
    wait(200)
    return baigta and doesFileExist(kelias)
end

function atnaujinimai.skaityti(kelias)
    local f = io.open(kelias, "rb")
    if not f then return nil end
    local t = f:read("*a")
    f:close()
    return t
end

-- paskutinio commit'o adresas (".../<sha>/"); jei API nepasiekiamas - ".../main/"
function atnaujinimai.adresas()
    local A = atnaujinimai
    local tmp = DUOMENU_APLANKAS .. "\\commit_tmp.json"
    if A.parsisiusti(A.API, tmp) then
        local pavyko, d = pcall(decodeJson, A.skaityti(tmp) or "")
        os.remove(tmp)
        if pavyko and type(d) == "table" and type(d.sha) == "string" and d.sha:match("^%x+$") and #d.sha == 40 then
            return A.RAW .. d.sha .. "/"
        end
    end
    return A.REPO
end

-- rankiniu = paspaustas mygtukas (tada pranešam ir apie "naujesnės nėra")
-- isNaujo: "Atsisiųsti iš naujo" - parsiunčia GitHub'e esantį failą nepaisant versijos numerio
function atnaujinimai.tikrinti(rankiniu, isNaujo)
    local A = atnaujinimai
    if A.vyksta then return end
    A.vyksta = true
    A.busena = "Tikrinama..."
    lua_thread.create(function()
        local dabartine = tostring(thisScript().version)
        local tmpJson = DUOMENU_APLANKAS .. "\\version_tmp.json"
        local adresas = A.adresas()
        if not A.parsisiusti(adresas .. "version.json", tmpJson) then
            A.busena, A.vyksta = "Nepavyko pasiekti GitHub.", false
            if rankiniu then klaida("Nepavyko patikrinti atnaujinimų (GitHub nepasiekiamas).") end
            return
        end
        local pavyko, info = pcall(decodeJson, atnaujinimai.skaityti(tmpJson) or "")
        os.remove(tmpJson)
        local nauja = pavyko and type(info) == "table" and info.versija
        if not nauja then
            A.busena, A.vyksta = "Netinkamas version.json.", false
            if rankiniu then klaida("Nepavyko perskaityti version.json.") end
            return
        end
        if not isNaujo and not A.naujesne(nauja, dabartine) then
            A.busena, A.vyksta = "Naudoji naujausią versiją (v" .. dabartine .. ").", false
            if rankiniu then pranesimas("Atnaujinimų nėra, naudoji naujausią versiją (v" .. dabartine .. ").") end
            return
        end

        -- nelaukiam patikros vidury: palaukiam, kol baigsis
        while uzimtas do wait(500) end
        pranesimas(isNaujo and ("Atsisiunčiama iš naujo v" .. nauja .. "...") or ("Rasta nauja versija v" .. nauja .. ", siunčiama..."))
        A.busena = "Siunčiama v" .. nauja .. "..."
        local kelias = thisScript().path
        local tmp = kelias .. ".naujas"
        if not A.parsisiusti(adresas .. "prekeiviai.lua", tmp) then
            A.busena, A.vyksta = "Nepavyko parsisiųsti v" .. nauja .. ".", false
            klaida("Nepavyko parsisiųsti naujos versijos.")
            return
        end
        -- apsauga: sugadintas ar ne tas failas nepakeičia veikiančio scripto
        local turinys = atnaujinimai.skaityti(tmp) or ""
        local ok = #turinys > 10000 and loadfile(tmp) ~= nil and turinys:find("Prekeivių meniu", 1, true)
        if not ok then
            os.remove(tmp)
            A.busena, A.vyksta = "Parsiųstas failas sugadintas, atnaujinimas atšauktas.", false
            klaida("Parsiųstas failas sugadintas, palieku dabartinę versiją.")
            return
        end
        -- failo versija turi sutapti su version.json (kitaip GitHub'e failas dar senas ar įkeltas ne tas)
        local failoVersija = turinys:match('script_version%("([^"]+)"%)')
        if failoVersija ~= nauja then
            os.remove(tmp)
            A.busena, A.vyksta = string.format("GitHub'e failas v%s, o version.json v%s - atnaujinimas atšauktas.",
                tostring(failoVersija), nauja), false
            klaida(string.format("Parsiųsto failo versija (v%s) nesutampa su v%s, palieku dabartinę versiją.",
                tostring(failoVersija), nauja))
            return
        end
        os.remove(kelias .. ".bak")
        os.rename(kelias, kelias .. ".bak")
        if not os.rename(tmp, kelias) then
            os.rename(kelias .. ".bak", kelias)   -- grąžinam seną
            A.busena, A.vyksta = "Nepavyko pakeisti failo.", false
            klaida("Nepavyko pakeisti scripto failo, palieku dabartinę versiją.")
            return
        end
        local f = io.open(FAILAI.atnaujinta, "w")
        if f then f:write(dabartine) f:close() end
        pranesimas((isNaujo and "Atsisiųsta iš naujo v" or "Atnaujinta į v") .. nauja .. ", perkraunama...")
        wait(500)
        thisScript():reload()
    end)
end

-- Paketų skiltis (aprašyta žemiau, skiltyje PAKETAI); deklaruojama čia, nes dienos misijų /dstatistika jai irgi įrašo paketus
local paketai = { rezultatai = {} }   -- rezultatai: [nickas:lower() .. "|" .. data] = { paketai, klaida, nezaide, gauta }

---------------------------------------------------------------- DIENOS MISIJOS (sarg.lt tema + /dstatistika)
-- Iš forumo temos „Dienos misija“ paimamos anketos (Vardas_Pavardė, Misijos data, nuotraukos), tada kiekvienai
-- scriptas paklausia serverio /dstatistika <nickas> <MMMM-MM-DD> (veikia ir atsijungusiems) ir paima:
--   Prekeivių: "Paketai: 35 0" (pirmas skaičius - tos dienos), "Katana: 16 0", "Kanapės/Heroinas/Kokainas: ..."
--   Bendra -> Šiandien: "Darbo pelnas: 11.265.000", "Su uniforma: 359 min"
-- Paketai: kas 5 - 1 procentas, daugiausia 10 per dieną. Savaitės dienos misija tikrinama, kiek leidžia duomenys
-- (trečiadienio iškvietimai ir šeštadienio pardavimai - iš /visidarbuotojai <data>).
local misijos = {
    URL = "https://sarg.lt/index.php?/topic/449953-dienos-misija/",
    duomenys = nil,       -- { anketos = { {raktas, nickas, data, dataTekstas, nuotraukos, autorius, irasyta, kartu, rankinis} }, gauta, saltinis, puslapiu }
    rezultatai = {},      -- [raktas] = { paketai, katanos, pelnas, uniforma, zole, heroinas, kokainas, iskv, pard, gauta, klaida }
    vyksta = nil, stabdyti = false, klaida = nil, busena = nil,
    nuo = new.char[16](), iki = new.char[16](),
    tikPastabos = new.bool(false), visasIsNaujo = false,
    PAKETAI = 5, MAX_PROC = 10, MISIJA_PROC = 1,   -- įvykdyta dienos misija - +1 %
    PARDAVIMU_PUSLAPIU = 30,  -- /pardavimai <nickas>: daugiausia tiek puslapių po 20
    bandyta = {},         -- [raktas] = { kartu, laikas }: kiek kartų automatiškai bandyta šią sesiją
    darbuotojai = {},     -- [data] = { [nickas:lower()] = { nickas, iskv, pard, viso, uniforma } } iš /visidarbuotojai <data>
    SAVAITE = { [0] = "Sekmadienis", "Pirmadienis", "Antradienis", "Trečiadienis", "Ketvirtadienis", "Penktadienis", "Šeštadienis" },
    ZENKLAI = { amp = "&", lt = "<", gt = ">", quot = '"', apos = "'", nbsp = " " },
}

-- savaitės dienos misija: tikrinimas(r) -> true (įvykdyta) / false (ne) / nil (tikrinti ranka), tekstas
local function msSk(v) return v and formatuotiSuma(v) or "?" end
misijos.DIENOS = {
    [1] = { "Parduoti 10 katanų", function(r)
        if not r.katanos then return nil, "katanų nėra statistikoje" end
        return r.katanos >= 10, string.format("katanų: %d / 10", r.katanos) end },
    [2] = { "Uždirbti 2.000.000 €", function(r)
        if not r.pelnas then return nil, "pelno nėra statistikoje" end
        return r.pelnas >= 2000000, string.format("pelnas: %s / 2.000.000 €", msSk(r.pelnas)) end },
    [3] = { "Priimti 4 iškvietimus", function(r)
        if not r.iskv then return nil, "iškvietimų gauti nepavyko – tikrinti /info nuotraukoje" end
        return r.iskv >= 4, string.format("iškvietimų: %d / 4", r.iskv) end },
    [4] = { "100 min su darbine apranga", function(r)
        if not r.uniforma then return nil, "minučių nėra statistikoje" end
        return r.uniforma >= 100, string.format("su uniforma: %d / 100 min", r.uniforma) end },
    [5] = { "50 km darbiniu transportu vienu metu", function()
        return nil, "tikrinti nuotraukose (2 nuotraukos)" end },
    [6] = { "Aptarnauti 3 klientus", function(r)
        -- iš /pardavimai <nickas>: skirtingi tos dienos pirkėjai
        if r.klientai then
            local kas = table.concat(r.klientuSarasas or {}, ", ")
            if r.klientai >= 3 then return true, string.format("klientų: %d (%s)", r.klientai, kas) end
            if r.pardPilna then return false, string.format("klientų: %d – mažiau nei 3%s", r.klientai, kas ~= "" and (" (" .. kas .. ")") or "") end
            return nil, string.format("/pardavimai matosi %d klientai, bet ne visa diena (%s) – tikrinti nuotraukoje",
                r.klientai, r.pardKlaida or "nepavyko perversti puslapių")
        end
        if not r.pard then return nil, "tikrinti /pardavimai nuotraukoje" end
        if r.pard < 3 then return false, string.format("pardavimų: %d – mažiau nei 3", r.pard) end
        return nil, string.format("pardavimų: %d – ar 3 skirtingi klientai, tikrinti /pardavimai", r.pard) end },
    [0] = { "Vienu metu parduoti 1000 g/mg", function(r)
        -- iš /pardavimai <nickas>: didžiausias vienas tos dienos narkotikų pardavimas
        if r.didziausias then
            if r.didziausias >= 1000 then return true, string.format("vienu metu: %s (%s)", msSk(r.didziausias), tostring(r.didziausioPreke)) end
            if r.pardPilna then return false, string.format("daugiausia vienu metu: %s – mažiau nei 1000", msSk(r.didziausias)) end
            return nil, string.format("/pardavimai daugiausia vienu metu %s, bet ne visa diena (%s) – tikrinti nuotraukoje",
                msSk(r.didziausias), r.pardKlaida or "nepavyko perversti puslapių")
        end
        local m = math.max(r.zole or 0, r.heroinas or 0, r.kokainas or 0)
        if m < 1000 then return false, string.format("per dieną parduota daugiausia %s – mažiau nei 1000", msSk(m)) end
        return nil, string.format("per dieną iki %s g/mg – ar vienu metu, tikrinti /pardavimai", msSk(m)) end },
}

-- „Paskutiniai <nickas> pardavimai“: po 20 eilučių, naujausi viršuje; jei daugiau - mygtukas „Toliau“.
-- Verčiam, kol pasiekiam senesnius nei misijos diena pardavimus arba puslapiai baigiasi.
-- (iš lua_thread; d - pirmas langas)
function misijos.pardavimuPuslapiai(r, data, d)
    local visi, matyti = {}, {}
    local pilna = false
    for psl = 1, misijos.PARDAVIMU_PUSLAPIU do
        local seniausia
        for eil in (tostring(d.tekstas) .. "\n"):gmatch("(.-)\n") do
            local e = pardavimai.atpazintiEilute(eil)
            if e then
                -- pagal turinį, ne numerį (verčiant gali atsirasti naujas pardavimas ir numeriai pasislinkti)
                local raktas = table.concat({ e.data, e.preke, e.suma, e.pirkejas, tostring(e.xp) }, "|")
                if not matyti[raktas] then matyti[raktas] = true visi[#visi + 1] = e end
                if not seniausia or e.data < seniausia then seniausia = e.data end
            end
        end
        local m1, m2 = nuimtiSpalvas(dzU8(d.m1)), nuimtiSpalvas(dzU8(d.m2))
        local toliau = (m1:find("Toliau", 1, true) and 1) or (m2:find("Toliau", 1, true) and 0) or nil
        if not toliau or not seniausia then pilna = true break end
        if seniausia:sub(1, 10) < data then pilna = true break end
        eiga.tekstas = string.format("Dienos misijos: /pardavimai %d psl.", psl + 1)
        -- kaip /visipardavimai (veikia): sąrašo eilutė 0, ne -1 - kitaip serveris kito puslapio neatsiunčia
        wait(math.max(0, pardavimai.PAUZE_MS - 200))
        dzAtsakyti(d, toliau, 0, "")
        local kitas = dzLaukti(LAUKTI_ILGIAUSIAI + 3)
        derinimas.rasyti(string.format("misijos: /pardavimai %d psl. -> %s", psl + 1, kitas and tostring(kitas.antraste) or "negauta"))
        if not kitas then
            r.pardKlaida = string.format("paspaudus „Toliau“ serveris neatsiuntė %d puslapio", psl + 1)
            d = nil
            break
        end
        if not tostring(kitas.antraste):lower():find("pardavim", 1, true) then
            r.pardKlaida = "vietoj kito pardavimų puslapio atėjo langas: " .. tostring(kitas.antraste)
            d = kitas
            break
        end
        d = kitas
        r.pardPuslapiu = psl + 1
    end
    -- uždarom: „Uždaryti“ gali būti pirmas mygtukas (antras - „Toliau“), tad ne visada 0
    if d then
        local m1 = nuimtiSpalvas(dzU8(d.m1))
        if m1:find("Uždaryti", 1, true) or m1:find("Atšaukti", 1, true) then dzAtsakyti(d, 1, 0, "") else dzAtsakyti(d, 0, 0, "") end
    end
    misijos.pardavimuDuomenys(r, data, visi, pilna)
end

-- pardavimų sąrašas -> tos dienos klientai ir didžiausias vienas narkotikų pardavimas
function misijos.pardavimuDuomenys(r, data, visi, pilna)
    local dienos = {}
    for _, e in ipairs(visi) do if e.data:sub(1, 10) == data then dienos[#dienos + 1] = e end end
    if #visi == 0 then return end
    r.pardPilna = pilna
    local matyti, klientai = {}, {}
    local didz, didzPreke = 0, nil
    for _, e in ipairs(dienos) do
        local k = e.pirkejas:lower()
        if not matyti[k] then matyti[k] = true klientai[#klientai + 1] = e.pirkejas end
        local mazos = e.preke:lower()
        if mazos:find("žol", 1, true) or e.preke:find("Žol", 1, true) or mazos:find("heroin", 1, true) or mazos:find("kokain", 1, true) then
            local kiekis = tonumber(((e.preke:match("([%d%.,]+)") or ""):gsub("[%.,]", "")))
            if kiekis and kiekis > didz then didz, didzPreke = kiekis, e.preke end
        end
    end
    r.klientai, r.klientuSarasas = #klientai, klientai
    r.didziausias, r.didziausioPreke = didz, didzPreke
    r.pardavimuDienai = #dienos
end

-- ar rezultatą dar reikia (per)tikrinti: nėra, klaida, ar nepavyko perversti /pardavimai puslapių
function misijos.nebaigta(r)
    return not r or r.klaida ~= nil or r.pardPilna == false
end

-- Pliusams: [nickas:lower() .. "|" .. data] = 1, jei tą dieną anketa pateikta, patikrinta, neatmesta ir misija įvykdyta
function misijos.procentuZemelapis()
    local z = {}
    for _, a in ipairs((misijos.duomenys or {}).anketos or {}) do
        local r = misijos.rezultatai[a.raktas]
        if a.data and r and not r.klaida and not (a.vertinimas and a.vertinimas.busena == "atmesta") then
            local ok = misijos.DIENOS[misijos.savaitesDiena(a.data)][2](r)
            if ok == true then z[a.nickas:lower() .. "|" .. a.data] = misijos.MISIJA_PROC end
        end
    end
    return z
end

function misijos.savaitesDiena(data)
    local t = datosLaikas(data or "")
    return t and tonumber(os.date("%w", t)) or nil
end

-- tos dienos procentai už paketus
function misijos.procentai(paketai)
    return math.min(math.floor((paketai or 0) / misijos.PAKETAI), misijos.MAX_PROC)
end

---- /dstatistika langas (cp1257) -> rezultatas arba nil
function misijos.statistika(tekstas)
    local r, sekcija, sub = {}, nil, nil
    for eil in (tostring(tekstas) .. "\n"):gmatch("(.-)\n") do
        local t = apkarpyti(nuimtiSpalvas(dzU8((eil:gsub("\r$", "")))))
        local antraste = t:match("^([^:%d][^:]*):$")
        if antraste then
            if antraste == "Šiandien" or antraste == "Visų laikų" or antraste:find("^Kroviniai") then
                sub = antraste
            else
                sekcija, sub = antraste, nil
            end
        else
            local pav, sk = t:match("^([^:]+):%s*([%d%.,]+)")
            if pav then
                local v = tonumber((sk:gsub("[%.,]", "")))
                if sekcija == "Prekeivių" then
                    if pav == "Paketai" then r.paketai = v
                    elseif pav == "Katana" then r.katanos = v
                    elseif pav == "Kanapės" then r.zole = v
                    elseif pav == "Heroinas" then r.heroinas = v
                    elseif pav == "Kokainas" then r.kokainas = v end
                elseif sekcija == "Bendra" and sub == "Šiandien" then
                    if pav == "Darbo pelnas" then r.pelnas = v
                    elseif pav == "Su uniforma" then r.uniforma = v end
                end
            end
        end
    end
    if r.paketai == nil and r.pelnas == nil then return nil end
    return r
end

---- forumas
function misijos.utf8(kodas)
    kodas = tonumber(kodas) or 63
    if kodas < 0x80 then return string.char(kodas) end
    if kodas < 0x800 then return string.char(0xC0 + math.floor(kodas / 0x40), 0x80 + kodas % 0x40) end
    if kodas < 0x10000 then
        return string.char(0xE0 + math.floor(kodas / 0x1000), 0x80 + math.floor(kodas / 0x40) % 0x40, 0x80 + kodas % 0x40)
    end
    return "?"
end

function misijos.tekstas(html)
    local t = html:gsub("<br%s*/?>", "\n"):gsub("</[pP]>", "\n"):gsub("</div>", "\n"):gsub("<[^>]*>", "")
    t = t:gsub("&#[xX](%x+);", function(h) return misijos.utf8(tonumber(h, 16)) end)
    t = t:gsub("&#(%d+);", misijos.utf8)
    t = t:gsub("&(%a+);", function(v) return misijos.ZENKLAI[v] or ("&" .. v .. ";") end)
    return (t:gsub("\194\160", " "))   -- UTF-8 nbsp
end

-- "2026.12.05", "2026-12-05 ir paketai", "12 05", "12.06", "05.12.2026" -> "2026-12-05" arba nil.
-- Be metų: imama ta tvarka (mėn. diena ar diena mėn.), kuri ne ateityje ir arčiausiai šiandienos / įrašymo datos.
function misijos.data(tekstas, apie)
    local t = apkarpyti(tekstas or "")
    local y, m, d = t:match("^(%d%d%d%d)%s*[%.%-/ ]%s*(%d%d?)%s*[%.%-/ ]%s*(%d%d?)")
    if not y then
        local d2, m2, y2 = t:match("^(%d%d?)%s*[%.%-/ ]%s*(%d%d?)%s*[%.%-/ ]%s*(%d%d%d%d)")
        if d2 then y, m, d = y2, m2, d2 end
    end
    if y then
        local s = string.format("%04d-%02d-%02d", tonumber(y), tonumber(m), tonumber(d))
        return datosLaikas(s) and s or nil
    end
    local a, b = t:match("^(%d%d?)%s*[%.%-/ ]%s*(%d%d?)")
    if not a then return nil end
    local riba = (apie or os.time()) + 86400
    local geriausia, skirtumas
    for _, md in ipairs({ { a, b }, { b, a } }) do
        for _, metai in ipairs({ tonumber(os.date("%Y", riba)), tonumber(os.date("%Y", riba)) - 1 }) do
            local s = string.format("%04d-%02d-%02d", metai, tonumber(md[1]), tonumber(md[2]))
            local laikas = datosLaikas(s)
            if laikas and laikas <= riba and (not skirtumas or riba - laikas < skirtumas) then
                geriausia, skirtumas = s, riba - laikas
            end
        end
    end
    return geriausia
end

-- išmeta citatas (<blockquote>), pradedant vidinėmis; grąžina tekstą be jų
function misijos.beCitatu(html)
    for _ = 1, 50 do
        local paskutine
        for p in html:gmatch("()<blockquote") do paskutine = p end
        if not paskutine then break end
        local _, pab = html:find("</blockquote>", paskutine, true)
        html = html:sub(1, paskutine - 1) .. (pab and html:sub(pab + 1) or "")
    end
    return html
end

-- vieno įrašo (posto) turinys -> anketa arba nil
local function msAnketa(html, autorius, irasyta)
    html = misijos.beCitatu(html)
    local t = misijos.tekstas(html)
    local nickas = t:match("Vardas_Pavard[^:\n]*:[ \t]*([%w%[%]%._%-]+_[%w%[%]%._%-]+)")
    if not nickas then return nil end
    local dataT = t:match("Misijos data[^:\n]*:[ \t]*([^\n]*)") or ""
    local apie = nil
    if irasyta then
        local Y, M, D = irasyta:match("^(%d+)%-(%d+)%-(%d+)")
        if Y then apie = os.time({ year = tonumber(Y), month = tonumber(M), day = tonumber(D), hour = 12 }) end
    end
    local a = { nickas = nickas, dataTekstas = apkarpyti(dataT), autorius = autorius, irasyta = irasyta, nuotraukos = {} }
    a.data = misijos.data(dataT, apie)
    -- nuotraukos: imgur, talpix.lt ir kt. Ieškoma <a href>, <img src>, data-src ir srcset (svečio puslapyje, kurį gauna
    -- scriptas, nuotrauka dažnai būna tik <img>, be nuorodos - ją aplink prideda tik naršyklės JavaScript).
    -- Jei įraše yra spoileris - imam tik iš jo (kad nepakliūtų parašo nuorodos).
    local sritis = {}
    for sp in html:gmatch('ipsSpoiler_contents(.-)</div>%s*</div>') do sritis[#sritis + 1] = sp end
    local kur = #sritis > 0 and table.concat(sritis, "\n") or html
    local matyta = {}
    local function prideti(url)
        if not url or url == "" then return end
        url = url:gsub("&amp;", "&")
        -- Invision paveiksliukų tarpinis serveris: ...imageproxy.php?img=<užkoduotas adresas>&key=...
        local prox = url:find("imageproxy", 1, true) and url:match("[%?&]img=([^&]+)")
        if prox then url = prox:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end) end
        local mazos = url:lower()
        local paveiksl = mazos:match("%.png$") or mazos:match("%.jpe?g$") or mazos:match("%.gif$") or mazos:match("%.webp$")
            or mazos:match("%.bmp$")
        if mazos:match("^data:") then return end
        if not url:match("^https?://") then
            -- išsaugotame puslapyje vietoj adreso - failas "..._files/X0zFBli.png"; imgur ID - 7 simboliai
            local vardas = paveiksl and url:match("([%w%-_]+%.%a+)$")
            if vardas and vardas:match("^%w%w%w%w%w%w%w%.%a+$") then url = "https://i.imgur.com/" .. vardas
            elseif vardas then url = "failas: " .. vardas
            else return end
        else
            if mazos:find("index.php", 1, true) or mazos:find("/emoticons/", 1, true) or mazos:find("react_", 1, true) then return end
            if mazos:find("sarg.lt", 1, true) and not mazos:find("/uploads/", 1, true) then return end
            if not (mazos:find("imgur", 1, true) or paveiksl or #sritis > 0) then return end
        end
        if not matyta[url] then matyta[url] = true a.nuotraukos[#a.nuotraukos + 1] = url end
    end
    for href in kur:gmatch('<a[^>]-href="([^"]+)"') do prideti(href) end
    for zyme in kur:gmatch("<img[^>]*>") do
        prideti(zyme:match('data%-src="([^"]+)"'))
        prideti(zyme:match('%ssrc="([^"]+)"'))
        local srcset = zyme:match('srcset="([^"]+)"')
        if srcset then prideti(srcset:match("^%s*(%S+)")) end
    end
    -- jei toje pačioje vietoje yra ir imgur „i.imgur.com/X.png“, ir „imgur.com/X“ - paliekam tiesioginį
    for k = #a.nuotraukos, 1, -1 do
        local id = a.nuotraukos[k]:match("^https?://imgur%.com/(%w+)$")
        if id then
            for _, u in ipairs(a.nuotraukos) do
                if u:find("i.imgur.com/" .. id, 1, true) then table.remove(a.nuotraukos, k) break end
            end
        end
    end
    return a
end

-- visas puslapis -> anketos, puslapių skaičius
-- "2026-12-05T19:08:59Z" -> sekundės nuo 1970 (UTC, be laiko juostų)
function misijos.utc(t)
    local y, m, d, H, M, S = tostring(t or ""):match("^(%d+)%-(%d+)%-(%d+)T(%d+):(%d+):(%d+)")
    if not y then return nil end
    y, m, d = tonumber(y), tonumber(m), tonumber(d)
    if m <= 2 then y = y - 1 end
    local era = math.floor(y / 400)
    local yoe = y - era * 400
    local doy = math.floor((153 * (m + (m > 2 and -3 or 9)) + 2) / 5) + d - 1
    local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
    local dienos = era * 146097 + doe - 719468
    return dienos * 86400 + tonumber(H) * 3600 + tonumber(M) * 60 + tonumber(S)
end

-- atsakymas, cituojantis anketas: "Patvirtinta." / "Nepatvirtinta" / "Atmesta" ...
local function msVertinimas(tekstas)
    local t = tekstas:lower()
    if t:find("nepatvirtint", 1, true) or t:find("atmest", 1, true) or t:find("neįskait", 1, true)
            or t:find("neužskait", 1, true) then
        return "atmesta"
    end
    if t:find("patvirtint", 1, true) or t:find("įskaityt", 1, true) or t:find("užskaityt", 1, true) then return "patvirtinta" end
    return nil
end

-- visas puslapis -> anketos, puslapių skaičius, vertinimai [anketos įrašo ID] = { busena, kas, kada, tekstas }
-- derinimas: kas rasta puslapyje (kad matytųsi, kodėl anketų nerasta)
function misijos.diagnostika(html, saltinis)
    local function kiek(t) local n = 0 for _ in html:gmatch(t) do n = n + 1 end return n end
    local pav = html:match("<title>(.-)</title>")
    local d = {
        saltinis = saltinis, dydis = #html,
        pavadinimas = pav and apkarpyti(misijos.tekstas(pav)) or "(nėra <title>)",
        straipsniu = kiek("<article "), turinio = kiek('data%-role="commentContent"'),
        vardu = kiek("Vardas_Pavard"), vardu2 = kiek("Vardas_Pavard\\u0117"), citatu = kiek("<blockquote"),
        puslapis = html:match("Puslapis%s+%d+%s+iš%s+%d+") or "(nerasta „Puslapis X iš Y“)",
        kanoninis = html:match('<link rel="canonical" href="([^"]+)"') or "(nėra)",
        prisijungti = html:find("Prisijungti", 1, true) ~= nil, cloudflare = html:find("cf-browser-verification", 1, true) ~= nil
            or html:find("Just a moment", 1, true) ~= nil or html:find("challenge-platform", 1, true) ~= nil,
        utf8 = html:find("Vardas_Pavard\196\151", 1, true) ~= nil,
    }
    local kunas = html:match("<body.-$") or html
    local beSkriptu = kunas:gsub("<script.-</script>", "")
    local vp = beSkriptu:find("Vardas_Pavard", 1, true)
    if vp then d.aplink = (beSkriptu:sub(math.max(1, vp - 400), vp + 80):gsub("%s+", " ")) end
    d.pradzia = apkarpyti((misijos.tekstas((kunas:gsub("<script.-</script>", ""):gsub("<style.-</style>", ""))):gsub("%s+", " "))):sub(1, 300)
    return d
end

function misijos.atpazinti(html)
    local anketos, vertinimai = {}, {}
    local neatpazinta = {}    -- įrašai, kuriuose yra „Vardas_Pavard“, bet anketa neatpažinta (derinimui)
    local puslapiu = tonumber(html:match("Puslapis%s+%d+%s+iš%s+(%d+)"))
    local pradzios = {}
    for p in html:gmatch("()<article ") do pradzios[#pradzios + 1] = p end
    local dalys = #pradzios
    for i, p in ipairs(pradzios) do
        local straipsnis = html:sub(p + 9, (pradzios[i + 1] or #html + 1) - 1)
        -- prisijungusiam įrašo tekstas yra data-role="commentContent", svečiui (scriptas) markup'as kitoks,
        -- todėl bandom kelis variantus, o jei nė vienas netinka - imam visą įrašą
        local turinys = straipsnis:match('data%-role=["\']commentContent["\'][^>]*>(.-)<div class=["\']ipsItemControls')
            or straipsnis:match('data%-role=["\']commentContent["\'][^>]*>(.*)')
            or straipsnis:match('ipsType_richText[^>]*>(.-)<div class=["\']ipsItemControls')
            or straipsnis:match('ipsType_richText[^>]*>(.*)')
            or straipsnis:match('cPost_contentWrap[^>]*>(.*)')
            or straipsnis
        if turinys then
            local autorius = straipsnis:match('cAuthorPane_author.-class="ipsType_break">(.-)</a>')
            autorius = autorius and autorius:gsub("<[^>]*>", "")
            local irasyta = straipsnis:match('<time datetime="([^"]+)"')
            local a = msAnketa(turinys, autorius and apkarpyti(autorius) or nil, irasyta)
            if a then
                -- įrašo ID: prisijungusiam id= eina pirmas, svečio puslapyje atributų tvarka gali būti kitokia
                a.id = straipsnis:match('^[^>]-id="elComment_(%d+)"') or straipsnis:match('elComment_(%d+)')
                    or straipsnis:match('data%-commentid="(%d+)"')
                a.laikas = misijos.utc(irasyta)
                anketos[#anketos + 1] = a
            else
                if turinys:find("Vardas_Pavard", 1, true) and #neatpazinta < 5 then
                    neatpazinta[#neatpazinta + 1] = apkarpyti((misijos.tekstas(misijos.beCitatu(turinys)):gsub("%s+", " "))):sub(1, 200)
                end
                -- atsakymas: kurias anketas cituoja ir ką parašė
                local savas = apkarpyti((misijos.tekstas(misijos.beCitatu(turinys)):gsub("%s+", " ")))
                local busena = msVertinimas(savas)
                if busena then
                    -- citata atpažįstama pagal cituoto įrašo ID, o jei jo nėra - pagal autorių ir įrašo laiką
                    for zyme in turinys:gmatch("<blockquote[^>]*>") do
                        local v = { busena = busena, kas = autorius and apkarpyti(autorius) or nil, kada = irasyta, tekstas = savas:sub(1, 200) }
                        local cid = zyme:match('data%-ipsquote%-contentcommentid="(%d+)"')
                        local vartotojas = zyme:match('data%-ipsquote%-username="([^"]+)"')
                        local laikas = zyme:match('data%-ipsquote%-timestamp="(%d+)"')
                        if cid then vertinimai[cid] = v end
                        if vartotojas and laikas then vertinimai["u:" .. vartotojas:lower() .. "|" .. laikas] = v end
                    end
                end
            end
        end
    end
    if dalys == 0 then
        -- kitokia struktūra: ieškom anketų visame tekste (be <script>, kur tas pats tekstas JSON'e)
        local be = html:gsub("<script.-</script>", "")
        local t = be
        local pos = {}
        for p in t:gmatch("()Vardas_Pavard") do pos[#pos + 1] = p end
        for i, p in ipairs(pos) do
            local a = msAnketa(t:sub(p, (pos[i + 1] or #t + 1) - 1))
            if a then anketos[#anketos + 1] = a end
        end
    end
    local vert = 0
    for _ in pairs(vertinimai) do vert = vert + 1 end
    return anketos, puslapiu, vertinimai, { straipsniu = dalys, anketu = #anketos, vertinimu = vert, neatpazinta = neatpazinta }
end

-- sujungia anketas: tas pats nickas + data = viena (pažymima, kiek kartų pateikta)
function misijos.sujungti(senos, naujos)
    local pagal, r = {}, {}
    local function prideti(a, perkelti)
        local raktas = a.nickas:lower() .. "|" .. tostring(a.data or ("?" .. tostring(a.dataTekstas)))
        local x = pagal[raktas]
        if not x then
            x = { raktas = raktas, nickas = a.nickas, data = a.data, dataTekstas = a.dataTekstas, autorius = a.autorius,
                  irasyta = a.irasyta, nuotraukos = {}, kartu = 0, ids = {}, rankinis = a.rankinis, vertinimas = a.vertinimas }
            pagal[raktas] = x
            r[#r + 1] = x
        end
        if a.vertinimas and (not x.vertinimas or tostring(a.vertinimas.kada) > tostring(x.vertinimas.kada)) then x.vertinimas = a.vertinimas end
        local naujas = not (a.id and x.ids[a.id])
        if a.id then x.ids[a.id] = true end
        if perkelti then
            x.kartu, x.ids = a.kartu or 1, a.ids or x.ids
        elseif naujas then
            x.kartu = x.kartu + 1
        end
        local m = {}
        for _, u in ipairs(x.nuotraukos) do m[u] = true end
        for _, u in ipairs(a.nuotraukos or {}) do if not m[u] then m[u] = true x.nuotraukos[#x.nuotraukos + 1] = u end end
    end
    for _, a in ipairs(senos or {}) do prideti(a, true) end
    for _, a in ipairs(naujos or {}) do prideti(a) end
    return r
end

local function msIssaugoti()
    rasytiJson(FAILAI.misijos, { duomenys = misijos.duomenys, rezultatai = misijos.rezultatai, darbuotojai = misijos.darbuotojai })
end

local function msPritaikyti(anketos, saltinis, puslapiu, vertinimai)
    -- vertinimas (patvirtinta / atmesta) - pagal cituotą įrašo ID; vėlesnis atsakymas svarbesnis
    for _, a in ipairs(anketos) do
        local v = vertinimai and ((a.id and vertinimai[a.id])
            or (a.autorius and a.laikas and vertinimai["u:" .. a.autorius:lower() .. "|" .. a.laikas]))
        if v and (not a.vertinimas or tostring(v.kada) >= tostring(a.vertinimas.kada)) then a.vertinimas = v end
    end
    local D = misijos.duomenys or {}
    -- rankiniu būdu pridėtos lieka
    local rankines = {}
    for _, a in ipairs(D.anketos or {}) do if a.rankinis then rankines[#rankines + 1] = a end end
    misijos.duomenys = { anketos = misijos.sujungti(rankines, anketos), gauta = os.date("%Y-%m-%d %H:%M"),
        saltinis = saltinis, puslapiu = puslapiu }
    msIssaugoti()
    misijos.busena = nil
    pranesimas(string.format("Dienos misijos (%s): %d anketų.", saltinis, #misijos.duomenys.anketos))
end

local function msPuslapioUrl(n)
    local baze = misijos.URL
    return n <= 1 and baze or (baze .. "page/" .. n .. "/")
end

-- parsiunčia paskutinius nust.misijosPuslapiu temos puslapius
function misijos.parsiusti()
    local M = misijos
    if M.siunciama then return end
    M.siunciama, M.busena = true, "Siunčiama iš sarg.lt..."
    M.derinimas = {}
    lua_thread.create(function()
        -- parsiųsti puslapiai lieka config\prekeiviai\misijos_derinimas_N.html (derinimui; perrašomi kitą kartą)
        local function gauti(n)
            local kelias = DUOMENU_APLANKAS .. "\\misijos_derinimas_" .. n .. ".html"
            local url = msPuslapioUrl(n)
            local pavyko = atnaujinimai.parsisiusti(url, kelias, true)
            local html = pavyko and atnaujinimai.skaityti(kelias) or nil
            local d = html and M.diagnostika(html, "psl. " .. n) or { saltinis = "psl. " .. n, klaida = "nepavyko parsiųsti" }
            d.url, d.failas = url, html and ("config\\prekeiviai\\misijos_derinimas_" .. n .. ".html") or nil
            if html then
                local _, _, _, info = M.atpazinti(html)
                d.info = info
            end
            M.derinimas[#M.derinimas + 1] = d
            derinimas.rasyti(string.format("misijos %s: %s, %s B, title=%s, article=%s, commentContent=%s, Vardas_Pavard=%s, anketų=%s, %s",
                d.saltinis, url, tostring(d.dydis), tostring(d.pavadinimas), tostring(d.straipsniu), tostring(d.turinio),
                tostring(d.vardu), tostring(d.info and d.info.anketu), tostring(d.puslapis or d.klaida)))
            return html
        end
        local html = gauti(1)
        if not html then
            M.siunciama, M.busena = false, "Nepavyko pasiekti sarg.lt. Gali įkelti išsaugotą puslapį iš failo."
            klaida("Dienos misijos: nepavyko pasiekti sarg.lt.")
            return
        end
        local anketos, puslapiu, vert1 = M.atpazinti(html)
        puslapiu = puslapiu or 1
        local visos, vertinimai = {}, {}
        local function vert(v) for k, x in pairs(v or {}) do if not vertinimai[k] or tostring(x.kada) > tostring(vertinimai[k].kada) then vertinimai[k] = x end end end
        local nuo = math.max(1, puslapiu - (nust.misijosPuslapiu or 3) + 1)
        for n = nuo, puslapiu do
            local a, v = anketos, vert1
            if n ~= 1 then
                M.busena = string.format("Siunčiamas %d puslapis iš %d...", n, puslapiu)
                local h = gauti(n)
                if h then
                    local a2, _, v2 = M.atpazinti(h)
                    a, v = a2, v2
                else
                    a, v = {}, nil
                end
            end
            vert(v)
            for _, x in ipairs(a) do visos[#visos + 1] = x end
        end
        M.siunciama = false
        if #visos == 0 then
            M.busena = "Puslapyje anketų nerasta. Gali įkelti iš failo; priežastis matysi „Derinime“ (įjunk Dev režimą Nustatymuose)."
            klaida("Dienos misijos: anketų nerasta.")
            return
        end
        msPritaikyti(visos, string.format("sarg.lt, psl. %d–%d iš %d", nuo, puslapiu, puslapiu), puslapiu, vertinimai)
    end)
end

-- įkelia Ctrl+S išsaugotus puslapius: config\prekeiviai\misijos*.htm*
function misijos.isFailu()
    local visos, failu, vertinimai = {}, 0, {}
    misijos.derinimas = {}
    local h, f = findFirstFile(DUOMENU_APLANKAS .. "\\*.htm*")
    while f do
        local html = f:lower():find("misij", 1, true) and not f:lower():find("derinimas", 1, true)
            and atnaujinimai.skaityti(DUOMENU_APLANKAS .. "\\" .. f) or nil
        if html then
            failu = failu + 1
            local a, _, v, info = misijos.atpazinti(html)
            local d = misijos.diagnostika(html, "failas")
            d.failas, d.info = f, info
            misijos.derinimas[#misijos.derinimas + 1] = d
            for _, x in ipairs(a) do visos[#visos + 1] = x end
            for k, x in pairs(v) do if not vertinimai[k] or tostring(x.kada) > tostring(vertinimai[k].kada) then vertinimai[k] = x end end
        end
        f = findNextFile(h)
    end
    if h then findClose(h) end
    if failu == 0 then
        misijos.busena = "Failų nerasta. Išsaugok temos puslapį (Ctrl+S) į moonloader\\config\\prekeiviai (failo pavadinime turi būti „misij“, pvz. misijos.html)"
        klaida("Dienos misijos: nerasta moonloader\\config\\prekeiviai\\misijos*.html.")
        return
    end
    if #visos == 0 then
        misijos.busena = "Failuose anketų nerasta; priežastis matysi „Derinime“ (įjunk Dev režimą Nustatymuose)."
        klaida("Dienos misijos: failuose anketų nerasta.")
        return
    end
    msPritaikyti(visos, string.format("failai (%d)", failu), nil, vertinimai)
end

-- rankiniu būdu: nickas + data
function misijos.prideti(nickas, dataT)
    nickas = apkarpyti(nickas or "")
    local data = misijos.data(dataT)
    if nickas == "" or not data then klaida("Dienos misijos: įvesk nicką ir datą (MMMM-MM-DD).") return nil end
    local D = misijos.duomenys or { anketos = {}, gauta = os.date("%Y-%m-%d %H:%M"), saltinis = "ranka" }
    misijos.duomenys = D
    D.anketos = misijos.sujungti(D.anketos, { { nickas = nickas, data = data, dataTekstas = data, nuotraukos = {}, rankinis = true } })
    msIssaugoti()
    return nickas:lower() .. "|" .. data
end

-- anketos laikotarpyje
function misijos.laikotarpyje(nuoT, ikiT)
    local r = {}
    for _, a in ipairs((misijos.duomenys or {}).anketos or {}) do
        if a.data and a.data >= nuoT and a.data <= ikiT then r[#r + 1] = a end
    end
    return r
end

-- /dstatistika kiekvienai anketai (ir /visidarbuotojai trečiadieniams / šeštadieniams)
-- praėjusios laikotarpio dienos (šiandienos statistikos serveris dar neturi)
function misijos.dienos(nuoT, ikiT)
    local r = {}
    local nuo, iki = datosLaikas(nuoT or ""), datosLaikas(ikiT or "")
    if not nuo or not iki or iki < nuo or (iki - nuo) / 86400 > 62 then return r end
    local siandien = os.date(DATOS_FORMATAS)
    for t = nuo, iki + 3600, 86400 do
        local d = os.date(DATOS_FORMATAS, t)
        if d < siandien and d ~= r[#r] then r[#r + 1] = d end
    end
    return r
end

-- darbuotojų sąrašas dienai (iš lua_thread): /visidarbuotojai <data> -> misijos.darbuotojai[data]
-- (naudoja ir Paketų skiltis). Grąžina false, jei nėra prieigos.
function misijos.gautiDarbuotojus(data)
    local eilutes = pliusai.diena(data)
    if not eilutes then return false end
    if #eilutes > 0 then
        local z = {}
        for _, d in ipairs(eilutes) do
            z[d.nickas:lower()] = { nickas = d.nickas, iskv = d.iskv, pard = d.pard, viso = d.viso, uniforma = d.uniforma, dp = d.dp or 0 }
        end
        misijos.darbuotojai[data] = z
    end
    return true
end

-- /dstatistika <nickas> <data> (iš lua_thread): rezultatas arba { klaida }; nil, klaida - nėra prieigos
function misijos.uzklausti(nickas, data)
    dzinutes.laukiama = { eile = {} }
    prieiga.pauze()
    local komanda = string.format(KOMANDOS.dstatistika, nickas, data)
    dzinutes.chatas = {}
    siusti(komanda)
    local d = dzLaukti(LAUKTI_ILGIAUSIAI + 3)
    local chatas = dzinutes.chatas or {}
    dzinutes.chatas = nil
    if prieiga.klaida then
        dzinutes.laukiama = nil
        return nil, "Neturi prieigos prie " .. (KOMANDOS.dstatistika:match("^(/%S+)")) .. "."
    end
    local r
    if not d then
        local ats = {}
        for _, c in ipairs(chatas) do if c ~= "" then ats[#ats + 1] = c end end
        r = { klaida = #ats > 0 and ("serveris chate: „" .. table.concat(ats, " | ") .. "“") or "serveris neatsakė nei langu, nei chate" }
    else
        r = misijos.statistika(d.tekstas) or { klaida = "netikėtas serverio langas: " .. tostring(d.antraste) }
        if r.klaida then r.langas = apkarpyti((nuimtiSpalvas(dzU8(d.tekstas)):gsub("%s+", " "))):sub(1, 300) end
        dzUzdaryti(d)
    end
    dzinutes.laukiama = nil
    r.komanda = komanda
    r.gauta = os.date("%Y-%m-%d %H:%M")
    derinimas.rasyti(string.format("dstatistika: %s -> %s", komanda, r.klaida or ("paketai " .. tostring(r.paketai))))
    -- tie patys paketai tinka ir Paketų skilčiai
    if not r.klaida and r.paketai then
        local k = nickas:lower() .. "|" .. data
        local p = paketai.rezultatai[k]
        if not p or p.klaida then paketai.rezultatai[k] = { paketai = r.paketai, gauta = r.gauta } end
    end
    return r
end

-- anketoms: /dstatistika (misijai), trečiadieniams / šeštadieniams - /visidarbuotojai (iškvietimai, pardavimai),
-- savaitgaliui - /pardavimai <nickas>
function misijos.tikrinti(nuoT, ikiT, isNaujo)
    local M = misijos
    if uzimtas or rinkimas.pardavimai then klaida("Palauk, kol baigsis ankstesnis veiksmas.") return end
    local arDiena = {}
    for _, d in ipairs(M.dienos(nuoT, ikiT)) do arDiena[d] = true end
    local sarasas = {}
    for _, a in ipairs((M.duomenys or {}).anketos or {}) do
        if a.data and arDiena[a.data] and (isNaujo or M.nebaigta(M.rezultatai[a.raktas])) then sarasas[#sarasas + 1] = a end
    end
    if #sarasas == 0 then
        M.klaida = "Nėra ką tikrinti: visos laikotarpio anketos jau patikrintos arba anketų nėra."
        return
    end
    if nust.dev then
        for _, a in ipairs(sarasas) do
            M.rezultatai[a.raktas] = { paketai = math.random(0, 70), katanos = math.random(0, 20), pelnas = math.random(0, 60) * 100000,
                uniforma = math.random(0, 400), zole = math.random(0, 30) * 100, heroinas = math.random(0, 20) * 100,
                kokainas = math.random(0, 10) * 100, iskv = math.random(0, 8), pard = math.random(0, 8), gauta = os.date("%Y-%m-%d %H:%M") }
        end
        M.klaida = nil
        pranesimas(string.format("(Dev) Dienos misijos: sugeneruota %d rezultatų.", #sarasas))
        return
    end
    local trukstaDienu, matyta = {}, {}
    for _, a in ipairs(sarasas) do
        local sd = M.savaitesDiena(a.data)
        if (sd == 3 or sd == 6) and not matyta[a.data] and (isNaujo or not M.darbuotojai[a.data]) then
            matyta[a.data] = true
            trukstaDienu[#trukstaDienu + 1] = a.data
        end
    end
    uzimtas, M.stabdyti, M.klaida = true, false, nil
    local viso = #sarasas + #trukstaDienu
    pradetiEiga("Dienos misijos", viso, false)   -- lieka savo skiltyje
    prieiga.klaida = nil
    M.vyksta = { dabar = 0, viso = viso }
    lua_thread.create(function()
        local patikrinta = 0
        local pavyko, kl = pcall(function()
            for _, data in ipairs(trukstaDienu) do
                if M.stabdyti then return nil end
                eiga.tekstas = "Dienos misijos: /visidarbuotojai " .. data
                if not M.gautiDarbuotojus(data) then return "Neturi prieigos prie /visidarbuotojai." end
                eiga.dabar, M.vyksta.dabar = eiga.dabar + 1, M.vyksta.dabar + 1
            end
            for _, a in ipairs(sarasas) do
                if M.stabdyti then return nil end
                eiga.tekstas = string.format("Dienos misijos: /dstatistika %s %s", a.nickas, a.data)
                local r, kl2 = M.uzklausti(a.nickas, a.data)
                if not r then return kl2 end
                -- šeštadienio (3 klientai) ir sekmadienio (1000 vienu metu) misijoms - /pardavimai <nickas>
                local sd = M.savaitesDiena(a.data)
                if not r.klaida and (sd == 6 or sd == 0) and not M.stabdyti then
                    eiga.tekstas = string.format("Dienos misijos: /pardavimai %s", a.nickas)
                    dzinutes.laukiama = { eile = {} }
                    prieiga.pauze()
                    siusti(string.format(KOMANDOS.pardavimaiZaidejo, a.nickas))
                    local pd = dzLaukti(LAUKTI_ILGIAUSIAI + 3)
                    if pd then M.pardavimuPuslapiai(r, a.data, pd) end
                    if prieiga.klaida then prieiga.klaida = nil end   -- be /pardavimai prieigos - tiesiog liks „Tikrinti“
                    dzinutes.laukiama = nil
                end
                -- nėra sąraše (pvz. jau išėjo iš darbo) - paliekam nežinomą, kad nebūtų „neįvykdyta“ be pagrindo
                local dv = M.darbuotojai[a.data] and M.darbuotojai[a.data][a.nickas:lower()]
                if dv then r.iskv, r.pard = dv.iskv, dv.pard end
                M.rezultatai[a.raktas] = r
                patikrinta = patikrinta + 1
                eiga.dabar, M.vyksta.dabar = eiga.dabar + 1, M.vyksta.dabar + 1
            end
            return nil
        end)
        dzinutes.laukiama, rinkimas.darbuotojai, dzinutes.chatas = nil, nil, nil
        if not pavyko then kl = "Klaida: " .. tostring(kl) end
        msIssaugoti()
        paketai.issaugoti()
        M.vyksta, M.klaida = nil, kl
        uzimtas = false
        if kl then
            klaida("Dienos misijos: " .. kl)
            baigtiEiga("nutraukta")
        else
            pranesimas(string.format("Dienos misijos: patikrinta %d anketų%s.", patikrinta, M.stabdyti and " (sustabdyta)" or ""))
            baigtiEiga(M.stabdyti and "nutraukta" or nil)
        end
    end)
end

-- Dev režimui
function misijos.atsitiktiniai()
    local anketos = {}
    for i = 0, 6 do
        local data = os.date(DATOS_FORMATAS, os.time() - i * 86400)
        for _ = 1, math.random(1, 4) do
            local n = VARDAI[math.random(#VARDAI)] .. "_" .. PAVARDES[math.random(#PAVARDES)]
            anketos[#anketos + 1] = { nickas = n, data = data, dataTekstas = data, autorius = n,
                nuotraukos = { "https://i.imgur.com/Pavyzd" .. math.random(1, 9) .. ".png" } }
        end
    end
    msPritaikyti(anketos, "Dev (atsitiktiniai)")
end

---------------------------------------------------------------- PAKETAI (/dstatistika kiekvienam darbuotojui)
-- Kiekvienai praėjusiai laikotarpio dienai: /visidarbuotojai <data> (kas dirba), tada kiekvienam tą dieną žaidusiam -
-- /dstatistika <nickas> <data> ("Paketai: N 0", pirmas skaičius - tos dienos). Kas 5 paketai - 1 %, daugiausia 10 %
-- per dieną. Tą dieną visai nežaidusiems (0 min, 0 iškvietimų, 0 pardavimų) serveris neklausiamas - 0 paketų.
-- Šiandienos statistiką serveris įkelia tik po 23:59, tad šiandiena netikrinama.
paketai.nuo, paketai.iki = new.char[16](), new.char[16]()
paketai.isskleista, paketai.bandyta = {}, {}
paketai.vyksta, paketai.stabdyti, paketai.klaida = nil, false, nil

function paketai.issaugoti()
    rasytiJson(FAILAI.paketai, { rezultatai = paketai.rezultatai })
end

-- ar dar reikia (per)tikrinti
local function pkNebaigta(r) return not r or r.klaida ~= nil end

-- laikotarpio darbuotojai: { {nickas, dienos = { {data, r, dv} }, paketai, proc, dienu, netikrinta} }
function paketai.lentele(nuoT, ikiT)
    local pagal, r = {}, {}
    for _, data in ipairs(misijos.dienos(nuoT, ikiT)) do
        for k, dv in pairs(misijos.darbuotojai[data] or {}) do
            local x = pagal[k]
            if not x then
                x = { nickas = dv.nickas, dienos = {}, paketai = 0, proc = 0, dienu = 0, netikrinta = 0 }
                pagal[k] = x
                r[#r + 1] = x
            end
            local rez = paketai.rezultatai[k .. "|" .. data]
            x.dienos[#x.dienos + 1] = { data = data, r = rez, dv = dv }
            if rez and not rez.klaida then
                x.paketai = x.paketai + (rez.paketai or 0)
                x.proc = x.proc + misijos.procentai(rez.paketai)
                if (rez.paketai or 0) > 0 then x.dienu = x.dienu + 1 end
            else
                x.netikrinta = x.netikrinta + 1
            end
        end
    end
    for _, x in ipairs(r) do table.sort(x.dienos, function(a, b) return a.data > b.data end) end
    table.sort(r, function(a, b)
        if a.proc ~= b.proc then return a.proc > b.proc end
        if a.paketai ~= b.paketai then return a.paketai > b.paketai end
        return a.nickas:lower() < b.nickas:lower()
    end)
    return r
end

-- Pliusams: [nickas:lower() .. "|" .. data] = procentai už tos dienos paketus
function paketai.procentuZemelapis()
    local z = {}
    for k, r in pairs(paketai.rezultatai) do
        if not r.klaida then z[k] = misijos.procentai(r.paketai) end
    end
    return z
end

-- kas dar netikrinta laikotarpyje: dienos be darbuotojų sąrašo, darbuotojai be rezultato
function paketai.trukstami(nuoT, ikiT)
    local dienos, zmones = {}, {}
    for _, data in ipairs(misijos.dienos(nuoT, ikiT)) do
        if not misijos.darbuotojai[data] then
            dienos[#dienos + 1] = data
        else
            for k, dv in pairs(misijos.darbuotojai[data]) do
                if pkNebaigta(paketai.rezultatai[k .. "|" .. data]) then
                    zmones[#zmones + 1] = { raktas = k .. "|" .. data, nickas = dv.nickas, data = data, dv = dv }
                end
            end
        end
    end
    table.sort(zmones, function(a, b) if a.data ~= b.data then return a.data < b.data end return a.raktas < b.raktas end)
    return dienos, zmones
end

function paketai.tikrinti(nuoT, ikiT)
    local K = paketai
    if uzimtas or rinkimas.pardavimai then return end
    local dienos, zmones = K.trukstami(nuoT, ikiT)
    if #dienos == 0 and #zmones == 0 then return end
    if nust.dev then
        for _, data in ipairs(dienos) do
            misijos.darbuotojai[data] = {}
            for _ = 1, math.random(5, 10) do
                local n = VARDAI[math.random(#VARDAI)] .. "_" .. PAVARDES[math.random(#PAVARDES)]
                misijos.darbuotojai[data][n:lower()] = { nickas = n, iskv = math.random(0, 6), pard = math.random(0, 9), viso = math.random(0, 500) }
            end
        end
        local _, visi = K.trukstami(nuoT, ikiT)
        for _, z in ipairs(visi) do K.rezultatai[z.raktas] = { paketai = math.random(0, 9) == 0 and 0 or math.random(0, 70), gauta = os.date("%Y-%m-%d %H:%M") } end
        pranesimas("(Dev) Paketai: sugeneruoti atsitiktiniai duomenys.")
        return
    end
    uzimtas, K.stabdyti, K.klaida = true, false, nil
    local viso = #dienos + #zmones
    pradetiEiga("Paketai", viso, false)   -- vyksta fone, lieka savo skiltyje
    prieiga.klaida = nil
    K.vyksta = { dabar = 0, viso = viso }
    lua_thread.create(function()
        local patikrinta = 0
        local pavyko, kl = pcall(function()
            for _, data in ipairs(dienos) do
                if K.stabdyti then return nil end
                eiga.tekstas = "Paketai: /visidarbuotojai " .. data
                if not misijos.gautiDarbuotojus(data) then return "Neturi prieigos prie /visidarbuotojai." end
                eiga.dabar, K.vyksta.dabar = eiga.dabar + 1, K.vyksta.dabar + 1
            end
            -- dabar jau žinom tų dienų darbuotojus
            local _, visi = K.trukstami(nuoT, ikiT)
            K.vyksta.viso = #dienos + #visi
            eiga.viso = K.vyksta.viso
            for _, z in ipairs(visi) do
                if K.stabdyti then return nil end
                local dv = z.dv
                if (dv.viso or 0) == 0 and (dv.iskv or 0) == 0 and (dv.pard or 0) == 0 then
                    K.rezultatai[z.raktas] = { paketai = 0, nezaide = true, gauta = os.date("%Y-%m-%d %H:%M") }
                else
                    eiga.tekstas = string.format("Paketai: /dstatistika %s %s", z.nickas, z.data)
                    local r, kl2 = misijos.uzklausti(z.nickas, z.data)
                    if not r then return kl2 end
                    if r.klaida then
                        K.rezultatai[z.raktas] = { klaida = r.klaida, komanda = r.komanda, gauta = r.gauta }
                    end
                    -- pavykus misijos.uzklausti pats įrašo paketus į paketai.rezultatai
                end
                patikrinta = patikrinta + 1
                eiga.dabar, K.vyksta.dabar = eiga.dabar + 1, K.vyksta.dabar + 1
            end
            return nil
        end)
        dzinutes.laukiama, rinkimas.darbuotojai, dzinutes.chatas = nil, nil, nil
        if not pavyko then kl = "Klaida: " .. tostring(kl) end
        K.issaugoti()
        msIssaugoti()   -- darbuotojų sąrašai laikomi kartu su dienos misijomis
        K.vyksta, K.klaida = nil, kl
        uzimtas = false
        if kl then
            klaida("Paketai: " .. kl)
            baigtiEiga("nutraukta")
        else
            pranesimas(string.format("Paketai: patikrinta %d%s.", patikrinta, K.stabdyti and " (sustabdyta)" or ""))
            baigtiEiga(K.stabdyti and "nutraukta" or nil)
        end
    end)
end

---------------------------------------------------------------- SAVAITĖS APŽVALGA
-- Visos savaitės (ar kito laikotarpio) prekeivių darbo suvestinė atskirame lange (forumui):
--   /visidarbuotojai <data>   - kiekvieno darbuotojo iškvietimai, pardavimai, minutės su uniforma, darbo pelnas (D. p.)
--   /statistika <data>        - ką visas darbas pardavė tą dieną ("AK-47: 400", "Kanapių: 0 g.", ...)
--   /dstatistika <nick> <data> - paketai (bendri su Paketų skiltimi)
--   /dirbau <nickas>          - tik nauji / išėję pagal sąrašus: kada įsidarbino, ar tikrai išėjo ir kada
-- Įspėjimų ir blogų kainų savininkas apžvalgoje nenori.
-- Duomenys kaupiami (išsaugomi), tad pakartotinai klausiama tik to, ko trūksta.
local apzvalga = {
    nuo = new.char[16](), iki = new.char[16](),
    statistika = {},      -- [data] = { prekes = { {pav, kiekis, vnt} }, gauta }
    dirbau = {},          -- [nickas:lower()] = { nickas, ivykiai = { {tipas, data, darbas} } (prekeivio, naujausi pirmi), gauta, laikas } | { klaida }
    DIRBAU_GALIOJA = 30 * 60,   -- s: /dirbau, gautas dar laikotarpiui nesibaigus, perklausiamas po tiek laiko
    DIRBAU_TIPAI = { { "Įsidarbinta", "isidarbino" }, { "Paliktas darbas", "paliko" }, { "Išmestas iš darbo", "ismestas" } },
    vyksta = nil, stabdyti = false, klaida = nil,
    atidaryta = new.bool(false), cache = nil,
}

-- diena prieš laikotarpį: jos darbuotojų sąrašas lyginamas su laikotarpio - taip randami nauji ir išėję
function apzvalga.pries(nuoT)
    local t = datosLaikas(nuoT or "")
    return t and os.date(DATOS_FORMATAS, t - 86400) or nil
end

function apzvalga.issaugoti()
    rasytiJson(FAILAI.apzvalga, { statistika = apzvalga.statistika, dirbau = apzvalga.dirbau })
end

-- /dirbau lango eilutė (cp1257) -> { tipas, data, darbas } arba nil
--   "Įsidarbinta 2024-11-17 19:07:06 „Prekeivis" dir: Giedrius_Gangs", "Paliktas darbas 2025-11-11 22:37:13 „Cosa Nostra" dir: "
function apzvalga.dirbauEilute(eil)
    local t = apkarpyti(nuimtiSpalvas(dzU8((tostring(eil):gsub("\r$", "")))))
    for _, tp in ipairs(apzvalga.DIRBAU_TIPAI) do
        if t:sub(1, #tp[1]) == tp[1] then
            local data, po = t:sub(#tp[1] + 1):match("^%s*(%d%d%d%d%-%d%d%-%d%d)%s+[%d:]+%s*(.*)$")
            if not data then return nil end
            -- darbas tarp kabučių („Prekeivis" arba „Prekeivis“); kabutės nuimamos, kad ir kokios
            local darbas = (po:match("^(.-)%s*dir:") or po):gsub("„", ""):gsub("“", ""):gsub("”", ""):gsub('["\132\147\148]', "")
            return { tipas = tp[2], data = data, darbas = apkarpyti(darbas) }
        end
    end
    return nil
end

-- ar tai prekeivių darbas (tuščias pavadinimas - senasis „Narkotikų prekeiviai“)
function apzvalga.prekeivio(darbas)
    local d = tostring(darbas or ""):lower()
    return d == "" or d:find("prekeiv", 1, true) ~= nil or d:find("narkotik", 1, true) ~= nil
end

-- prekeivio įvykiai (naujausi pirmi) -> { isidarbino = data, baige = data (jei paskutinis - išėjimas), kaip }
function apzvalga.dirbauBusena(ivykiai)
    local r = {}
    for _, e in ipairs(ivykiai or {}) do
        if e.tipas == "isidarbino" then
            r.isidarbino = e.data
            break
        elseif not r.baige then
            r.baige, r.kaip = e.data, e.tipas
        end
    end
    return r
end

-- nauji / išėję pagal darbuotojų sąrašus (diena prieš laikotarpį ir paskutinė diena): naujiK, isejoK = { [k] = nickas }
-- arba nil, jei sąrašų dar nėra. Tikslumui - /dirbau (apzvalga.dirbau).
-- Trečias rezultatas - perIsnaujo = { [k] = true }: buvo sąraše prieš laikotarpį, bet kurią dieną dingo ir vėl atsirado
-- (išmestas ir vėl priimtas) - galimai naujas, bet rodomas tik /dirbau patvirtinus.
function apzvalga.kaita(nuoT, ikiT)
    local dienos = misijos.dienos(nuoT, ikiT)
    local pirma, paskutine = dienos[1], dienos[#dienos]
    local pries = pirma and misijos.darbuotojai[apzvalga.pries(pirma)]
    local pab = paskutine and misijos.darbuotojai[paskutine]
    if not pries or not pab then return nil end
    local visi = {}
    for _, d in ipairs(dienos) do
        for k, dv in pairs(misijos.darbuotojai[d] or {}) do visi[k] = dv.nickas end
    end
    local nauji, isejo, perIsnaujo = {}, {}, {}
    for k, n in pairs(visi) do
        if not pries[k] then nauji[k] = n end
        if not pab[k] then isejo[k] = n end
        -- tarpas sąrašuose prieš paskutinį pasirodymą (pvz. išmestas 12-04, vėl priimtas 12-05)
        if pries[k] then
            local paskutinis = 0
            for i, d in ipairs(dienos) do if (misijos.darbuotojai[d] or {})[k] then paskutinis = i end end
            for i = 1, paskutinis - 1 do
                local z = misijos.darbuotojai[dienos[i]]
                if z and not z[k] then nauji[k], perIsnaujo[k] = n, true break end
            end
        end
    end
    for k, dv in pairs(pries) do if not pab[k] then isejo[k] = dv.nickas end end
    return nauji, isejo, perIsnaujo
end

-- /statistika langas (cp1257) -> { prekes } arba nil
--   "2026-12-11 parduota:", "AK-47: 400", "Kanapių: 0 g.", "Heroino: 0 mg."
function apzvalga.statistikosLangas(tekstas)
    local prekes = {}
    for eil in (tostring(tekstas) .. "\n"):gmatch("(.-)\n") do
        local t = apkarpyti(nuimtiSpalvas(dzU8((eil:gsub("\r$", "")))))
        if not t:find("parduota", 1, true) then
            local pav, sk, vnt = t:match("^([^:]+):%s*([%d%.,]+)%s*(%S*)")
            if pav then
                prekes[#prekes + 1] = { pav = apkarpyti(pav), kiekis = tonumber((sk:gsub("[%.,]", ""))) or 0, vnt = (vnt:gsub("%.$", "")) }
            end
        end
    end
    return #prekes > 0 and prekes or nil
end

-- laukia vieno lango (iš lua_thread), grąžina langą arba nil
local function apzLangas(komanda)
    dzinutes.laukiama = { eile = {} }
    prieiga.pauze()
    siusti(komanda)
    local d = dzLaukti(LAUKTI_ILGIAUSIAI + 3)
    if d then dzUzdaryti(d) end
    dzinutes.laukiama = nil
    return d
end

-- ko trūksta laikotarpiui
function apzvalga.trukstami(nuoT, ikiT)
    local t = { darbuotojai = {}, statistika = {} }
    local dienos = misijos.dienos(nuoT, ikiT)
    local function sarasas(data)
        local z = misijos.darbuotojai[data]
        -- senesni sąrašai neturėjo darbo pelno (dp) - perrenkam
        local beDp = false
        if z then for _, dv in pairs(z) do if dv.dp == nil then beDp = true end break end end
        if not z or beDp then t.darbuotojai[#t.darbuotojai + 1] = data end
        return z
    end
    local pries = #dienos > 0 and apzvalga.pries(dienos[1])
    if pries then sarasas(pries) end
    for _, data in ipairs(dienos) do
        sarasas(data)
        if not apzvalga.statistika[data] then t.statistika[#t.statistika + 1] = data end
    end
    -- /dirbau tik naujiems / išėjusiems pagal sąrašus
    t.dirbau = {}
    local naujiK, isejoK = apzvalga.kaita(nuoT, ikiT)
    if naujiK then
        local riba, buvo = (ikiT or "") .. " 23:59", {}
        for _, sar in ipairs({ naujiK, isejoK }) do
            for k, n in pairs(sar) do
                local b = apzvalga.dirbau[k]
                if not buvo[k] and (not b or b.klaida or ((b.gauta or "") <= riba and os.time() - (b.laikas or 0) > apzvalga.DIRBAU_GALIOJA)) then
                    buvo[k] = true
                    t.dirbau[#t.dirbau + 1] = n
                end
            end
        end
        table.sort(t.dirbau, function(a, b) return a:lower() < b:lower() end)
    end
    t.dienos = dienos
    t.viso = #t.darbuotojai + #t.statistika + #t.dirbau
    return t
end

-- /dirbau <nickas> (iš lua_thread): prekeivio įvykiai (naujausi pirmi) arba nil, jei langas neatėjo.
-- Verčia iki 3 puslapių, kol randa, kada įsidarbino prekeiviu.
local function apzDirbau(nickas)
    dzinutes.laukiama = { eile = {} }
    prieiga.pauze()
    siusti(string.format(KOMANDOS.dirbau, nickas))
    local d = dzLaukti(LAUKTI_ILGIAUSIAI + 3)
    local gauta, ivykiai = d ~= nil, {}
    for psl = 1, 3 do
        if not d then break end
        local rasta = false
        for eil in (tostring(d.tekstas) .. "\n"):gmatch("(.-)\n") do
            local e = apzvalga.dirbauEilute(eil)
            if e and apzvalga.prekeivio(e.darbas) then
                ivykiai[#ivykiai + 1] = e
                if e.tipas == "isidarbino" then rasta = true end
            end
        end
        local toliau = d.m1:find("Toliau", 1, true) and 1 or (d.m2:find("Toliau", 1, true) and 0 or nil)
        if rasta or not toliau or psl == 3 then break end
        dzAtsakyti(d, toliau, 0)
        d = dzLaukti(LAUKTI_ILGIAUSIAI + 3)
    end
    -- uždarom: ne tuo mygtuku, kuris „Toliau“
    if d then dzAtsakyti(d, d.m2:find("Toliau", 1, true) and 1 or 0) end
    dzinutes.laukiama = nil
    return gauta and ivykiai or nil
end

-- kiek ko trūksta (skilčiai ir langui): { viso, dalys = { "3 d. /statistika", ... } }
function apzvalga.kiekTruksta(nuoT, ikiT)
    local t = apzvalga.trukstami(nuoT, ikiT)
    local _, pk = paketai.trukstami(nuoT, ikiT)
    local dalys = {}
    if #t.darbuotojai > 0 then dalys[#dalys + 1] = #t.darbuotojai .. " d. darbuotojų sąrašų" end
    if #t.statistika > 0 then dalys[#dalys + 1] = #t.statistika .. " d. /statistika" end
    if #pk > 0 then dalys[#dalys + 1] = #pk .. " paketų" end
    if #t.dirbau > 0 then dalys[#dalys + 1] = #t.dirbau .. " /dirbau" end
    return { viso = t.viso + #pk, dalys = dalys }
end

-- analizė iš naujo: išmetam visus laikotarpio duomenis ir renkam viską dar kartą
-- (darbuotojų sąrašus, /statistika, paketus, naujų / išėjusių /dirbau)
function apzvalga.isNaujo(nuoT, ikiT)
    local A = apzvalga
    if uzimtas or A.vyksta or rinkimas.pardavimai or pardavimai.kraunama then
        klaida("Palauk, kol baigsis ankstesnis veiksmas.") return
    end
    local dienos = misijos.dienos(nuoT, ikiT)
    if #dienos == 0 then A.klaida = "Pasirink praėjusias dienas (šiandienos statistika – tik po 23:59)." return end
    local naujiK, isejoK = A.kaita(nuoT, ikiT)
    for k in pairs(naujiK or {}) do A.dirbau[k] = nil end
    for k in pairs(isejoK or {}) do A.dirbau[k] = nil end
    for _, d in ipairs(dienos) do
        for k in pairs(misijos.darbuotojai[d] or {}) do paketai.rezultatai[k .. "|" .. d] = nil end
        misijos.darbuotojai[d] = nil
        A.statistika[d] = nil
    end
    local pries = A.pries(dienos[1])
    if pries then misijos.darbuotojai[pries] = nil end
    A.cache = nil
    A.rinkti(nuoT, ikiT)
end

function apzvalga.rinkti(nuoT, ikiT)
    local A = apzvalga
    if uzimtas or rinkimas.pardavimai then klaida("Palauk, kol baigsis ankstesnis veiksmas.") return end
    local dienos = misijos.dienos(nuoT, ikiT)
    if #dienos == 0 then A.klaida = "Pasirink praėjusias dienas (šiandienos statistika – tik po 23:59)." return end
    if nust.dev then A.atsitiktiniai(dienos, A.pries(dienos[1])) return end
    uzimtas, A.stabdyti, A.klaida = true, false, nil
    prieiga.klaida = nil
    A.vyksta = { dabar = 0, viso = 1, tekstas = "Pradedama..." }
    pradetiEiga("Savaitės apžvalga", 1, false)
    lua_thread.create(function()
        local pavyko, kl = pcall(function()
            local function zingsnis(tekstas)
                A.vyksta.tekstas, eiga.tekstas = tekstas, "Apžvalga: " .. tekstas
            end
            local function kitas() A.vyksta.dabar, eiga.dabar = A.vyksta.dabar + 1, eiga.dabar + 1 end
            local t = A.trukstami(nuoT, ikiT)
            A.vyksta.viso = #t.darbuotojai + #t.statistika
            eiga.viso = A.vyksta.viso
            -- 1. darbuotojai kiekvienai dienai (ir dienai prieš - naujiems rasti)
            for _, data in ipairs(t.darbuotojai) do
                if A.stabdyti then return nil end
                zingsnis("/visidarbuotojai " .. data)
                if not misijos.gautiDarbuotojus(data) then return "Neturi prieigos prie /visidarbuotojai." end
                kitas()
            end
            -- 2. /statistika kiekvienai dienai
            for _, data in ipairs(t.statistika) do
                if A.stabdyti then return nil end
                zingsnis("/statistika " .. data)
                local d = apzLangas(string.format(KOMANDOS.statistika, data))
                if prieiga.klaida then return "Neturi prieigos prie /statistika." end
                local prekes = d and A.statistikosLangas(d.tekstas)
                if prekes then A.statistika[data] = { prekes = prekes, gauta = os.date("%Y-%m-%d %H:%M") } end
                kitas()
            end
            -- 3. paketai (tie patys, kaip Paketų skiltyje)
            local _, zmones = paketai.trukstami(nuoT, ikiT)
            local t2 = A.trukstami(nuoT, ikiT)
            A.vyksta.viso = A.vyksta.dabar + #zmones + #t2.dirbau
            eiga.viso = A.vyksta.viso
            for _, z in ipairs(zmones) do
                if A.stabdyti then return nil end
                local dv = z.dv
                if (dv.viso or 0) == 0 and (dv.iskv or 0) == 0 and (dv.pard or 0) == 0 then
                    paketai.rezultatai[z.raktas] = { paketai = 0, nezaide = true, gauta = os.date("%Y-%m-%d %H:%M") }
                else
                    zingsnis(string.format("/dstatistika %s %s", z.nickas, z.data))
                    local r, kl2 = misijos.uzklausti(z.nickas, z.data)
                    if not r then return kl2 end
                    if r.klaida then paketai.rezultatai[z.raktas] = { klaida = r.klaida, komanda = r.komanda, gauta = r.gauta } end
                end
                kitas()
            end
            -- 4. /dirbau naujiems / išėjusiems pagal sąrašus
            for _, n in ipairs(t2.dirbau) do
                if A.stabdyti then return nil end
                zingsnis("/dirbau " .. n)
                local ivykiai = apzDirbau(n)
                if prieiga.klaida then return "Neturi prieigos prie /dirbau." end
                local dabar = os.date("%Y-%m-%d %H:%M")
                A.dirbau[n:lower()] = ivykiai and { nickas = n, ivykiai = ivykiai, gauta = dabar, laikas = os.time() }
                    or { nickas = n, klaida = true, gauta = dabar, laikas = os.time() }
                kitas()
            end
            return nil
        end)
        dzinutes.laukiama, rinkimas.darbuotojai = nil, nil
        if not pavyko then kl = "Klaida: " .. tostring(kl) end
        A.issaugoti()
        paketai.issaugoti()
        msIssaugoti()
        A.vyksta, A.klaida = nil, kl
        uzimtas = false
        if kl then
            klaida("Savaitės apžvalga: " .. kl)
            baigtiEiga("nutraukta")
        else
            pranesimas("Savaitės apžvalga surinkta" .. (A.stabdyti and " (sustabdyta)." or "."))
            baigtiEiga(A.stabdyti and "nutraukta" or nil)
        end
    end)
end

-- visa suvestinė iš sukauptų duomenų (piešimui)
function apzvalga.suvestine(nuoT, ikiT)
    local S = { dienos = misijos.dienos(nuoT, ikiT), zmones = {}, dienuDuomenys = {}, prekes = {},
        visi = { iskv = 0, pard = 0, uniforma = 0, viso = 0, dp = 0, paketai = 0, proc = 0, darbo = 0, misijos = 0, pliusai = 0 },
        trukstaSarasu = 0, trukstaStatistikos = 0, nauji = nil, isejo = nil }
    local pagal = {}
    -- pliusai kaip Pliusų skiltyje: kas 2 iškv., kas 3 pard., kas 100 min su uniforma (tą dieną surinkus 2 iškv. arba
    -- 3 pard.) + paketų procentai + įvykdytos dienos misijos (iš Dienos misijų skilties)
    local msZ = misijos.procentuZemelapis()
    local function zmogus(k, nickas)
        local x = pagal[k]
        if not x then
            x = { nickas = nickas, iskv = 0, pard = 0, uniforma = 0, viso = 0, dp = 0, paketai = 0, proc = 0, dienu = 0,
                darbo = 0, misijos = 0, pliusai = 0, netikrinta = 0 }
            pagal[k] = x
            S.zmones[#S.zmones + 1] = x
        end
        return x
    end
    for _, data in ipairs(S.dienos) do
        local dd = { data = data, iskv = 0, pard = 0, uniforma = 0, dp = 0, paketai = 0, zmoniu = 0, pliusai = 0 }
        S.dienuDuomenys[#S.dienuDuomenys + 1] = dd
        local z = misijos.darbuotojai[data]
        if not z then S.trukstaSarasu = S.trukstaSarasu + 1 end
        for k, dv in pairs(z or {}) do
            local x = zmogus(k, dv.nickas)
            x.iskv, x.pard = x.iskv + (dv.iskv or 0), x.pard + (dv.pard or 0)
            x.uniforma, x.viso, x.dp = x.uniforma + (dv.uniforma or 0), x.viso + (dv.viso or 0), x.dp + (dv.dp or 0)
            if (dv.viso or 0) > 0 then x.dienu = x.dienu + 1 dd.zmoniu = dd.zmoniu + 1 end
            local pi, pp, pm = pliusai.dienos({ iskv = dv.iskv or 0, pard = dv.pard or 0, uniforma = dv.uniforma or 0 })
            local pl = pi + pp + pm
            x.darbo = x.darbo + pl
            local p = paketai.rezultatai[k .. "|" .. data]
            if p and not p.klaida then
                local pr = misijos.procentai(p.paketai)
                x.paketai, x.proc = x.paketai + (p.paketai or 0), x.proc + pr
                dd.paketai = dd.paketai + (p.paketai or 0)
                pl = pl + pr
            else
                x.netikrinta = x.netikrinta + 1
            end
            local ms = msZ[k .. "|" .. data] or 0
            x.misijos, pl = x.misijos + ms, pl + ms
            x.pliusai, dd.pliusai = x.pliusai + pl, dd.pliusai + pl
            dd.iskv, dd.pard, dd.uniforma, dd.dp = dd.iskv + (dv.iskv or 0), dd.pard + (dv.pard or 0), dd.uniforma + (dv.uniforma or 0), dd.dp + (dv.dp or 0)
        end
        -- /statistika
        local st = apzvalga.statistika[data]
        for _, pr in ipairs(st and st.prekes or {}) do
            local e = S.prekes[pr.pav]
            if not e then
                e = { pav = pr.pav, kiekis = 0, vnt = pr.vnt, dienos = {} }
                S.prekes[pr.pav] = e
                S.prekes[#S.prekes + 1] = e
            end
            e.kiekis = e.kiekis + pr.kiekis
            e.dienos[data] = (e.dienos[data] or 0) + pr.kiekis
        end
        if not st then S.trukstaStatistikos = S.trukstaStatistikos + 1 end
    end
    local pirma, paskutine = S.dienos[1], S.dienos[#S.dienos]
    -- nauji / išėję: pagal sąrašus (diena prieš laikotarpį, paskutinė diena), patikslinta /dirbau:
    -- naujas - įsidarbino laikotarpyje (data), išėjo - paskutinis /dirbau įvykis - palikimas / išmetimas laikotarpyje
    local naujiK, isejoK, perIsnaujo = apzvalga.kaita(nuoT, ikiT)
    if naujiK then
        S.nauji, S.isejo = {}, {}
        local paskDiena = ikiT or paskutine
        for k, n in pairs(naujiK) do
            local b = apzvalga.dirbau[k]
            local bus = b and not b.klaida and apzvalga.dirbauBusena(b.ivykiai) or nil
            local data = bus and bus.isidarbino
            -- dingusiems ir vėl atsiradusiems - tik su /dirbau patvirtinimu (įsidarbino laikotarpyje)
            local rodyti = not (bus and data and data < pirma)
            if perIsnaujo[k] and not (bus and data and data >= pirma) then rodyti = false end
            if rodyti then
                S.nauji[#S.nauji + 1] = { nickas = n, data = data }
                if pagal[k] then pagal[k].naujas = data or true end
            end
        end
        for k, n in pairs(isejoK) do
            local b = apzvalga.dirbau[k]
            if b and not b.klaida then
                local bus = apzvalga.dirbauBusena(b.ivykiai)
                if bus.baige and bus.baige >= pirma and bus.baige <= paskDiena then
                    S.isejo[#S.isejo + 1] = { nickas = n, data = bus.baige, kaip = bus.kaip }
                    if pagal[k] then pagal[k].isejo = bus.baige end
                end
            else
                -- dar netikrinta per /dirbau - pagal sąrašus
                S.isejo[#S.isejo + 1] = { nickas = n }
                if pagal[k] then pagal[k].isejo = true end
            end
        end
        local function rik(a, b) return a.nickas:lower() < b.nickas:lower() end
        table.sort(S.nauji, rik)
        table.sort(S.isejo, rik)
    end
    -- sumos: kiekvienas laukas atskirai (be S.visi[f] = S.visi[f] + x[f] - žaidime, LuaJIT, ta forma davė
    -- vieno darbuotojo skaičius vietoj sumos)
    local iskv, pard, uniforma, viso, dp, pak, proc, darbo, msj, pl = 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    for i = 1, #S.zmones do
        local x = S.zmones[i]
        iskv, pard, uniforma, viso = iskv + x.iskv, pard + x.pard, uniforma + x.uniforma, viso + x.viso
        dp, pak, proc = dp + x.dp, pak + x.paketai, proc + x.proc
        darbo, msj, pl = darbo + x.darbo, msj + x.misijos, pl + x.pliusai
    end
    S.visi = { iskv = iskv, pard = pard, uniforma = uniforma, viso = viso, dp = dp, paketai = pak, proc = proc,
        darbo = darbo, misijos = msj, pliusai = pl }
    -- reitingas: pliusai, tada pardavimai + iškvietimai, tada minutės su uniforma
    table.sort(S.zmones, function(a, b)
        if a.pliusai ~= b.pliusai then return a.pliusai > b.pliusai end
        local sa, sb = a.pard + a.iskv, b.pard + b.iskv
        if sa ~= sb then return sa > sb end
        if a.uniforma ~= b.uniforma then return a.uniforma > b.uniforma end
        return a.nickas:lower() < b.nickas:lower()
    end)
    S.aktyviu = 0
    for _, x in ipairs(S.zmones) do if x.dienu > 0 then S.aktyviu = S.aktyviu + 1 end end
    return S
end

-- suvestinė skaičiuojama be JIT (žr. sumas aukščiau): kviečiama kas 0,5 s, tai greičio nereikia
if jit and jit.off then jit.off(apzvalga.suvestine, true) end

-- Dev režimui
function apzvalga.atsitiktiniai(dienos, pries)
    local zmones, buvo = {}, {}
    for _ = 1, 60 do
        local n = VARDAI[math.random(#VARDAI)] .. "_" .. PAVARDES[math.random(#PAVARDES)]
        if not buvo[n] then buvo[n] = true zmones[#zmones + 1] = n end
        if #zmones >= 12 then break end
    end
    if pries then
        local z = {}
        for i, n in ipairs(zmones) do if i > 2 then z[n:lower()] = { nickas = n, iskv = 0, pard = 0, viso = 0, uniforma = 0, dp = 0 } end end
        z["senas_darbuotojas"] = { nickas = "Senas_Darbuotojas", iskv = 0, pard = 0, viso = 0, uniforma = 0, dp = 0 }
        misijos.darbuotojai[pries] = z
    end
    local PREKES = { { "AK-47", "" }, { "Sniper Rifle", "" }, { "Shotgun", "" }, { "Tec-9", "" }, { "Desert Eagle", "" },
        { "Silenced Pistol", "" }, { "9mm Pistol", "" }, { "Golfo lazda", "" }, { "Beisbolo lazda", "" }, { "Katana", "" },
        { "Kanapių", "g" }, { "Heroino", "mg" }, { "Kokaino", "mg" } }
    for _, data in ipairs(dienos) do
        local z = {}
        for _, n in ipairs(zmones) do
            if math.random() < 0.75 then
                local viso = math.random(20, 600)
                z[n:lower()] = { nickas = n, iskv = math.random(0, 8), pard = math.random(0, 14), viso = viso,
                    uniforma = math.random(0, viso), dp = math.random(0, 40) * 50000 }
                paketai.rezultatai[n:lower() .. "|" .. data] = { paketai = math.random(0, 40), gauta = os.date("%Y-%m-%d %H:%M") }
            else
                -- sąraše visi darbuotojai, tik tą dieną nežaidė
                z[n:lower()] = { nickas = n, iskv = 0, pard = 0, viso = 0, uniforma = 0, dp = 0 }
                paketai.rezultatai[n:lower() .. "|" .. data] = { paketai = 0, nezaide = true, gauta = os.date("%Y-%m-%d %H:%M") }
            end
        end
        misijos.darbuotojai[data] = z
        local prekes = {}
        for _, p in ipairs(PREKES) do
            prekes[#prekes + 1] = { pav = p[1], vnt = p[2], kiekis = math.random() < 0.3 and 0 or math.random(1, p[2] ~= "" and 60 or 15) * (p[2] ~= "" and 100 or 50) }
        end
        apzvalga.statistika[data] = { prekes = prekes, gauta = os.date("%Y-%m-%d %H:%M") }
    end
    for i, n in ipairs(zmones) do
        local senai = os.date(DATOS_FORMATAS, os.time() - math.random(30, 300) * 86400)
        local iv = { { tipas = "isidarbino", data = i <= 2 and dienos[math.random(#dienos)] or senai, darbas = "Prekeivis" } }
        if i == 3 then table.insert(iv, 1, { tipas = "paliko", data = dienos[#dienos - 1] or dienos[1], darbas = "Prekeivis" }) end
        apzvalga.dirbau[n:lower()] = { nickas = n, ivykiai = iv, gauta = os.date("%Y-%m-%d %H:%M"), laikas = os.time() }
    end
    apzvalga.dirbau["senas_darbuotojas"] = { nickas = "Senas_Darbuotojas", gauta = os.date("%Y-%m-%d %H:%M"), laikas = os.time(),
        ivykiai = { { tipas = "ismestas", data = dienos[1], darbas = "Prekeivis" }, { tipas = "isidarbino", data = "2026-01-01", darbas = "Prekeivis" } } }
    pranesimas("(Dev) Savaitės apžvalga: sugeneruoti atsitiktiniai duomenys.")
end

---------------------------------------------------------------- UI: BŪSENA
local ui = {
    atidarytas = new.bool(false),
    skirtukas = "pagrindinis",
    -- patvirtinimo langas
    patvirtinimas = nil,      -- { klausimas, veiksmas }
    atidarytiPatvirtinima = false,
}

local function irasyti(buferis, tekstas)
    ffi.copy(buferis, tostring(tekstas or ""))
end

local function skaityti(buferis)
    return apkarpyti(ffi.string(buferis))
end

KONST.SKIRTUKAI = {
    { id = "pagrindinis", pavadinimas = "Pagrindinis" },
    { id = "statusas",    pavadinimas = "Statusas", dinaminis = true },
    { grupe = "Prekeiviai" },
    { id = "pardavimai",  pavadinimas = "Pardavimai" },
    { id = "pliusai",     pavadinimas = "Pliusai" },
    { id = "misijos",     pavadinimas = "Dienos misijos" },
    { id = "paketai",     pavadinimas = "Paketai" },
    { id = "apzvalga",    pavadinimas = "Savaitės apžvalga" },
    { grupe = "Direktorius" },
    { id = "dzinute",     pavadinimas = "/dzinute" },
    { id = "dzinute2",    pavadinimas = "/dzinute2" },
    { id = "rlogas",      pavadinimas = "/rlogas" },
    { id = "reklama",     pavadinimas = "Reklama" },
    { id = "respawn",     pavadinimas = "Respawn" },
    { grupe = "Kita" },
    { id = "nustatymai",  pavadinimas = "Nustatymai" },
    { id = "pakeitimai",  pavadinimas = "Pakeitimai" },
}

local function atidarytiMeniu(skirtukas)
    if not ui.atidarytas[0] then
        pardavimai.matomas = false    -- Pardavimų skiltyje patikrinama, ar duomenys nepaseno
    end
    if skirtukas then
        ui.skirtukas = skirtukas
        statusas.perjungti = false   -- aiškiai nurodytas skirtukas svarbesnis už "Statusas"
    end
    ui.atidarytas[0] = true
end

local function paklausti(klausimas, veiksmas)
    ui.patvirtinimas = { klausimas = klausimas, veiksmas = veiksmas }
    ui.atidarytiPatvirtinima = true
end

---------------------------------------------------------------- UI: PAGALBINĖS
local titulinisSriftas = nil   -- storas, didesnis šriftas pavadinimo juostai ir skilčių antraštėms
local SPALVA_AKCENTAS = imgui.ImVec4(0.33, 0.62, 0.98, 1.00)   -- pažymėjimai, skyrių antraštės, varnelės
local SPALVA_ZALIA   = imgui.ImVec4(0.30, 0.85, 0.30, 1.00)
local SPALVA_RAUDONA = imgui.ImVec4(1.00, 0.30, 0.30, 1.00)
local SPALVA_GELTONA = imgui.ImVec4(1.00, 0.82, 0.30, 1.00)

local function langoAlfa()
    imgui.GetStyle().Colors[imgui.Col.WindowBg] = imgui.ImVec4(0, 0, 0, nust.langoAlfa)
end

local function duomenuBusena(d)
    if d.surinkta then
        imgui.TextDisabled((("Duomenys surinkti: " .. d.surinkta):gsub("%%", "%%%%")))
    elseif d.atsitiktiniai then
        imgui.TextColored(SPALVA_GELTONA, "Dev režimas: rodomi atsitiktiniai duomenys.")
    else
        imgui.TextColored(SPALVA_GELTONA, "Informacija dar nesurinkta. Spausk \"Atnaujinti informaciją\".")
    end
end

-- tekstas be printf formatavimo (kad "%" nesugadintų); antraste = true - storu, didesniu šriftu (skilties pavadinimas)
local function T(tekstas, spalva, antraste)
    tekstas = tostring(tekstas or "")
    if antraste and titulinisSriftas then imgui.PushFont(titulinisSriftas) end
    if spalva then
        imgui.TextColored(spalva, (tekstas:gsub("%%", "%%%%")))
    else
        imgui.TextUnformatted(tekstas)
    end
    if antraste and titulinisSriftas then imgui.PopFont() end
end

local function TPilkas(tekstas)
    imgui.TextDisabled((tostring(tekstas or ""):gsub("%%", "%%%%")))
end

-- SetTooltip tekstą laiko formato eilute: „%“ (pvz. „+1 %“) be šito virsta šiukšlėmis
local function uzuomina(tekstas)
    imgui.SetTooltip((tostring(tekstas or ""):gsub("%%", "%%%%")))
end

local function spalvotasMygtukas(tekstas, spalva, dydis)
    imgui.PushStyleColor(imgui.Col.Button, spalva)
    imgui.PushStyleColor(imgui.Col.ButtonHovered,
        imgui.ImVec4(math.min(spalva.x + 0.1, 1), math.min(spalva.y + 0.1, 1), math.min(spalva.z + 0.1, 1), 1))
    imgui.PushStyleColor(imgui.Col.ButtonActive, spalva)
    local paspausta = imgui.Button(tekstas, dydis or imgui.ImVec2(0, 0))
    imgui.PopStyleColor(3)
    return paspausta
end

local MYGTUKAS_ZALIAS   = imgui.ImVec4(0.15, 0.55, 0.15, 1.00)
local MYGTUKAS_RAUDONAS = imgui.ImVec4(0.65, 0.12, 0.12, 1.00)

local function plotis() return imgui.GetContentRegionAvail().x end

-- Lentelės stulpeliai be tempiamų ribų. imgui leidžia tempti tik stulpelius su rėmeliais,
-- o mūsų pločiai nustatomi kas kadrą, todėl tempiant lentelė "subyrėdavo".
-- Stulpeliai kuriami be rėmelių, o skiriamąsias linijas piešiam patys.
local lentelesLinijos = nil
local function lentelesStulpeliai(kiek, id, linijos)
    imgui.Columns(kiek, id, false)
    if linijos and kiek > 1 then
        lentelesLinijos = { kiek = kiek, y = imgui.GetCursorScreenPos().y }
    else
        lentelesLinijos = nil
    end
end

local function stulpeliuPabaiga()
    local l = lentelesLinijos
    lentelesLinijos = nil
    if l then
        local wp, ws = imgui.GetWindowPos(), imgui.GetWindowSize()
        local y2 = imgui.GetCursorScreenPos().y - imgui.GetStyle().ItemSpacing.y
        if y2 > l.y then
            local dl = imgui.GetWindowDrawList()
            local spalva = imgui.ColorConvertFloat4ToU32(imgui.GetStyle().Colors[imgui.Col.Separator])
            dl:PushClipRect(wp, imgui.ImVec2(wp.x + ws.x, wp.y + ws.y), false)
            for n = 1, l.kiek - 1 do
                local x = math.floor(wp.x + imgui.GetColumnOffset(n)) + 0.5
                dl:AddLine(imgui.ImVec2(x, l.y), imgui.ImVec2(x, y2), spalva)
            end
            dl:PopClipRect()
        end
    end
    imgui.Columns(1)
end

-- pirmojo stulpelio plotis pagal ilgiausią tekstą
local function stulpelioPlotis(sarasas, min)
    local w = min or 0
    for _, k in ipairs(sarasas) do w = math.max(w, imgui.CalcTextSize(k[1]).x) end
    return w + 20
end

local function eigosJuosta()
    if not eiga.tekstas then return false end
    local dalis = eiga.viso > 0 and (eiga.dabar / eiga.viso) or 0
    imgui.ProgressBar(dalis, imgui.ImVec2(-1, 0),
        string.format("%s (%d/%d)", eiga.tekstas, eiga.dabar, eiga.viso))
    return true
end

-- tekstas į iškarpinę (imgui tikisi UTF-8, Windows'e išlieka lietuviškos raidės ir €)
local kopijavimas = { raktas = nil, t = -10 }

function kopijavimas.kopijuoti(tekstas, raktas)
    if imgui.SetClipboardText then
        imgui.SetClipboardText(tekstas)
    elseif setClipboardText then
        setClipboardText(saugusLtu(tekstas))
    end
    kopijavimas.raktas, kopijavimas.t = raktas, localClock()
end

-- užuomina po pele: "Spausk, kad nukopijuotum" arba "Nukopijuota!"
function kopijavimas.uzuomina(raktas)
    if not imgui.IsItemHovered() then return end
    if kopijavimas.raktas == raktas and localClock() - kopijavimas.t < 1.5 then
        uzuomina("Nukopijuota!")
    else
        uzuomina("Spausk, kad nukopijuotum eilutę")
    end
end

---------------------------------------------------------------- PAKEITIMAI
-- Po kiekvieno atnaujinimo čia pridedamas naujas įrašas (ir pakeičiamas script_version).
-- Versijų istorija (naujausia viršuje). Rodoma skiltyje „Pakeitimai“.
local PAKEITIMAI = {
    { versija = "1.13.7", pavadinimas = "Procentai vietoj pliusų", pakeitimai = {
        "Savaitės apžvalgoje vietoj „pliusų“ rašomi procentai: langelis „Procentai“ (pvz. „124 %“), stulpeliai „%“ ir „Misijų %“, savaitės darbuotojo kortelė, taisyklės po lentele („kas 2 iškv. – 1 %“…) ir tekstas.",
    } },
    { versija = "1.13.6", pavadinimas = "Misijų pliusai prie darbuotojo", pakeitimai = {
        "Savaitės apžvalga: darbuotojų lentelėje naujas stulpelis „Misijos“ – kiek pliusų (procentų) darbuotojas gavo už įvykdytas dienos misijas (jie jau įskaičiuoti į „Pliusai“). Tas pats ir tekste.",
    } },
    { versija = "1.13.5", pavadinimas = "Už ką pliusai", pakeitimai = {
        "Savaitės apžvalga: po darbuotojų lentele parašyta, už ką skaičiuojami pliusai (kas 2 iškv., kas 3 pard., kas 100 min. su uniforma, kas 5 paketai, dienos misija) ir iš ko susidarė suma: už darbą, už paketus, už dienos misijas.",
    } },
    { versija = "1.13.4", pavadinimas = "Vėl priimti – nauji", pakeitimai = {
        "Savaitės apžvalga: „naujas“ dabar pažymimas ir tam, kuris buvo išmestas ir per laikotarpį vėl priimtas (pvz. dingo iš darbuotojų sąrašo 12-04, vėl atsirado 12-05). Tokiems /dirbau siunčiamas ir „naujas“ su data rodomas tik tada, kai /dirbau patvirtina įsidarbinimą per laikotarpį. Senai apžvalgai – paspausk „Analizuoti“, kad atsiųstų trūkstamus /dirbau.",
    } },
    { versija = "1.13.3", pavadinimas = "Teisingos sumos", pakeitimai = {
        "Savaitės apžvalga: pataisyta „Iš viso“ – žaidime vietoj visų darbuotojų sumos kartais rodė vieno darbuotojo pardavimus, minutes, paketus, pliusus ir darbo pelną (tas pats ir viršutiniuose langeliuose). Sumos skaičiuojamos iš naujo, kitaip.",
    } },
    { versija = "1.13.2", pavadinimas = "Minutės su uniforma", pakeitimai = {
        "Savaitės apžvalga: laikas su darbo uniforma rodomas minutėmis (pvz. „6.914 min.“), ne valandomis – lentelėse (stulpelis „Min. su unif.“), langelyje, savaitės darbuotojo kortelėje ir tekste.",
    } },
    { versija = "1.13.1", pavadinimas = "Nepermatomas apžvalgos langas", pakeitimai = {
        "Savaitės apžvalgos langas visiškai nepermatomas (anksčiau fonas buvo 2 % permatomas).",
    } },
    { versija = "1.13.0", pavadinimas = "Savaitės darbuotojas", pakeitimai = {
        "Savaitės apžvalga: virš darbuotojų lentelės – „Savaitės darbuotojas“ (daugiausiai pliusų surinkęs darbuotojas) su pliusais, pardavimais, iškvietimais, minutėmis ir paketais. Jis parašytas ir skiltyje bei „Kopijuoti tekstu“ tekste.",
    } },
    { versija = "1.12.9", pavadinimas = "Švaresnė apžvalga", pakeitimai = {
        "Savaitės apžvalgos lange apačioje liko tik „Uždaryti“: išimta „Sugeneruota … • versija“ eilutė ir mygtukai „Analizuoti“, „Iš naujo“, „Kopijuoti tekstu“ (jie liko skiltyje „Savaitės apžvalga“).",
    } },
    { versija = "1.12.8", pavadinimas = "Kompaktiškesnė apžvalga", pakeitimai = {
        "Savaitės apžvalga: „Parduota“ – viena kortelė trimis stulpeliais (ginklai, po jų narkotikai), todėl kairė pusė gerokai žemesnė ir dešinėje po darbuotojų lentele nebelieka didelio tuščio tarpo.",
    } },
    { versija = "1.12.7", pavadinimas = "Įsidarbinimo datos", pakeitimai = {
        "Savaitės apžvalga: prie „naujas“ pilkai rašoma, kada įsidarbino (tik data), prie „išėjo“ – kada išėjo. Data imama iš /dirbau <nickas> – jis siunčiamas tik tiems, kurie pagal darbuotojų sąrašus atrodo nauji ar išėję.",
        "„Išėjo“ dabar tikrinamas per /dirbau: rodomas tik tada, kai paskutinis prekeivio darbo įrašas – palikimas ar išmetimas per laikotarpį. Jei /dirbau rodo, kad žmogus įsidarbino dar prieš laikotarpį, „naujas“ nerodomas. Kol /dirbau dar nepatikrintas – rodoma pagal sąrašus, be datos.",
    } },
    { versija = "1.12.6", pavadinimas = "Pliusai apžvalgoje", pakeitimai = {
        "Savaitės apžvalga: stulpelis „%“ rodė tik paketų procentus. Dabar vietoj jo – „Pliusai“, skaičiuojami kaip Pliusų skiltyje: kas 2 iškvietimai, kas 3 pardavimai, kas 100 min su uniforma (tą dieną surinkus 2 iškv. arba 3 pard.), plius paketų procentai ir įvykdytos dienos misijos. Pliusai rodomi ir lentelėje pagal dienas, langelyje „Pliusai“ ir tekste; darbuotojai surikiuoti pagal pliusus.",
        "Suvestinėje 8 langeliai: pridėti „Pliusai“ ir „Žaidė“ (kiek iš visų darbuotojų žaidė).",
    } },
    { versija = "1.12.5", pavadinimas = "Apžvalga viename lange", pakeitimai = {
        "Savaitės apžvalga: kai ekranas platus (1080p – nuo ~1790 px), suvestinė ir darbuotojų lentelė rodomos šalia vienas kito viename lange – visa apžvalga telpa į vieną F8 nuotrauką. Mažesniame ekrane – kaip anksčiau, dviem puslapiais. Lentelė puslapiais – tik kai darbuotojų daugiau nei 26.",
    } },
    { versija = "1.12.4", pavadinimas = "Be įspėjimų ir blogų kainų", pakeitimai = {
        "Savaitės apžvalga: išimti įspėjimai ir blogos kainos – nebėra jų langelių suvestinėje, stulpelių „Blog. k.“ ir „Įspėj.“ darbuotojų lentelėje ir eilučių tekste. Analizė nebesiunčia /ispejimai ir /visipardavimai, tad vyksta greičiau.",
    } },
    { versija = "1.12.3", pavadinimas = "Be įspėjimų puslapio", pakeitimai = {
        "Savaitės apžvalga: išimtas puslapis „Įspėjimai“ (įspėjimų sąrašas ir blogos kainos pagal pardavėją). Liko „Suvestinė“ ir „Darbuotojai“; įspėjimų ir blogų kainų skaičiai lieka suvestinėje ir darbuotojų lentelėje.",
    } },
    { versija = "1.12.2", pavadinimas = "Analizė mygtuku", pakeitimai = {
        "Savaitės apžvalga: analizė nebeprasideda pati – duomenys renkami tik paspaudus „Analizuoti“ (skiltyje arba apžvalgos lango apačioje). Kol nesurinkta, rodoma, ko trūksta.",
        "Naujas „Analizuoti iš naujo“ (lange – „Iš naujo“, spausti du kartus): išmeta to laikotarpio darbuotojų sąrašus, /statistika, paketus ir įspėjimus ir surenka viską dar kartą (ir /visipardavimai). Lange rinkimo metu – „Stabdyti“.",
    } },
    { versija = "1.12.1", pavadinimas = "Paprastesnė apžvalga", pakeitimai = {
        "Savaitės apžvalga: paprastesnis langas – plokščios tamsios spalvos, oranžinė tik akcentams, be grafikų, medalių ir šilumos žemėlapio. Antraštė – „Prekeiviai“.",
        "Apžvalga padalinta į 3 puslapius – „Suvestinė“ (skaičiai, lentelė pagal dienas, kas parduota), „Darbuotojai“ (visa lentelė, nauji ir išėję) ir „Įspėjimai“ (įspėjimai per laikotarpį, blogos kainos pagal pardavėją). Langas prisitaiko prie turinio, tad kiekvienas puslapis telpa į vieną F8 nuotrauką; daugiau nei 30 darbuotojų – lentelė puslapiais.",
    } },
    { versija = "1.12.0", pavadinimas = "Savaitės apžvalga", pakeitimai = {
        "Nauja skiltis „Savaitės apžvalga“ (Prekeiviai): pasirinktas laikotarpis (numatyta – praėjusi savaitė Pr–Sk) ir mygtukas „Atidaryti apžvalgą“, kuris atidaro atskirą oranžinį langą – tinka nuotraukai į forumą. Langas lieka atidarytas ir uždarius pagrindinį meniu.",
        "Apžvalgos lange: kortelės (iškvietimai, pardavimai, valandos su uniforma, paketai ir %, darbo pelnas, įspėjimai, blogos kainos, nauji darbuotojai), dienų dinamikos stulpeliai (pardavimai / iškvietimai / su uniforma / paketai / darbo pelnas / kiek žaidė) su vidurkio linija, parduotos prekės (ginklai ir narkotikai) ir lentelė „Pagal dienas“, savaitės lyderių trejetas, visų darbuotojų lentelė su „naujas“ / „išėjo“ žymomis, darbuotojų kaita ir įspėjimų sąrašas. „Kopijuoti tekstu“ – visa apžvalga tekstu.",
        "Duomenys renkami automatiškai fone: /visidarbuotojai <data> kiekvienai dienai (ir dienai prieš laikotarpį – nauji ir išėję randami lyginant sąrašus), /statistika <data> kiekvienai dienai, /dstatistika paketams (bendri su Paketų skiltimi), /ispejimai <nickas> kiekvienam darbuotojui (skaičiuojami per laikotarpį duoti) ir /visipardavimai blogoms kainoms (serveris saugo 7 d.). Kas jau surinkta, neklausiama dar kartą.",
        "Reklama: naujas „Auto skelbimas“ – reklama į /d pačiam kas nustatytą laiką (1–60 min). Laikas skaičiuojamas nuo paskutinės bet kokios reklamos (ir tos, kurios paprašė racijoje), kad nesidubliuotų; veikia ir uždarius meniu, o kol scriptas renka duomenis per langus – palaukia.",
    } },
    { versija = "1.11.0", pavadinimas = "Paketai", pakeitimai = {
        "Nauja skiltis „Paketai“ (Prekeiviai): visų darbuotojų paketai pasirinktame laikotarpyje, nesvarbu, ar pildė dienos misijos anketą. Kiekvienai praėjusiai dienai /visidarbuotojai <data>, kiekvienam tą dieną žaidusiam – /dstatistika (nežaidusiems – 0 be užklausos). Kas 5 paketai – 1 %, daugiausia 10 % per dieną. Lentelė: nickas, paketų, %, paspaudus – kiekviena diena; „Kopijuoti“. Tikrinama automatiškai fone, nepavykę – dar 2 kartus kas 5 min.",
        "Dienos misijos: paketai nebeskaičiuojami (jie – Paketų skiltyje), nepildžiusieji nebe rodomi; % stulpelis – tik +1 už įvykdytą misiją. Abi skiltys naudoja tuos pačius /dstatistika ir /visidarbuotojai rezultatus, tad tas pats neklausiama dukart.",
        "Pliusai: vietoj vieno „+ misijos“ – du stulpeliai: „+ paketai“ (iš Paketų skilties) ir „+ misijos“ (+1 už įvykdytą dienos misiją). Seni paketų duomenys perkelti automatiškai.",
    } },
    { versija = "1.10.1", pavadinimas = "Nepildytos dienos", pakeitimai = {
        "Dienos misijos: kai darbuotojas tos dienos anketos nepildė, prie misijos rodomas pilkas „–“ (ne „Neįvykdyta“), o suvestinėje ta diena neįeina į „įvykdyta / ne / tikrinti“. Paketai skaičiuojami kaip ir anksčiau.",
    } },
    { versija = "1.10.0", pavadinimas = "Visų darbuotojų paketai", pakeitimai = {
        "Dienos misijos: skaičiuojami visų darbuotojų paketai, ne tik užpildžiusių anketą. Kiekvienai praėjusiai laikotarpio dienai paimamas /visidarbuotojai <data> sąrašas ir kiekvienam darbuotojui be anketos – /dstatistika (tą dieną visai nežaidusiems serveris neklausiamas, paketai 0). Lentelėje jie rodomi su „Neįvykdyta“ prie misijos ir „Nepildyta“ prie forumo, procentai – tik už paketus.",
        "Nepildžiusiųjų paketų procentai įeina ir į Pliusų „+ misijos“ stulpelį bei suvestinę pagal darbuotoją (anketų skaičius – tik tikros anketos). Vėliau pateikus anketą ji patikrinama atskirai.",
    } },
    { versija = "1.9.0", pavadinimas = "Dienos misijos pliusuose", pakeitimai = {
        "Pliusai: naujas stulpelis „+ misijos“ – iš „Dienos misijų“ skilties patikrintų anketų procentai (už paketus ir įvykdytą dienos misiją) tame pačiame laikotarpyje, pridedami prie „Pliusų“. Išskleidus darbuotoją – kiekvienai dienai atskirai; „Kopijuoti pliusus“ irgi juos rašo. Forume atmestos anketos neskaičiuojamos.",
    } },
    { versija = "1.8.3", pavadinimas = "Pardavimų puslapių pataisymas", pakeitimai = {
        "Dienos misijos: pataisytas /pardavimai <nickas> puslapių vertimas – „Toliau“ siunčiamas taip pat kaip /visipardavimai (sąrašo eilutė 0), su ta pačia pauze. Jei kito puslapio vis tiek negaunama, užuominoje parašyta kodėl; puslapiai rašomi į žurnalą.",
        "Savaitgalio misijos, kurios liko „Tikrinti“ dėl nepavykusio vertimo, automatiškai patikrinamos iš naujo.",
    } },
    { versija = "1.8.2", pavadinimas = "Tik automatinis tikrinimas", pakeitimai = {
        "Dienos misijos: tikrinama visada automatiškai – išimti mygtukai „Tikrinti“, „Tikrinti iš naujo“, varnelė „Automatiškai“, rankinis „Pridėti ir tikrinti“ ir nicko paieška. Vietoj jų – „Patikrinta X / Y“. Jei serveris neatsakė, anketa automatiškai bandoma dar iki 2 kartų kas 5 min (stulpelyje – „bus bandoma“ / „nepavyko“).",
    } },
    { versija = "1.8.1", pavadinimas = "Pardavimų puslapiai", pakeitimai = {
        "Dienos misijos: /pardavimai <nickas> verčiamas per visus puslapius (po 20, mygtukas „Toliau“), kol pasiekiami senesni nei misijos diena pardavimai – savaitgalio misijos patikrinamos pilnai, ne tik iš pirmo puslapio. Langas uždaromas „Uždaryti“, o ne „Toliau“.",
    } },
    { versija = "1.8.0", pavadinimas = "Savaitgalio misijos", pakeitimai = {
        "Dienos misijos: šeštadienio (aptarnauti 3 klientus) ir sekmadienio (vienu metu parduoti 1000 g/mg) misijos tikrinamos per /pardavimai <nickas> – skaičiuojami skirtingi tos dienos pirkėjai ir didžiausias vienas narkotikų pardavimas.",
    } },
    { versija = "1.7.7", pavadinimas = "Užuominų pataisymas", pakeitimai = {
        "Pataisyta: užuominose (užvedus pelę) ženklas „%“ virsdavo šiukšlėmis (pvz. „+1 00000009ridedamas“) – dabar rodomas teisingai visose skiltyse.",
    } },
    { versija = "1.7.6", pavadinimas = "Ne imgur nuotraukos", pakeitimai = {
        "Dienos misijos: randamos ir ne imgur nuotraukos (pvz. talpix.lt) – svečio puslapyje, kurį gauna scriptas, nuotrauka būna tik <img> be nuorodos, todėl dabar imamos visos spoilerio nuotraukos (src, data-src, srcset, Invision paveiksliukų tarpinis serveris).",
    } },
    { versija = "1.7.5", pavadinimas = "Patvirtinimų atpažinimas", pakeitimai = {
        "Dienos misijos: „Patvirtinta“ atpažįstamas patikimiau – svečio puslapyje (taip temą gauna scriptas) įrašo ID gali būti kitoje vietoje, todėl jis ieškomas visame įrašo antraštėje, o jei jo nėra – citata susiejama su anketa pagal autorių ir įrašo laiką. Veikia ir kai patvirtinimas yra kitame puslapyje nei anketa.",
        "„Atmesta“ nebeatpažįstama pagal žodį „netink...“ (galėjo pasitaikyti puslapio meniu tekste).",
    } },
    { versija = "1.7.4", pavadinimas = "Forumo būsena", pakeitimai = {
        "Dienos misijos: stulpelyje „Forume“ vietoj brūkšnio rašoma „laukia“ – forume dar niekas neatsakė „Patvirtinta“ / „Atmesta“, cituodamas tą anketą (užvedus pelę – paaiškinimas).",
    } },
    { versija = "1.7.3", pavadinimas = "Derinimas – Dev režime", pakeitimai = {
        "Dienos misijos: skiltis „Derinimas“ rodoma tik įjungus Dev režimą (Nustatymai).",
    } },
    { versija = "1.7.2", pavadinimas = "Automatinis tikrinimas", pakeitimai = {
        "Dienos misijos: naujos praėjusių dienų anketos patikrinamos automatiškai – po „Parsiųsti temą“ / „Įkelti iš failo“, pakeitus laikotarpį ar po 23:59 (kai tos dienos statistika jau yra), nereikia spausti „Tikrinti“. Kiekviena anketa automatiškai bandoma kartą per sesiją; jei serveris neatsakė – lieka mygtukas „Tikrinti“. Išjungiama varnele „Automatiškai“.",
    } },
    { versija = "1.7.1", pavadinimas = "Dienos misijų lentelė", pakeitimai = {
        "Dienos misijos: pastabų stulpelio plotis – pagal ilgiausią rodomą pastabą (daugiausia 40 % lango), likusi vieta atitenka nuotraukų mygtukams, kad jie nebūtų nukirpti.",
    } },
    { versija = "1.7.0", pavadinimas = "Nuotraukos meniu", pakeitimai = {
        "Dienos misijos: nuotraukos atsidaro pačiame meniu – paspaudus nuotraukos mygtuką atsidaro atskiras langas „Nuotrauka“, nuotrauka parsiunčiama (config\\prekeiviai\\nuotraukos) ir rodoma pritaikyta prie lango dydžio. Tarp tos anketos nuotraukų – mygtukai < > arba rodyklės, dar „Atidaryti naršyklėje“ ir „Kopijuoti nuorodą“.",
        "Nuotraukos mygtukas: kairys – peržiūra meniu, dešinys – kopijuoti nuorodą, vidurinis – naršyklėje. Kartą parsiųstos nuotraukos vėl nebesiunčiamos.",
    } },
    { versija = "1.6.8", pavadinimas = "Viskas fone", pakeitimai = {
        "/dzinute, /dzinute2 ir /rlogas irgi vyksta fone: meniu nebeperjungiamas į „Statusą“. /dzinute skiltyje kol vyksta nuskaitymas ar išsaugojimas – „Vykdoma: ...“ su eiga, /rlogas – puslapių skaičius ir „Stabdyti“.",
    } },
    { versija = "1.6.7", pavadinimas = "Rinkimas fone", pakeitimai = {
        "Pliusai ir Dienos misijos: paspaudus „Skaičiuoti“ / „Tikrinti“ meniu nebeperjungiamas į „Statusą“ – rinkimas vyksta fone, eiga ir „Stabdyti“ matosi pačioje skiltyje (įrašai į Statusą vis tiek rašomi).",
    } },
    { versija = "1.6.6", pavadinimas = "Dienos misijos +1 %", pakeitimai = {
        "Dienos misijos: įvykdyta dienos misija prideda +1 % (prie procentų už paketus). Stulpelis „Dienos misija“ perkeltas prieš „%“; užvedus pelę ant procentų – kiek už paketus, kiek už misiją.",
        "Suvestinėje – % iš viso ir „(paketai + misijos)“, „Kopijuoti suvestinę“ irgi rašo abu.",
    } },
    { versija = "1.6.5", pavadinimas = "Dienos misijų lentelė", pakeitimai = {
        "Dienos misijos: stulpeliai „Paketai“ ir „%“ siauri (pagal skaičių plotį), visų stulpelių pločiai skaičiuojami pagal šriftą – pastaboms lieka daugiau vietos.",
    } },
    { versija = "1.6.4", pavadinimas = "Dienos misijų pataisymai", pakeitimai = {
        "Dienos misijos: šiandienos anketos nebetikrinamos – serveris tos dienos statistiką įkelia tik po 23:59. Jos rodomos pilkai „šiandien – po 23:59“, į „Tikrinti“ skaičių neįeina, o rytoj patikrinamos įprastai.",
        "Pastabos rodomos tvarkingai: kiekviena atskiroje eilutėje, trumpai (pvz. „serveris: Žaidėjas nerastas“), spalvos pagal svarbą, ilgos laužomos pagal stulpelio plotį; užvedus pelę – pilnas tekstas ir išsiųsta komanda. Stulpelių pločiai sutvarkyti – pastaboms daugiau vietos.",
    } },
    { versija = "1.6.3", pavadinimas = "Dienos misijų derinimas", pakeitimai = {
        "Dienos misijos: jei serveris į /dstatistika neatsako langu, pastabose parodoma, ką jis tuo metu parašė chate (pvz. klaida ar komandos sintaksė); užvedus pelę – visa pastaba, išsiųsta komanda ir netikėto lango tekstas. Tas pats rašoma į žurnalą.",
        "Dienos misijos: nuotraukos randamos ir tada, kai jos įkeliamos vėliau (data-src) ar įkeltos tiesiai į sarg.lt.",
    } },
    { versija = "1.6.2", pavadinimas = "Dienos misijų pataisymas", pakeitimai = {
        "Dienos misijos: pataisyta „anketų nerasta“ parsiunčiant temą – svečiui (taip puslapį gauna scriptas) sarg.lt įrašų tekstą žymi kitaip nei prisijungusiam, todėl įrašo tekstas dabar ieškomas keliais būdais, o neradus – imamas visas įrašas.",
        "Derinime dar rodomas HTML prieš pirmą „Vardas_Pavardė“.",
    } },
    { versija = "1.6.1", pavadinimas = "Dienos misijų derinimas", pakeitimai = {
        "Dienos misijos: skiltis „Derinimas“ – kiekvienam parsiųstam puslapiui ar failui parodo, ką scriptas gavo: dydį, puslapio pavadinimą, kiek rasta įrašų, „Vardas_Pavardė“, „Puslapis X iš Y“, ar puslapis prašo prisijungti ar Cloudflare patikros, kiek atpažinta anketų ir kurios neatpažintos, puslapio pradžią. Mygtukas „Kopijuoti derinimą“; tas pats rašoma į žurnalą.",
        "Parsiųsti puslapiai nebetrinami – lieka config\\prekeiviai\\misijos_derinimas_N.html.",
        "„Įkelti iš failo“ dabar ima bet kurį .html failą config\\prekeiviai aplanke, kurio pavadinime yra „misij“ (pvz. naršyklės siūlomas „Dienos misija - Prekeivis ... .html“).",
    } },
    { versija = "1.6.0", pavadinimas = "Dienos misijos", pakeitimai = {
        "Nauja skiltis „Dienos misijos“ (Prekeiviai): parsiunčia paskutinius sarg.lt temos „Dienos misija“ puslapius (arba įkelia Ctrl+S išsaugotus misijos*.html) ir iš kiekvienos anketos paima nicką, misijos datą (supranta 2026.12.05, 12 05, 12.06 ir pan.) ir nuotraukų nuorodas. Iš tavo atsakymų „Patvirtinta.“ su citatomis matosi, kurios anketos jau patvirtintos.",
        "„Tikrinti“ kiekvienai pasirinkto laikotarpio anketai paklausia serverio /dstatistika <nickas> <data> (veikia ir atsijungusiems): paketai -> procentai (kas 5 paketai – 1 %, daugiausia 10 % per dieną) ir tos dienos misija – katanos, pelnas, minutės su uniforma tikrinamos automatiškai, trečiadienio iškvietimai ir šeštadienio pardavimai – per /visidarbuotojai <data>; penktadienio km ir sekmadienio „vienu metu“ pažymimi „Tikrinti“ (reikia nuotraukos).",
        "Lentelė: data, nickas, paketai, %, dienos misija, ar patvirtinta forume, pastabos (pateikta kelis kartus, be nuotraukų, serveris neatsakė), nuotraukos (paspaudus atsidaro naršyklėje). Suvestinė pagal darbuotoją su „Kopijuoti suvestinę“, filtras „Tik su pastabomis / nepatvirtintos“, rankinis nicko ir datos patikrinimas. Rezultatai išsaugomi.",
    } },
    { versija = "1.5.0", pavadinimas = "Respawn", pakeitimai = {
        "Nauja skiltis „Respawn“ (grupė „Direktorius“): kai kas nors į darbo raciją parašo „respawn“ (ar „/respawn“), scriptas parašo /respawn 10 (komandą galima pakeisti). Kaip ir reklamai – cooldown 1–15 min, per jį į /r parašoma, kad per greit (žinutę galima pakeisti).",
        "Reklama ir Respawn veikia atskirai: kiekvienas turi savo įjungimą, cooldown, /r atsakymą, „Siųsti dabar“ ir sąrašą, kas prašė.",
        "Reklama dabar suveikia ir parašius „/reklama“.",
    } },
    { versija = "1.4.0", pavadinimas = "Reklama", pakeitimai = {
        "Nauja skiltis „Reklama“ (grupė „Direktorius“): kai kas nors į darbo raciją parašo „reklama“, scriptas į /d parašo tavo nustatytą žinutę. Veikia ir uždarius meniu.",
        "Cooldown nustatomas nuo 1 iki 15 min. Jei per cooldown vėl prašo reklamos, į /r parašoma, kad per greit (žinutę galima pakeisti, {liko} – kiek liko, {nickas} – kas prašė; ne dažniau nei kas 20 s).",
        "Skiltyje: įjungimas, /d žinutė su ilgio skaitikliu, cooldown, kiek liko, „Siųsti reklamą dabar“, „Nunulinti“ ir sąrašas, kas prašė. Dev režime niekas nesiunčiama, tik parodoma.",
    } },
    { versija = "1.3.4", pavadinimas = "Kabutės žinutėse", pakeitimai = {
        "/dzinute, /dzinute2: serveris nepriima simbolio ' (išsaugo kaip \\'), todėl, jei jis yra eilutėse, rodomas įspėjimas ir mygtukas „Pakeisti ' į .“ – pvz. 300'000€ ir 300\\'000€ tampa 300.000€.",
    } },
    { versija = "1.3.3", pavadinimas = "Žinučių išsaugojimo pataisymas", pakeitimai = {
        "/dzinute, /dzinute2: pataisyta „Paspaudus Redaguoti (2 eilutė) atsidarė netikėtas langas: Direktoriaus žinutės (2)“ – kai serveris po išsaugotos eilutės sąrašą atsiųsdavo pavėluotai ar du kartus, scriptas paspausdavo ne tame lange. Dabar visada imamas naujausias serverio langas, o jei vietoj įvedimo lango vėl ateina sąrašas – bandoma dar kartą.",
        "Jei išsaugojimas nutrūko, vėl paspaudus „Išsaugoti“ bus išsaugotos likusios eilutės (jau išsaugotos tiesiog įrašomos dar kartą).",
    } },
    { versija = "1.3.2", pavadinimas = "/rlogas pataisymas", pakeitimai = {
        "/rlogas pataisytas: dabar kiekvienai pasirinktai dienai rašoma /rlogas <data> ir perverčiami visi tos dienos puslapiai, tada imama kita diena (anksčiau rašė „Netikėtas serverio langas: Pokalbių išrašas 1“).",
        "Paskutinis puslapis atpažįstamas pagal mygtuką „Atgal“ vietoj „Toliau“ (taip pat sustoja, jei puslapiai ima kartotis ar langas nebeatsidaro).",
        "Rodoma, kiek žinučių ir puslapių buvo kiekvieną dieną; vienu kartu – iki 31 dienos.",
        "Pataisyta: pasirinkus šiandienos datą iki vidurdienio (ir Pliusuose) rašydavo „Pradžios data negali būti ateityje“.",
    } },
    { versija = "1.3.1", pavadinimas = "Žinučių atstatymas", pakeitimai = {
        "/dzinute, /dzinute2: jei po išsaugojimo eilutė serveryje kitokia (pvz. ištrinta), įvestas tekstas lieka laukelyje – nereikia rašyti iš naujo, tik pataisyti ir išsaugoti dar kartą.",
        "Prie eilučių, kurias pakeitė išsaugojimas, – mygtukas „Buvusi“: grąžina į laukelį tai, kas buvo prieš išsaugojimą.",
        "„Ankstesnės versijos“: kiekvieną kartą nuskaičius ir prieš išsaugant įsimenama visa žinutė (iki 20 versijų, lieka ir perkrovus žaidimą). Pasirinkus versiją ji įkeliama į laukelius, užvedus pelę – peržiūra.",
        "Eilutės ilgio skaitiklis: per ilgos eilutės (daugiau nei 128 simb. su spalvų kodais) pažymimos raudonai ir apie jas įspėjama prieš išsaugant – tokią eilutę serveris ištrina.",
    } },
    { versija = "1.3.0", pavadinimas = "/rlogas", pakeitimai = {
        "Nauja skiltis „/rlogas“ (grupė „Direktorius“): pasirenki datą ar laikotarpį (Šiandien / Vakar / 3 d. / 7 d.), scriptas pats atidaro /rlogas ir verčia puslapius, kol pasiekia senesnes nei pasirinkta data žinutes arba puslapiai baigiasi. Serverio langų nerodo, galima sustabdyti.",
        "Visos žinutės rodomos vienoje vietoje nuo seniausios (arba „Naujausi viršuje“): laikas, nickas, tekstas. Paieška tekste, filtras pagal nicką, „Kas kiek rašė“ (paspaudus nicką – rodomos tik jo žinutės), „Kopijuoti viską“, paspaudus eilutę – ji nukopijuojama.",
        "Paskutinis nuskaitymas išsaugomas ir lieka perkrovus žaidimą.",
    } },
    { versija = "1.2.0", pavadinimas = "Direktoriaus žinutės", pakeitimai = {
        "Naujos skiltys „/dzinute“ ir „/dzinute2“ (grupė „Direktorius“): scriptas pats atidaro žinutę, paspaudžia Keisti ir nuskaito visas eilutes su spalvų kodais ({RRGGBB}).",
        "Eilutes galima taisyti vietoje (pvz. pakeisti vieną žodį) – paspaudus „Išsaugoti“ scriptas kiekvienai pakeistai eilutei paspaudžia Redaguoti ir įveda visą eilutę, tada nuskaito iš naujo ir patikrina, ar serveryje tikrai taip. Pakeistos eilutės pažymėtos geltonai, kiekvieną galima atstatyti.",
        "Kopijavimas su spalvomis: kiekvienos eilutės „Kop.“, „Kopijuoti viską“, „Įklijuoti viską“, „Perkelti iš /dzinute“ (į /dzinute2), naudojamų spalvų kodai vienu paspaudimu. Peržiūra su spalvomis – kaip žaidimo lange, užvedus pelę ant eilutės – ir tos eilutės.",
        "/dzinute2 viršuje – rango, nuo kurio leidžiama žiūrėti žinutę, pasirinkimas (išsaugomas kartu su eilutėmis).",
        "Dev režime – pavyzdinė žinutė, serveriui nieko nesiunčiama.",
    } },
    { versija = "1.1.1", pavadinimas = "Atnaujinimų pataisymas", pakeitimai = {
        "Pataisyta: atnaujinimai rašydavo „Nepavyko pasiekti GitHub“, kol nebuvo sukurtas config\\prekeiviai aplankas (jis atsirasdavo tik pakeitus kurį nors nustatymą). Dabar aplankas sukuriamas paleidus scriptą.",
    } },
    { versija = "1.1.0", pavadinimas = "Pliusai", pakeitimai = {
        "Nauja skiltis „Pliusai“: kiekvienai pasirinkto laikotarpio dienai /visidarbuotojai <data>, iš kiekvieno darbuotojo eilutės imami iškvietimai, pardavimai ir minutės su darbine uniforma (antras skaičius prie „Šiandien“).",
        "Pliusai skaičiuojami kiekvienai dienai atskirai ir sudedami: kas 2 iškvietimai – 1, kas 3 pardavimai – 1, kas 100 min su uniforma – 1, bet minutės skaičiuojamos tik tą dieną, kai surinko bent 2 iškvietimus arba 3 pardavimus. Pasirinkus vieną dieną – tik ji.",
        "Lentelė: nickas, iškvietimai, pardavimai, minutės su uniforma, pliusai už kiekvieną ir iš viso; paspaudus nicką – kiekviena diena atskirai (kur minutės neskaičiuotos – parašyta). Apačioje – iš viso, mygtukai Vakar / Ši savaitė / Praėjusi savaitė / 7 d., „Kopijuoti pliusus“, paieška. Paskutinis skaičiavimas išsaugomas.",
        "Nustatymuose – pauzė tarp komandų ir „Slėpti chate eilutes, kurias renka scriptas“.",
    } },
    { versija = "1.0.0", pavadinimas = "Pirma versija", pakeitimai = {
        "Atskiras Prekeivių meniu (/pm) su tokia pat išvaizda, nustatymais, automatiniais atnaujinimais iš GitHub ir versijos pasirinkimu (/pmversija) kaip DPKT meniu.",
        "Skiltis „Pardavimai“: /visipardavimai – visų prekeivių pardavimai per 7 dienas, perverčiami visi puslapiai. Kiekviena kaina palyginama su kainoraščiu (įprasta, [P] paslaugų, [N] ir [N][P] nalogo kainos): raudonai – per pigiai, nalogui neparduodama ar per mažai kulkų, geltonai – per brangiai. Vielos už 20.000€ (bendradarbiui) ir paketai nežymimi.",
        "Pardavimuose: pardavėjai su blogomis kainomis (su kiekiu), „Kopijuoti blogas kainas“, paieška pagal nicką, „Tik blogos kainos“, kainoraščio peržiūra, nicką paspaudus – nukopijuojamas.",
    } },
}

---------------------------------------------------------------- UI: SKILTYS
-- skilčių turinys: TURINYS[skirtuko id] = piešimo funkcija
local TURINYS = {}

KONST.PAGRINDINIO_KOMANDOS = {
    { "/pm",        "Atidaro Prekeivių meniu" },
    { "/pmversija", "Versijos pasirinkimas: įdiegti ankstesnę versiją iš GitHub" },
}

KONST.PAGRINDINIO_SKILTYS = {
    { "Pardavimai",     "Visų prekeivių pardavimai per 7 dienas (/visipardavimai), pažymėti tie, kurių kaina neatitinka "
                        .. "kainoraščio. Vielos už 20.000€ (bendradarbiui) ir paketai nežymimi." },
    { "Pliusai",        "Kiekvienai laikotarpio dienai /visidarbuotojai <data>: pliusai už iškvietimus (kas 2), pardavimus "
                        .. "(kas 3) ir minutes su darbine uniforma (kas 100, tik tą dieną surinkus 2 iškv. arba 3 pard.), plius paketai ir dienos misijos." },
    { "/dzinute",       "Direktoriaus žinutė: nuskaitoma su spalvų kodais, galima pataisyti bet kurią eilutę (net vieną žodį), "
                        .. "kopijuoti ir įklijuoti viską – scriptas pats paspaudžia Redaguoti ir įveda pakeistas eilutes." },
    { "/dzinute2",      "Tas pats antrai žinutei, plius rango, nuo kurio leidžiama žiūrėti, pasirinkimas." },
    { "Reklama",        "Kai kas nors į /r parašo „reklama“, scriptas į /d parašo tavo žinutę; cooldown 1–15 min, per jį į /r "
                        .. "atsakoma, kad per greit. Auto skelbimas – reklama pačiam kas 1–60 min." },
    { "Respawn",        "Kai kas nors į /r parašo „respawn“, scriptas parašo /respawn 10; cooldown 1–15 min, per jį į /r "
                        .. "atsakoma, kad per greit." },
    { "/rlogas",        "Pokalbių išrašas: scriptas perverčia visus puslapius pasirinktoms dienoms ir parodo viską vienoje vietoje "
                        .. "(nuo seniausios), su paieška, nicko filtru, „Kas kiek rašė“ ir kopijavimu." },
    { "Dienos misijos", "Iš sarg.lt temos – anketos ir tavo „Patvirtinta“, kiekvienai /dstatistika <nickas> <data>: "
                        .. "savaitės dienos misijos patikra (įvykdyta – +1 %). Tikrinama automatiškai." },
    { "Paketai",        "Visų darbuotojų paketai pagal dieną (/visidarbuotojai + /dstatistika): kas 5 – 1 %, iki 10 % "
                        .. "per dieną, nesvarbu, ar pildė anketą. Tikrinama automatiškai." },
    { "Savaitės apžvalga", "Visos savaitės darbas atskirame lange forumui (1080p – viskas vienoje F8 nuotraukoje): iškvietimai, pardavimai, minutės, darbo pelnas, "
                        .. "paketai, /statistika kiekvienai dienai, nauji darbuotojai. Renkama paspaudus „Analizuoti“." },
    { "Nustatymai",     "Dev režimas (atsitiktiniai duomenys testavimui), pauzė, laukimas, chato ir lango nustatymai, atnaujinimai." },
    { "Pakeitimai",     "Visų versijų pakeitimų istorija." },
}

TURINYS.pagrindinis = function()
    T("Prekeivių meniu v" .. thisScript().version, nil, true)
    TPilkas("Įrankiai prekeivių darbui prižiūrėti.")
    T("Jei turi atsiliepimų/idėjų/problemų, tai pisti protą Chromei :D", SPALVA_GELTONA)
    imgui.Separator()
    imgui.Spacing()

    T("Komandos", SPALVA_AKCENTAS, true)
    imgui.Spacing()
    imgui.Columns(2, "##pagr_komandos", false)
    imgui.SetColumnWidth(0, stulpelioPlotis(KONST.PAGRINDINIO_KOMANDOS, 100))
    for _, k in ipairs(KONST.PAGRINDINIO_KOMANDOS) do
        T(k[1], SPALVA_AKCENTAS) imgui.NextColumn()
        T(k[2]) imgui.NextColumn()
    end
    imgui.Columns(1)
    imgui.Spacing()
    imgui.Separator()
    imgui.Spacing()

    T("Ką daro scriptas", SPALVA_AKCENTAS, true)
    imgui.Spacing()
    imgui.Columns(2, "##pagr_skiltys", false)
    imgui.SetColumnWidth(0, stulpelioPlotis(KONST.PAGRINDINIO_SKILTYS, 100))
    for _, k in ipairs(KONST.PAGRINDINIO_SKILTYS) do
        T(k[1], SPALVA_AKCENTAS) imgui.NextColumn()
        imgui.TextWrapped((k[2]:gsub("%%", "%%%%"))) imgui.NextColumn()
    end
    imgui.Columns(1)
    imgui.Spacing()
    TPilkas("Duomenys saugomi aplanke moonloader\\config\\prekeiviai.")
end

---------------------------------------------------------------- UI: NUSTATYMAI
local nustUI = nil

local function nustatymuRodikliai()
    if nustUI then return nustUI end
    nustUI = {}
    for k, v in pairs(nust) do
        if type(v) == "string" then -- tekstai turi savo laukus
        elseif type(v) == "boolean" then nustUI[k] = new.bool(v)
        elseif k == "langoAlfa" or k == "laukti" then nustUI[k] = new.float(v)
        else nustUI[k] = new.int(v) end
    end
    return nustUI
end

local function pakeista()
    nustatymaiPakeisti = true
    pritaikytiNustatymus()
end

local function zymimasis(raktas, tekstas, paaiskinimas)
    local r = nustatymuRodikliai()
    if imgui.Checkbox(tekstas .. "##n_" .. raktas, r[raktas]) then
        nust[raktas] = r[raktas][0]
        pakeista()
    end
    if paaiskinimas then
        imgui.SameLine()
        TPilkas("(" .. paaiskinimas .. ")")
    end
end

local function slankiklisInt(raktas, tekstas, min, max, formatas)
    local r = nustatymuRodikliai()
    imgui.PushItemWidth(260)
    if imgui.SliderInt(tekstas .. "##n_" .. raktas, r[raktas], min, max, formatas) then
        nust[raktas] = math.max(min, math.min(max, r[raktas][0]))
        pakeista()
    end
    imgui.PopItemWidth()
end

local function slankiklisFloat(raktas, tekstas, min, max, formatas)
    local r = nustatymuRodikliai()
    imgui.PushItemWidth(260)
    if imgui.SliderFloat(tekstas .. "##n_" .. raktas, r[raktas], min, max, formatas) then
        nust[raktas] = math.max(min, math.min(max, r[raktas][0]))
        pakeista()
        if raktas == "langoAlfa" then langoAlfa() end
    end
    imgui.PopItemWidth()
end

local function skyrius(pavadinimas)
    imgui.Spacing()
    imgui.Spacing()
    T(pavadinimas, SPALVA_AKCENTAS)
    imgui.Separator()
end

TURINYS.nustatymai = function()
    T("Nustatymai", nil, true)
    TPilkas("Pakeitimai išsaugomi automatiškai (config\\prekeiviai\\nustatymai.json).")
    imgui.Separator()

    skyrius("Duomenys")
    zymimasis("dev", "Dev režimas", "atsitiktiniai duomenys, kol nėra tikrų")
    zymimasis("zurnalas", "Derinimo žurnalas", "komandos ir serverio atsakymai į config\\prekeiviai\\zurnalai, saugoma 7 d.")
    if imgui.SmallButton("Ištrinti žurnalus##derinimas") then
        derinimas.valyti(true)
        pranesimas("Derinimo žurnalai ištrinti.")
    end

    skyrius("Chatas")
    zymimasis("slepti", "Slėpti chate eilutes, kurias renka scriptas", "/visidarbuotojai atsakymai skaičiuojant pliusus")
    zymimasis("chate", "Pranešimus rodyti ir chate", "ne tik skiltyje Statusas")
    zymimasis("pasveikinimas", "Rodyti žinutę įkėlus scriptą")

    skyrius("Serverio atsakymai")
    slankiklisInt("pauze", "Pauzė tarp komandų", 300, 3000, "%d ms")
    TPilkas("Jei serveris išmeta už flood, padidink pauzę.")
    slankiklisFloat("laukti", "Kiek laukti serverio atsakymo", 0.3, 5, "%.1f s")
    TPilkas("Pardavimuose - kiek laukti kiekvieno puslapio (prie to dar pridedamos 2 s).")

    skyrius("Atnaujinimai")
    zymimasis("autoAtnaujinimai", "Automatiniai atnaujinimai", "įkėlus scriptą tikrina GitHub ir atsinaujina")
    if imgui.Button("Tikrinti atnaujinimus dabar") then atnaujinimai.tikrinti(true) end
    imgui.SameLine()
    if imgui.Button("Atsisiųsti iš naujo") then
        paklausti("Atsisiųsti Prekeivių meniu iš naujo iš GitHub?\nFailas bus pakeistas net jei versija ta pati, scriptas persikraus.",
            function() atnaujinimai.tikrinti(true, true) end)
    end
    if imgui.IsItemHovered() then
        uzuomina("Kai pas tave tokia pati versija, bet kitas failas (pvz. įkeltas rankiniu būdu)")
    end
    imgui.SameLine()
    TPilkas("v" .. tostring(thisScript().version) .. (atnaujinimai.busena and ("   " .. atnaujinimai.busena) or ""))
    if imgui.Button("Versijos pasirinkimas") and PRKV_VERSIJOS_ATIDARYTI then PRKV_VERSIJOS_ATIDARYTI() end
    if imgui.IsItemHovered() then
        uzuomina("Įdiegti bet kurią ankstesnę versiją iš GitHub (taip pat /pmversija)")
    end
    if PRKV_PRISEGTA then
        T("Versija v" .. PRKV_PRISEGTA .. " prisegta: automatiniai atnaujinimai jos nekeičia. Grįžti - pasirink naujausią.",
            SPALVA_GELTONA)
    end

    skyrius("Išvaizda")
    local TEMOS = { "Klasikinė", "Mėlyna", "Smaragdinė", "Violetinė", "Raudona", "Auksinė", "Ledinė" }
    imgui.PushItemWidth(220)
    if imgui.BeginCombo("Tema##tema", TEMOS[nust.tema] or TEMOS[2]) then
        for i, pav in ipairs(TEMOS) do
            if imgui.Selectable(pav .. "##tema" .. i, nust.tema == i) and nust.tema ~= i then
                nust.tema = i
                nustatymuRodikliai().tema[0] = i
                ui.temaPakeista = true
                pakeista()
            end
        end
        imgui.EndCombo()
    end
    imgui.PopItemWidth()
    slankiklisInt("sriftas", "Šrifto dydis", 12, 24, "%d")
    imgui.SameLine()
    if imgui.SmallButton("Perkrauti scriptą") then
        issaugotiNustatymus()
        thisScript():reload()
    end
    TPilkas("Šrifto dydis pritaikomas perkrovus scriptą.")
    slankiklisFloat("langoAlfa", "Lango nepermatomumas", 0.5, 1.0, "%.2f")

    imgui.Spacing()
    imgui.Separator()
    if imgui.Button("Atkurti numatytus nustatymus") then
        for k, v in pairs(NUMATYTI_NUSTATYMAI) do nust[k] = v end
        nustUI = nil
        langoAlfa()
        pakeista()
        ui.temaPakeista = true
    end
end

---------------------------------------------------------------- UI: PATIKROS STATUSAS
KONST.STATUSO_SPALVOS = {
    info = SPALVA_ZALIA,
    klaida = SPALVA_ZALIA,
    serveris = imgui.ImVec4(0.62, 0.80, 1.00, 1.00),
    ispejimas = SPALVA_RAUDONA,
}

local function trukmesTekstas(sek)
    sek = math.max(0, math.floor(sek + 0.5))
    if sek < 60 then return sek .. " s" end
    return string.format("%d min %02d s", math.floor(sek / 60), sek % 60)
end

local function rodytiStatusa()
    T("Statusas", nil, true)
    TPilkas("Čia rodoma viskas, ką scriptas daro ir ką praneša.")
    imgui.Separator()

    local p = statusas.patikra
    if p then
        local vyksta = p.busena == "vyksta"
        local trukme = vyksta and (localClock() - p.t0) or (p.trukme or 0)
        T(p.pavadinimas)
        imgui.SameLine()
        if vyksta then T("- vyksta", SPALVA_ZALIA)
        elseif p.busena == "nutraukta" then T("- nutraukta", SPALVA_RAUDONA)
        else T("- baigta", SPALVA_ZALIA) end
        local eilute = "Pradėta: " .. p.pradzia .. "   Trukmė: " .. trukmesTekstas(trukme)
        if vyksta and eiga.viso > 0 and eiga.dabar > 0 then
            local liko = trukme / eiga.dabar * (eiga.viso - eiga.dabar)
            eilute = eilute .. "   Liko apie ~" .. trukmesTekstas(liko)
        end
        TPilkas(eilute)
        if vyksta then
            eigosJuosta()
            T("Rekomenduojama nedaryti jokių veiksmų (teleportų ar pnš.) kol vyksta patikra.", SPALVA_RAUDONA)
        end
        imgui.Separator()
    end

    T(string.format("Įrašai (%d)", #statusas.irasai))
    if not uzimtas and #statusas.irasai > 0 then
        imgui.SameLine()
        if imgui.SmallButton("Išvalyti##statusas") then
            statusas.irasai, statusas.patikra, statusas.naujas = {}, nil, nil
        end
    end

    imgui.BeginChild("##statuso_irasai", imgui.ImVec2(0, 0), true)
    imgui.PushTextWrapPos(0)
    for i, e in ipairs(statusas.irasai) do
        if e.tipas == "antraste" then
            if i > 1 then imgui.Spacing() end
            TPilkas(e.laikas)
            imgui.SameLine()
            T(e.tekstas)
            imgui.Separator()
        else
            TPilkas(e.laikas)
            imgui.SameLine()
            T(e.tekstas, KONST.STATUSO_SPALVOS[e.tipas] or SPALVA_ZALIA)
        end
    end
    imgui.PopTextWrapPos()
    if statusas.slinkti then
        imgui.SetScrollHereY(1.0)
        statusas.slinkti = false
    end
    imgui.EndChild()
end

local function rodytiStatusoPunkta()
    return uzimtas or statusas.patikra ~= nil or #statusas.irasai > 0
end

TURINYS.statusas = rodytiStatusa

-- skiltis "Pardavimai" (/visipardavimai)
TURINYS.pardavimai = function()
    local P = pardavimai
    local d = P.duomenys
    -- atidarius: jei duomenų nėra arba jie senesni nei 5 min - atnaujinam
    if not P.matomas then
        P.matomas = true
        if not P.kraunama and (not d or (not d.atsitiktiniai and os.time() - (d.laikas or 0) > 300)) then P.atnaujinti() end
    end
    T("Prekeivių pardavimai", nil, true)
    imgui.PushTextWrapPos(0)
    TPilkas(KOMANDOS.pardavimai .. " - visų prekeivių pardavimai per 7 dienas (senesnių serveris nesaugo). Raudonai - kaina "
        .. "neatitinka kainoraščio. Vielos už 20.000€ (bendradarbiui) ir paketai nežymimi. Pirkėjo [N] ir [N][P] - nalogo kainos, "
        .. "[P] - paslaugų kainos. Paspaudus nicką - nukopijuojamas.")
    imgui.PopTextWrapPos()
    T("NEPAMIRŠK DAR KARTĄ PATIKRINTI PARDAVIMŲ PER PAČIO SERVERIO /VISIPARDAVIMAI", SPALVA_RAUDONA)
    imgui.Separator()
    if P.kraunama then
        local r = rinkimas.pardavimai
        if imgui.SmallButton("Stabdyti##pd_stop") and r then r.stabdyti = true end
    elseif imgui.SmallButton("Atnaujinti##pd_atn") then
        P.atnaujinti()
    end
    if nust.dev then
        imgui.SameLine()
        if imgui.SmallButton("Sugeneruoti (Dev)##pd_dev") then P.duomenys = P.atsitiktiniai() d = P.duomenys end
    end
    imgui.SameLine()
    imgui.PushItemWidth(170)
    imgui.InputText("Ieškoti nicko##pd_paieska", P.paieska, ffi.sizeof(P.paieska))
    imgui.PopItemWidth()
    imgui.SameLine()
    imgui.Checkbox("Tik blogos kainos##pd_blogi", P.tikBlogi)
    imgui.SameLine()
    if imgui.SmallButton((P.rodytiKainorasti and "Slėpti kainoraštį" or "Kainoraštis") .. "##pd_kain") then
        P.rodytiKainorasti = not P.rodytiKainorasti
    end
    if P.kraunama then
        local r = rinkimas.pardavimai
        TPilkas(string.format("Gaunama iš serverio... %d psl., %d įrašų", r and r.puslapiai or 0, r and #r.irasai or 0))
    end
    if P.klaida then T(P.klaida, SPALVA_RAUDONA) end

    if P.rodytiKainorasti then P.kainorastis() end
    imgui.Separator()

    if not d then
        if not P.kraunama then TPilkas("Duomenų dar nėra. Spausk \"Atnaujinti\".") end
        return
    end

    -- suvestinė: kiek blogų, kurie pardavėjai
    local blogu, pagalPardaveja, pardavejai = 0, {}, {}
    for _, e in ipairs(d.irasai) do
        if P.blogas(e) then
            blogu = blogu + 1
            if not pagalPardaveja[e.pardavejas] then
                pagalPardaveja[e.pardavejas] = 0
                pardavejai[#pardavejai + 1] = e.pardavejas
            end
            pagalPardaveja[e.pardavejas] = pagalPardaveja[e.pardavejas] + 1
        end
    end
    table.sort(pardavejai, function(a, b) return pagalPardaveja[a] > pagalPardaveja[b] end)
    TPilkas(string.format("Gauta: %s   Įrašų: %d (%d psl.)", tekst(d.gauta), #d.irasai, d.puslapiai or 0))
    imgui.SameLine()
    TPilkas("(?)")
    if imgui.IsItemHovered() then
        uzuomina("Serverio /visipardavimai sąraše naujausi pardavimai viršuje, tad atsiradus naujam pardavimui\n"
            .. "visų kitų numeriai padidėja. Todėl pardavimą serverio sąraše ieškok pagal laiką, ne pagal numerį.")
    end
    imgui.SameLine()
    T(string.format("Blogų kainų: %d", blogu), blogu > 0 and SPALVA_RAUDONA or SPALVA_ZALIA)
    if d.atsitiktiniai then T("Dev režimas: rodomi atsitiktiniai duomenys.", SPALVA_GELTONA) end
    if #pardavejai > 0 then
        local dalys = {}
        for _, n in ipairs(pardavejai) do dalys[#dalys + 1] = string.format("%s (%d)", n, pagalPardaveja[n]) end
        TPilkas("Pardavėjai su blogomis kainomis:")
        imgui.SameLine()
        imgui.PushTextWrapPos(0)
        T(table.concat(dalys, ", "), SPALVA_RAUDONA)
        imgui.PopTextWrapPos()
        if imgui.SmallButton("Kopijuoti blogas kainas##pd_kop") then
            local eil = {}
            for _, e in ipairs(d.irasai) do
                if P.blogas(e) then eil[#eil + 1] = e.eilute .. " | " .. P.busenosTekstas(e) end
            end
            kopijavimas.kopijuoti(table.concat(eil, "\n"), "pd_kop")
        end
        kopijavimas.uzuomina("pd_kop")
    end

    local paieska = skaityti(P.paieska):lower()
    local function rodyti(e)
        if P.tikBlogi[0] and not P.blogas(e) then return false end
        return paieska == "" or e.pardavejas:lower():find(paieska, 1, true) or e.pirkejas:lower():find(paieska, 1, true)
    end
    -- nickas paspaudžiamas (kopijuoja)
    local function nickas(vardas, raktas, priedas)
        local dydis = imgui.CalcTextSize(vardas)
        if imgui.Selectable(vardas .. "##" .. raktas, false, 0, imgui.ImVec2(dydis.x, 0)) then
            kopijavimas.kopijuoti(vardas, raktas)
        end
        kopijavimas.uzuomina(raktas)
        if priedas and priedas ~= "" then imgui.SameLine(0, 2) T(priedas, SPALVA_GELTONA) end
    end

    imgui.BeginChild("##pd_lentele", imgui.ImVec2(0, 0), false)
    lentelesStulpeliai(6, "##pd_st", true)
    imgui.SetColumnWidth(0, imgui.CalcTextSize("2026-11-29 17:13:01").x + 20)
    imgui.SetColumnWidth(1, imgui.CalcTextSize("Vardas_Pavardenis_XX").x + 20)
    imgui.SetColumnWidth(2, imgui.CalcTextSize("Sniper Rifle su 100 kulkų").x + 20)
    imgui.SetColumnWidth(3, imgui.CalcTextSize("300.000.000 €").x + 20)
    imgui.SetColumnWidth(4, imgui.CalcTextSize("Vardas_Pavardenis[N][P]").x + 24)
    TPilkas("Data") imgui.NextColumn()
    TPilkas("Pardavėjas") imgui.NextColumn()
    TPilkas("Prekė") imgui.NextColumn()
    TPilkas("Kaina") imgui.NextColumn()
    TPilkas("Pirkėjas") imgui.NextColumn()
    TPilkas("Turėtų būti") imgui.NextColumn()
    imgui.Separator()
    local rodoma = 0
    for i, e in ipairs(d.irasai) do
        if rodyti(e) then
            rodoma = rodoma + 1
            local blogas = P.blogas(e)
            local spalva = (e.busena == "brangiau") and SPALVA_GELTONA or (blogas and SPALVA_RAUDONA or nil)
            TPilkas(e.data) imgui.NextColumn()
            nickas(e.pardavejas, "pd_p" .. i) imgui.NextColumn()
            T(e.preke) imgui.NextColumn()
            T(formatuotiSuma(e.suma) .. " €", spalva) imgui.NextColumn()
            nickas(e.pirkejas, "pd_k" .. i, e.zymes) imgui.NextColumn()
            if e.busena == "gerai" then
                T("gerai", SPALVA_ZALIA)
            elseif e.busena == "praleista" or e.busena == "nezinoma" then
                TPilkas(e.pastaba or "-")
            else
                T(P.busenosTekstas(e), spalva)
            end
            if e.pastaba and imgui.IsItemHovered() then uzuomina((e.pastaba:gsub("%%", "%%%%"))) end
            imgui.NextColumn()
        end
    end
    stulpeliuPabaiga()
    if rodoma == 0 then TPilkas("Nieko nerasta.") end
    imgui.EndChild()
end

-- trumpas paaiškinimas lentelėje ir kopijuojant
function pardavimai.busenosTekstas(e)
    if e.busena == "pigiau" or e.busena == "brangiau" then
        return string.format("%s € (%s %s €)", formatuotiSuma(e.tikimasi), e.busena == "pigiau" and "pigiau" or "brangiau",
            formatuotiSuma(math.abs(e.tikimasi - e.suma)))
    end
    return e.pastaba or e.busena
end

-- kainoraštis (iš tų pačių lentelių, pagal kurias tikrinama)
function pardavimai.kainorastis()
    local P = pardavimai
    local function kaina(k, g)
        if not k then return "neparduodama" end
        if g and g.kulka then return formatuotiSuma(k) .. " €/kulka" end
        if g and g.pakuote then return formatuotiSuma(k) .. " €/" .. g.pakuote .. " kulkų" end
        return formatuotiSuma(k) .. " €"
    end
    imgui.BeginChild("##pd_kainorastis", imgui.ImVec2(0, 220), true)
    lentelesStulpeliai(4, "##pd_kain_st", true)
    TPilkas("Prekė") imgui.NextColumn()
    TPilkas("Įprasta") imgui.NextColumn()
    TPilkas("Paslaugos [P]") imgui.NextColumn()
    TPilkas("Nalogas [N], [N][P]") imgui.NextColumn()
    imgui.Separator()
    local narkotikai = { "zole", "heroinas", "kokainas" }
    for _, raktas in ipairs(narkotikai) do
        local n = P.NARKOTIKAI[raktas]
        T(n.pav) imgui.NextColumn()
        for l = 1, 3 do T(formatuotiSuma(n.kainos[l]) .. " €/" .. n.vnt) imgui.NextColumn() end
    end
    local ginklai = {}
    for raktas, g in pairs(P.GINKLAI) do ginklai[#ginklai + 1] = { raktas, g } end
    table.sort(ginklai, function(a, b) return a[2].pav < b[2].pav end)
    for _, x in ipairs(ginklai) do
        local g = x[2]
        T(g.pav) imgui.NextColumn()
        for l = 1, 3 do T(kaina(g.kainos[l], g), not g.kainos[l] and SPALVA_RAUDONA or nil) imgui.NextColumn() end
    end
    T("Viela") imgui.NextColumn()
    for l = 1, 3 do T(formatuotiSuma(P.VIELA[l]) .. " €") imgui.NextColumn() end
    T("Viela bendradarbiui") imgui.NextColumn()
    TPilkas(formatuotiSuma(P.VIELA_BENDRADARBIUI) .. " € (nežymima)") imgui.NextColumn()
    imgui.NextColumn() imgui.NextColumn()
    stulpeliuPabaiga()
    imgui.EndChild()
end

-- skiltis "Pliusai"
TURINYS.pliusai = function()
    local P = pliusai
    if skaityti(P.nuo) == "" then irasyti(P.nuo, os.date(DATOS_FORMATAS, os.time() - 7 * 86400)) end
    if skaityti(P.iki) == "" then irasyti(P.iki, os.date(DATOS_FORMATAS, os.time() - 86400)) end
    T("Pliusai", nil, true)
    imgui.PushTextWrapPos(0)
    TPilkas(string.format("Kiekvienai dienai %s <data>. Kas %d iškvietimai - 1 pliusas, kas %d pardavimai - 1 pliusas, kas %d min "
        .. "su darbine uniforma - 1 pliusas, bet minutės skaičiuojamos tik tą dieną, kai surinko bent %d iškvietimus arba "
        .. "%d pardavimus. Kiekviena diena skaičiuojama atskirai, tada sudedama. Paspaudus nicką - rodomos dienos.",
        KOMANDOS.visidarbuotojai:match("^(/%S+)"), P.ISKV, P.PARD, P.MIN, P.ISKV, P.PARD))
    imgui.PopTextWrapPos()
    imgui.Separator()

    -- laikotarpis
    imgui.PushItemWidth(100)
    imgui.InputText("Nuo##pl_nuo", P.nuo, ffi.sizeof(P.nuo))
    imgui.SameLine()
    imgui.InputText("Iki##pl_iki", P.iki, ffi.sizeof(P.iki))
    imgui.PopItemWidth()
    local function nustatyti(nuo, iki)
        irasyti(P.nuo, os.date(DATOS_FORMATAS, nuo))
        irasyti(P.iki, os.date(DATOS_FORMATAS, iki))
    end
    local dabar = os.time()
    local savDiena = (tonumber(os.date("%w", dabar)) + 6) % 7          -- 0 = pirmadienis
    imgui.SameLine()
    if imgui.SmallButton("Vakar##pl_vakar") then nustatyti(dabar - 86400, dabar - 86400) end
    imgui.SameLine()
    if imgui.SmallButton("Ši savaitė##pl_si") then nustatyti(dabar - savDiena * 86400, dabar) end
    imgui.SameLine()
    if imgui.SmallButton("Praėjusi savaitė##pl_praeita") then
        nustatyti(dabar - (savDiena + 7) * 86400, dabar - (savDiena + 1) * 86400)
    end
    imgui.SameLine()
    if imgui.SmallButton("7 d.##pl_7") then nustatyti(dabar - 7 * 86400, dabar - 86400) end

    if P.vyksta then
        if imgui.SmallButton("Stabdyti##pl_stop") then P.stabdyti = true end
        imgui.SameLine()
        TPilkas(string.format("Renkama... %d / %d d.", P.vyksta.dabar, #P.vyksta.R.datos))
    else
        if spalvotasMygtukas("Skaičiuoti##pl_tikr", MYGTUKAS_ZALIAS) then P.tikrinti(skaityti(P.nuo), skaityti(P.iki)) end
        local datos = P.datos(skaityti(P.nuo), skaityti(P.iki))
        if datos then
            imgui.SameLine()
            TPilkas(string.format("%d d. - %d komandų, apie %d s", #datos, #datos,
                math.ceil(#datos * (math.max(PAUZE / 1000, 0.3) + 0.6))))
        end
        if nust.dev then
            imgui.SameLine()
            if imgui.SmallButton("Sugeneruoti (Dev)##pl_dev") then
                local d = P.datos(skaityti(P.nuo), skaityti(P.iki))
                if d then P.duomenys = P.atsitiktiniai(d) end
            end
        end
    end
    if P.klaida then T(P.klaida, SPALVA_RAUDONA) end
    imgui.Separator()

    local R = P.duomenys
    if not R then
        if not P.vyksta then TPilkas("Duomenų dar nėra. Pasirink laikotarpį ir spausk \"Skaičiuoti\".") end
        return
    end
    local datos = R.datos

    -- suvestinė
    local msZ, pkZ = misijos.procentuZemelapis(), paketai.procentuZemelapis()
    local eil, viso = {}, { pi = 0, pp = 0, pm = 0, pk = 0, ms = 0, is = 0, iskv = 0, pard = 0, uniforma = 0 }
    local paieska = skaityti(P.paieska):lower()
    for _, x in ipairs(R.darbuotojai) do
        local s = P.sumos(x, datos)
        -- paketai (Paketų skiltis) ir įvykdytos dienos misijos (Dienos misijų skiltis)
        s.pk, s.ms = 0, 0
        for _, data in ipairs(datos) do
            local k = x.nickas:lower() .. "|" .. data
            s.pk, s.ms = s.pk + (pkZ[k] or 0), s.ms + (msZ[k] or 0)
        end
        s.is = s.is + s.pk + s.ms
        for _, k in ipairs({ "pi", "pp", "pm", "pk", "ms", "is", "iskv", "pard", "uniforma" }) do viso[k] = viso[k] + s[k] end
        if paieska == "" or x.nickas:lower():find(paieska, 1, true) then eil[#eil + 1] = { x = x, s = s } end
    end
    table.sort(eil, function(a, b)
        if a.s.is ~= b.s.is then return a.s.is > b.s.is end
        return a.x.nickas:lower() < b.x.nickas:lower()
    end)
    local neatsake = {}
    for _, data in ipairs(datos) do if R.neatsake and R.neatsake[data] then neatsake[#neatsake + 1] = data end end
    T(string.format("%s%s", datos[1], #datos > 1 and (" - " .. datos[#datos] .. string.format(" (%d d.)", #datos)) or ""))
    imgui.SameLine()
    TPilkas(string.format("Gauta: %s   Darbuotojų: %d%s", tostring(R.gauta), #R.darbuotojai, R.sustabdyta and "   (sustabdyta)" or ""))
    imgui.SameLine()
    T(string.format("Iš viso pliusų: %d", viso.is), SPALVA_ZALIA)
    if R.atsitiktiniai then T("Dev režimas: rodomi atsitiktiniai duomenys.", SPALVA_GELTONA) end
    if #neatsake > 0 then T("Negautas atsakymas už: " .. table.concat(neatsake, ", "), SPALVA_GELTONA) end

    imgui.PushItemWidth(170)
    imgui.InputText("Ieškoti nicko##pl_paieska", P.paieska, ffi.sizeof(P.paieska))
    imgui.PopItemWidth()
    imgui.SameLine()
    if imgui.SmallButton("Kopijuoti pliusus##pl_kop") then
        local t = { string.format("Pliusai %s%s", datos[1], #datos > 1 and (" - " .. datos[#datos]) or "") }
        for _, e in ipairs(eil) do
            t[#t + 1] = string.format("%s - %d (iškvietimai %d -> %d, pardavimai %d -> %d, minutės su uniforma %d -> %d, paketai %d, dienos misijos %d)",
                e.x.nickas, e.s.is, e.s.iskv, e.s.pi, e.s.pard, e.s.pp, e.s.uniforma, e.s.pm, e.s.pk, e.s.ms)
        end
        kopijavimas.kopijuoti(table.concat(t, "\n"), "pl_kop")
    end
    kopijavimas.uzuomina("pl_kop")

    -- lentelė
    local apacia = imgui.GetTextLineHeightWithSpacing() + 12
    imgui.BeginChild("##pl_lentele", imgui.ImVec2(0, -apacia), false)
    local function stulpeliai(id)
        lentelesStulpeliai(10, id, true)
        imgui.SetColumnWidth(0, imgui.CalcTextSize("Vardas_Pavardenis_XXX").x + 30)
        for k = 1, 8 do imgui.SetColumnWidth(k, imgui.CalcTextSize(k == 3 and "Min. su unif." or "+ pardavimai").x + 24) end
    end
    stulpeliai("##pl_st")
    TPilkas("Nickas") imgui.NextColumn()
    TPilkas("Iškvietimai") imgui.NextColumn()
    TPilkas("Pardavimai") imgui.NextColumn()
    TPilkas("Min. su unif.") imgui.NextColumn()
    TPilkas("+ iškvietimai") imgui.NextColumn()
    TPilkas("+ pardavimai") imgui.NextColumn()
    TPilkas("+ minutės") imgui.NextColumn()
    TPilkas("+ paketai")
    if imgui.IsItemHovered() then uzuomina("Iš Paketų skilties: kas 5 paketai – 1, daugiausia 10 per dieną.\nRodoma tik už dienas, kurios ten patikrintos.") end
    imgui.NextColumn()
    TPilkas("+ misijos")
    if imgui.IsItemHovered() then uzuomina("Iš Dienos misijų skilties: +1 už kiekvieną dieną, kai pateikta (ir neatmesta)\nanketa ir dienos misija įvykdyta.") end
    imgui.NextColumn()
    TPilkas("Pliusų") imgui.NextColumn()
    imgui.Separator()
    local function sk(v, spalva)
        if v == 0 then TPilkas("0") else T(tostring(v), spalva) end
        imgui.NextColumn()
    end
    for i, e in ipairs(eil) do
        local x, s = e.x, e.s
        local isskl = P.isskleista[x.nickas]
        if imgui.Selectable((isskl and "- " or "+ ") .. x.nickas .. "##pl_n" .. i, false) then
            P.isskleista[x.nickas] = not isskl or nil
        end
        if imgui.IsItemHovered() then uzuomina(isskl and "Paslėpti dienas" or "Rodyti dienas") end
        imgui.NextColumn()
        sk(s.iskv) sk(s.pard) sk(s.uniforma)
        sk(s.pi, SPALVA_ZALIA) sk(s.pp, SPALVA_ZALIA) sk(s.pm, SPALVA_ZALIA) sk(s.pk, SPALVA_ZALIA) sk(s.ms, SPALVA_ZALIA)
        T(tostring(s.is), s.is > 0 and SPALVA_ZALIA or nil) imgui.NextColumn()
        if isskl then
            for _, data in ipairs(datos) do
                local d = x.dienos[data]
                TPilkas("    " .. data) imgui.NextColumn()
                if not d then
                    TPilkas(R.neatsake and R.neatsake[data] and "negautas atsakymas" or "nėra sąraše") imgui.NextColumn()
                    for _ = 1, 8 do imgui.NextColumn() end
                else
                    local pi, pp, pm, tinka = P.dienos(d)
                    TPilkas(tostring(d.iskv)) imgui.NextColumn()
                    TPilkas(tostring(d.pard)) imgui.NextColumn()
                    TPilkas(string.format("%d / %d", d.uniforma, d.viso))
                    if imgui.IsItemHovered() then
                        uzuomina(d.vienasSkaicius and "Šiandienai serveris rodo tik vieną skaičių - imamas jis"
                            or string.format("Su darbine uniforma %d min, iš viso pražaista %d min", d.uniforma, d.viso))
                    end
                    imgui.NextColumn()
                    TPilkas(pi > 0 and ("+" .. pi) or "0") imgui.NextColumn()
                    TPilkas(pp > 0 and ("+" .. pp) or "0") imgui.NextColumn()
                    if tinka then TPilkas(pm > 0 and ("+" .. pm) or "0")
                    else T("neskaičiuojama", SPALVA_GELTONA) end
                    if not tinka and imgui.IsItemHovered() then
                        uzuomina(string.format("Tą dieną mažiau nei %d iškvietimai ir mažiau nei %d pardavimai", P.ISKV, P.PARD))
                    end
                    imgui.NextColumn()
                    local k = x.nickas:lower() .. "|" .. data
                    local pk, ms = pkZ[k] or 0, msZ[k] or 0
                    TPilkas(pk > 0 and ("+" .. pk) or "0") imgui.NextColumn()
                    TPilkas(ms > 0 and ("+" .. ms) or "0") imgui.NextColumn()
                    TPilkas(tostring(pi + pp + pm + pk + ms)) imgui.NextColumn()
                end
            end
        end
    end
    stulpeliuPabaiga()
    if #eil == 0 then TPilkas("Nieko nerasta.") end
    imgui.EndChild()

    imgui.Separator()
    stulpeliai("##pl_suv")
    T("Iš viso", SPALVA_GELTONA) imgui.NextColumn()
    sk(viso.iskv) sk(viso.pard) sk(viso.uniforma)
    sk(viso.pi, SPALVA_ZALIA) sk(viso.pp, SPALVA_ZALIA) sk(viso.pm, SPALVA_ZALIA) sk(viso.pk, SPALVA_ZALIA) sk(viso.ms, SPALVA_ZALIA)
    T(tostring(viso.is), SPALVA_ZALIA) imgui.NextColumn()
    stulpeliuPabaiga()
end

-- tekstas su SA-MP spalvų kodais {RRGGBB} (UTF-8) -> spalvota eilutė
local function dzSpalvotai(tekstas, numatyta)
    local spalva = numatyta or imgui.ImVec4(1, 1, 1, 1)
    local pos, pirmas = 1, true
    tekstas = tostring(tekstas or "")
    while pos <= #tekstas do
        local a, b, hex = tekstas:find("{(%x%x%x%x%x%x)}", pos)
        local dalis = tekstas:sub(pos, a and (a - 1) or #tekstas)
        if dalis ~= "" then
            if not pirmas then imgui.SameLine(0, 0) end
            imgui.TextColored(spalva, (dalis:gsub("%%", "%%%%")))
            pirmas = false
        end
        if not a then break end
        spalva = imgui.ImVec4(tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255,
            tonumber(hex:sub(5, 6), 16) / 255, 1)
        pos = b + 1
    end
    if pirmas then imgui.TextUnformatted(" ") end
end

local function dzIskarpine()
    local t = imgui.GetClipboardText and imgui.GetClipboardText()
    if t ~= nil and type(t) ~= "string" then t = ffi.string(t) end
    if (not t or t == "") and getClipboardText then
        local c = getClipboardText()
        t = c and dzU8(c) or ""
    end
    return t or ""
end

local function dzSkiltis(Z)
    local kitas = dzinutes[1]
    T(Z.pavadinimas, nil, true)
    imgui.PushTextWrapPos(0)
    TPilkas("Scriptas pats atidaro " .. Z.komanda .. ", paspaudžia Keisti ir nuskaito visas eilutes su spalvų kodais. "
        .. "Pataisyk tik tai, ką nori (pvz. vieną žodį), ir spausk „Išsaugoti“ – scriptas kiekvienai pakeistai eilutei "
        .. "paspaus Redaguoti ir įves visą eilutę už tave, tada nuskaitys iš naujo ir patikrins. "
        .. "Spalvos rašomos kodais {RRGGBB}, pvz. {00FF00}žalia{FFFFFF}. Užvedus pelę ant eilutės – peržiūra su spalvomis.")
    imgui.PopTextWrapPos()
    imgui.Separator()

    if dzinutes.laukiama and uzimtas then
        -- vyksta fone: rodom, ką scriptas daro
        T("Vykdoma: " .. tostring(eiga.tekstas or "..."), SPALVA_GELTONA)
        if (eiga.viso or 0) > 1 then imgui.SameLine() TPilkas(string.format("(%d / %d)", eiga.dabar or 0, eiga.viso)) end
    elseif spalvotasMygtukas((Z.eilutes and "Nuskaityti iš naujo" or "Nuskaityti") .. "##dz_sk" .. Z.id, MYGTUKAS_ZALIAS) then
        Z.skiriasi, Z.buvusios = nil, nil
        dzinutes.nuskaityti(Z)
    end
    if not Z.eilutes then
        if Z.klaida then T(Z.klaida, SPALVA_RAUDONA) end
        if nust.dev then TPilkas("Dev režimas: nuskaičius bus parodytas pavyzdys (serveriui nieko nesiunčiama).") end
        if not Z.klaida and not uzimtas then TPilkas("Spausk „Nuskaityti“.") end
        return
    end

    local pak = dzinutes.pakeitimai(Z)
    local rangasKeiciamas = Z.suRangu and Z.naujasRangas and Z.naujasRangas.pavadinimas ~= Z.rangas
    local viso = #pak + (rangasKeiciamas and 1 or 0)
    imgui.SameLine()
    if viso > 0 then
        if spalvotasMygtukas(string.format("Išsaugoti (%d)##dz_is%s", viso, Z.id), MYGTUKAS_ZALIAS) then
            local nr, ilgos = {}, {}
            for _, p in ipairs(pak) do
                nr[#nr + 1] = tostring(p.e.nr)
                local ilgis = dzIlgis(p.naujas)
                if ilgis > dzinutes.MAX_ILGIS then ilgos[#ilgos + 1] = string.format("%d (%d simb.)", p.e.nr, ilgis) end
            end
            local naujas = rangasKeiciamas and Z.naujasRangas or nil
            paklausti(string.format("Išsaugoti %s?%s%s%s", Z.komanda,
                #nr > 0 and ("\nPakeistos eilutės: " .. table.concat(nr, ", ")) or "",
                naujas and ("\nRangas: " .. tostring(Z.rangas) .. " -> " .. naujas.pavadinimas) or "",
                #ilgos > 0 and string.format("\n\nDĖMESIO: per ilgos eilutės (daugiausia %d simb. su spalvų kodais): %s.\n"
                    .. "Serveris jas greičiausiai ištrins – geriau sutrumpink.", dzinutes.MAX_ILGIS, table.concat(ilgos, ", ")) or ""),
                function() dzinutes.issaugoti(Z, naujas) Z.naujasRangas = nil end)
        end
        imgui.SameLine()
        if imgui.Button("Atšaukti pakeitimus##dz_at" .. Z.id) then
            for _, e in ipairs(Z.eilutes) do dzIrasyti(e.buf, e.tekstas) end
            Z.naujasRangas = nil
        end
    else
        TPilkas("Pakeitimų nėra")
    end
    imgui.SameLine()
    if imgui.Button("Kopijuoti viską##dz_kv" .. Z.id) then
        local t = {}
        for i, e in ipairs(Z.eilutes) do t[i] = ffi.string(e.buf) end
        kopijavimas.kopijuoti(table.concat(t, "\n"), "dz_kv" .. Z.id)
    end
    if imgui.IsItemHovered() then
        uzuomina(kopijavimas.raktas == "dz_kv" .. Z.id and localClock() - kopijavimas.t < 1.5 and "Nukopijuota!"
            or "Visos eilutės su spalvų kodais, po vieną eilutėje (tuščios - tuščios)")
    end
    imgui.SameLine()
    if imgui.Button("Įklijuoti viską##dz_ik" .. Z.id) then
        local t, i = dzIskarpine(), 0
        if t ~= "" then
            for eil in (t:gsub("\r", "") .. "\n"):gmatch("(.-)\n") do
                i = i + 1
                if Z.eilutes[i] then dzIrasyti(Z.eilutes[i].buf, eil) end
            end
            for j = i + 1, #Z.eilutes do dzIrasyti(Z.eilutes[j].buf, "") end
        end
    end
    if imgui.IsItemHovered() then
        uzuomina("Pakeičia visas eilutes iškarpinės tekstu (po vieną eilutėje).\nServeryje niekas nepasikeis, kol nepaspausi „Išsaugoti“.")
    end
    if Z ~= kitas and kitas.eilutes then
        imgui.SameLine()
        if imgui.Button("Perkelti iš " .. kitas.komanda .. "##dz_pk" .. Z.id) then
            for i, e in ipairs(Z.eilutes) do dzIrasyti(e.buf, kitas.eilutes[i] and ffi.string(kitas.eilutes[i].buf) or "") end
        end
        if imgui.IsItemHovered() then uzuomina("Įrašo " .. kitas.komanda .. " eilutes į šias (dar neišsaugo)") end
    end
    imgui.SameLine()
    imgui.Checkbox("Peržiūra##dz_pz" .. Z.id, Z.rodytiPerziura)

    TPilkas(string.format("Nuskaityta: %s%s", tostring(Z.gauta), Z.dev and "   (Dev - pavyzdys, serveriui nesiunčiama)" or ""))
    if Z.klaida then
        imgui.PushTextWrapPos(0)
        T(Z.klaida, SPALVA_RAUDONA)
        imgui.PopTextWrapPos()
    end
    if Z.info and Z.info ~= "" then
        imgui.PushTextWrapPos(0)
        TPilkas("Serverio redagavimo langas: " .. Z.info)
        imgui.PopTextWrapPos()
    end

    -- /dzinute2: nuo kurio rango leidžiama žiūrėti
    if Z.suRangu then
        imgui.AlignTextToFramePadding()
        T("Žiūrėti leidžiama nuo rango:")
        imgui.SameLine()
        imgui.PushItemWidth(220)
        local rodomas = Z.naujasRangas and Z.naujasRangas.pavadinimas or tostring(Z.rangas or "?")
        if imgui.BeginCombo("##dz_rangas" .. Z.id, rodomas) then
            for _, r in ipairs(Z.rangai or {}) do
                local pav = r.pavadinimas ~= "" and r.pavadinimas or "(tuščias)"
                if imgui.Selectable(string.format("%d. %s##dz_r%d", r.idx + 1, pav, r.idx), pav == rodomas) then
                    Z.naujasRangas = (r.pavadinimas ~= Z.rangas) and r or nil
                end
            end
            imgui.EndCombo()
        end
        imgui.PopItemWidth()
        if rangasKeiciamas then
            imgui.SameLine()
            T("(dabar: " .. tostring(Z.rangas) .. ", bus pakeista išsaugojus)", SPALVA_GELTONA)
        elseif not Z.rangai then
            imgui.SameLine()
            TPilkas("rangų sąrašas nenuskaitytas")
        end
    end

    -- ankstesnės versijos: įkeliamos į laukelius (serveryje niekas nepasikeičia, kol neišsaugai)
    local ist = dzinutes.istorija[Z.id]
    if ist and #ist > 0 then
        imgui.AlignTextToFramePadding()
        TPilkas("Ankstesnės versijos:")
        imgui.SameLine()
        imgui.PushItemWidth(300)
        if imgui.BeginCombo("##dz_ver" .. Z.id, "Įkelti į laukelius...") then
            for i, v in ipairs(ist) do
                local netuscios = 0
                for _, t in ipairs(v.eilutes) do if apkarpyti(nuimtiSpalvas(t)) ~= "" then netuscios = netuscios + 1 end end
                if imgui.Selectable(string.format("%s  (%d eil.)%s##dz_v%d", v.laikas, netuscios, i == 1 and "  - naujausia" or "", i), false) then
                    for j, e in ipairs(Z.eilutes) do dzIrasyti(e.buf, v.eilutes[j] or "") end
                end
                if imgui.IsItemHovered() then
                    imgui.BeginTooltip()
                    for _, t in ipairs(v.eilutes) do if apkarpyti(nuimtiSpalvas(t)) ~= "" then dzSpalvotai(t) end end
                    imgui.EndTooltip()
                end
            end
            imgui.EndCombo()
        end
        imgui.PopItemWidth()
        if imgui.IsItemHovered() then
            uzuomina("Kiekvieną kartą nuskaičius ar prieš išsaugant įsimenama, kas buvo serveryje.\n"
                .. "Pasirinkus versiją jos eilutės įrašomos į laukelius – tada spausk „Išsaugoti“.")
        end
    end

    -- serveris ' nepriima (išsaugo kaip \'), todėl pasiūlom pakeisti tašku (300'000€ -> 300.000€)
    local suKabute = 0
    for _, e in ipairs(Z.eilutes) do if ffi.string(e.buf):find("'", 1, true) then suKabute = suKabute + 1 end end
    if suKabute > 0 then
        T(string.format("%d eil. yra simbolis ' – serveris jį išsaugo kaip \\'.", suKabute), SPALVA_GELTONA)
        imgui.SameLine()
        if imgui.SmallButton("Pakeisti ' į .##dz_kab" .. Z.id) then
            for _, e in ipairs(Z.eilutes) do
                local t = ffi.string(e.buf)
                if t:find("'", 1, true) then dzIrasyti(e.buf, (t:gsub("\\'", "."):gsub("'", "."))) end
            end
        end
        if imgui.IsItemHovered() then uzuomina("Pvz. 300'000€ ir 300\\'000€ -> 300.000€ (tik laukeliuose, tada spausk „Išsaugoti“)") end
    end

    -- spalvos: paspaudus nukopijuojamas kodas
    local spalvos, matyta = {}, {}
    for _, hex in ipairs({ "FFFFFF", "00FF00", "FF0000", "FFFF00" }) do spalvos[#spalvos + 1], matyta[hex] = hex, true end
    for _, e in ipairs(Z.eilutes) do
        for hex in ffi.string(e.buf):gmatch("{(%x%x%x%x%x%x)}") do
            hex = hex:upper()
            if not matyta[hex] then spalvos[#spalvos + 1], matyta[hex] = hex, true end
        end
    end
    TPilkas("Spalvos:")
    for _, hex in ipairs(spalvos) do
        imgui.SameLine()
        local c = imgui.ImVec4(tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255, 1)
        if spalvotasMygtukas("##dz_c" .. Z.id .. hex, c, imgui.ImVec2(18, 18)) then
            kopijavimas.kopijuoti("{" .. hex .. "}", "dz_c" .. hex)
        end
        if imgui.IsItemHovered() then
            uzuomina(kopijavimas.raktas == "dz_c" .. hex and localClock() - kopijavimas.t < 1.5 and "Nukopijuota!"
                or ("{" .. hex .. "} - spausk, kad nukopijuotum"))
        end
    end
    imgui.Separator()

    -- eilutės
    local perziura = Z.rodytiPerziura and Z.rodytiPerziura[0]
    local liko = imgui.GetContentRegionAvail().y
    local perziurosAukstis = perziura and math.floor(liko * 0.4) or 0
    imgui.BeginChild("##dz_eil" .. Z.id, imgui.ImVec2(0, perziura and -(perziurosAukstis + 8) or 0), false)
    local nrPlotis = imgui.CalcTextSize("99.").x + 10
    local mygtPlotis = imgui.CalcTextSize("Kop.AtstatytiBuvusi000/000").x + 70
    for i, e in ipairs(Z.eilutes) do
        local dabar = ffi.string(e.buf)
        local pakeista = dabar ~= e.tekstas
        imgui.AlignTextToFramePadding()
        if Z.skiriasi and Z.skiriasi[e.nr] then
            T(e.nr .. ".", SPALVA_GELTONA)
            if imgui.IsItemHovered() then
                uzuomina("Serveryje kitaip nei įvesta (laukelyje paliktas įvestas tekstas).\nĮvesta: " .. Z.skiriasi[e.nr]
                    .. "\nServeryje: " .. (e.tekstas ~= "" and e.tekstas or "(tuščia)"))
            end
        elseif pakeista then
            T(e.nr .. ".", SPALVA_GELTONA)
        else
            TPilkas(e.nr .. ".")
        end
        imgui.SameLine(nrPlotis)
        imgui.PushItemWidth(-mygtPlotis)
        imgui.InputText("##dz_t" .. Z.id .. i, e.buf, dzinutes.BUFERIS)
        imgui.PopItemWidth()
        if imgui.IsItemHovered() and not imgui.IsItemActive() and dabar ~= "" then
            imgui.BeginTooltip()
            dzSpalvotai(dabar)
            if pakeista then
                imgui.Separator()
                TPilkas("Buvo:")
                dzSpalvotai(e.tekstas ~= "" and e.tekstas or "(tuščia)")
            end
            imgui.EndTooltip()
        end
        imgui.SameLine()
        if imgui.SmallButton("Kop.##dz_k" .. Z.id .. i) then kopijavimas.kopijuoti(dabar, "dz_k" .. Z.id .. i) end
        if imgui.IsItemHovered() then
            uzuomina(kopijavimas.raktas == "dz_k" .. Z.id .. i and localClock() - kopijavimas.t < 1.5 and "Nukopijuota!"
                or "Kopijuoti eilutę su spalvų kodais")
        end
        if pakeista then
            imgui.SameLine()
            if imgui.SmallButton("Atstatyti##dz_a" .. Z.id .. i) then dzIrasyti(e.buf, e.tekstas) end
            if imgui.IsItemHovered() then uzuomina("Grąžinti tai, kas dabar serveryje") end
        end
        -- kas buvo prieš paskutinį išsaugojimą
        local buvusi = Z.buvusios and Z.buvusios[e.nr]
        if buvusi and buvusi ~= e.tekstas and buvusi ~= dabar then
            imgui.SameLine()
            if imgui.SmallButton("Buvusi##dz_b" .. Z.id .. i) then dzIrasyti(e.buf, buvusi) end
            if imgui.IsItemHovered() then
                imgui.BeginTooltip()
                TPilkas("Prieš išsaugojimą buvo (įrašys į laukelį):")
                dzSpalvotai(buvusi ~= "" and buvusi or "(tuščia)")
                imgui.EndTooltip()
            end
        end
        local ilgis = dzIlgis(dabar)
        if ilgis > dzinutes.MAX_ILGIS - 15 then
            imgui.SameLine()
            T(string.format("%d/%d", ilgis, dzinutes.MAX_ILGIS), ilgis > dzinutes.MAX_ILGIS and SPALVA_RAUDONA or SPALVA_GELTONA)
            if imgui.IsItemHovered() then
                uzuomina(string.format("Ilgis su spalvų kodais ir tarpais. Daugiau nei %d simb. eilutę serveris ištrina.", dzinutes.MAX_ILGIS))
            end
        end
    end
    imgui.EndChild()

    -- peržiūra kaip žaidime (tuščios eilutės nerodomos)
    if perziura then
        TPilkas("Peržiūra (kaip žaidimo lange, tuščios eilutės nerodomos):")
        imgui.PushStyleColor(imgui.Col.ChildBg, imgui.ImVec4(0, 0, 0, 0.85))
        imgui.BeginChild("##dz_pz" .. Z.id, imgui.ImVec2(0, 0), true)
        for _, e in ipairs(Z.eilutes) do
            local t = ffi.string(e.buf)
            if apkarpyti(nuimtiSpalvas(t)) ~= "" then dzSpalvotai(t) end
        end
        imgui.EndChild()
        imgui.PopStyleColor()
    end
end

TURINYS.dzinute = function() dzSkiltis(dzinutes[1]) end
TURINYS.dzinute2 = function() dzSkiltis(dzinutes[2]) end

-- skiltis "/rlogas"
TURINYS.rlogas = function()
    local R = rlogas
    if skaityti(R.nuo) == "" then irasyti(R.nuo, os.date(DATOS_FORMATAS)) end
    if skaityti(R.iki) == "" then irasyti(R.iki, os.date(DATOS_FORMATAS)) end
    T("Pokalbių išrašas (/rlogas)", nil, true)
    imgui.PushTextWrapPos(0)
    TPilkas("Kiekvienai pasirinktai dienai scriptas parašo /rlogas <data> ir perverčia visus tos dienos puslapius, "
        .. "tada ima kitą dieną. Žinutės rodomos nuo seniausios. Paspaudus eilutę – ji nukopijuojama.")
    imgui.PopTextWrapPos()
    imgui.Separator()

    imgui.PushItemWidth(100)
    imgui.InputText("Nuo##rl_nuo", R.nuo, ffi.sizeof(R.nuo))
    imgui.SameLine()
    imgui.InputText("Iki##rl_iki", R.iki, ffi.sizeof(R.iki))
    imgui.PopItemWidth()
    local dabar = os.time()
    local function nustatyti(a, b) irasyti(R.nuo, os.date(DATOS_FORMATAS, a)) irasyti(R.iki, os.date(DATOS_FORMATAS, b)) end
    imgui.SameLine()
    if imgui.SmallButton("Šiandien##rl_s") then nustatyti(dabar, dabar) end
    imgui.SameLine()
    if imgui.SmallButton("Vakar##rl_v") then nustatyti(dabar - 86400, dabar - 86400) end
    imgui.SameLine()
    if imgui.SmallButton("3 d.##rl_3") then nustatyti(dabar - 2 * 86400, dabar) end
    imgui.SameLine()
    if imgui.SmallButton("7 d.##rl_7") then nustatyti(dabar - 6 * 86400, dabar) end

    if R.vyksta and uzimtas then
        if imgui.SmallButton("Stabdyti##rl_stop") then R.stabdyti = true end
        imgui.SameLine()
        TPilkas(string.format("Verčiami puslapiai... %s (%d / %d d.), %d psl., iš viso %d žinučių", tostring(R.vyksta.data or ""),
            R.vyksta.diena or 0, R.vyksta.dienu or 0, R.vyksta.puslapis, R.vyksta.irasu))
    elseif spalvotasMygtukas("Skaityti##rl_sk", MYGTUKAS_ZALIAS) then
        R.klaida = nil
        rlogas.skaityti(skaityti(R.nuo), skaityti(R.iki))
    end
    if nust.dev and not uzimtas then
        imgui.SameLine()
        TPilkas("Dev režimas: bus sugeneruoti atsitiktiniai duomenys.")
    end
    if R.klaida then T(R.klaida, SPALVA_RAUDONA) end
    imgui.Separator()

    local D = R.duomenys
    if not D then
        if not uzimtas then TPilkas("Duomenų dar nėra. Pasirink datą ir spausk „Skaityti“.") end
        return
    end

    -- filtrai
    local paieska, nickF = skaityti(R.paieska):lower(), skaityti(R.nickas):lower()
    local rodomi, pagalNicka, nickuTvarka = {}, {}, {}
    local kelios = D.nuo ~= D.iki
    for _, e in ipairs(D.irasai) do
        if not pagalNicka[e.nickas] then pagalNicka[e.nickas] = 0 nickuTvarka[#nickuTvarka + 1] = e.nickas end
        pagalNicka[e.nickas] = pagalNicka[e.nickas] + 1
        if (nickF == "" or e.nickas:lower():find(nickF, 1, true))
                and (paieska == "" or e.tekstas:lower():find(paieska, 1, true)) then
            rodomi[#rodomi + 1] = e
        end
    end
    T(string.format("%s%s", D.nuo, kelios and (" - " .. D.iki) or ""))
    imgui.SameLine()
    TPilkas(string.format("Žinučių: %d   Puslapių: %d   Gauta: %s%s", #D.irasai, D.puslapiu or 0, tostring(D.gauta),
        D.pabaiga and ("   (" .. D.pabaiga .. ")") or ""))
    if D.atsitiktiniai then T("Dev režimas: rodomi atsitiktiniai duomenys.", SPALVA_GELTONA) end
    if D.sustabdyta then T("Sustabdyta – dalis dienų ar puslapių neperskaityta.", SPALVA_GELTONA) end
    if D.dienos and #D.dienos > 1 then
        local t = {}
        for _, x in ipairs(D.dienos) do t[#t + 1] = string.format("%s: %d (%d psl.)", x.data:sub(6), x.irasu, x.puslapiu) end
        imgui.PushTextWrapPos(0)
        TPilkas("Pagal dienas: " .. table.concat(t, "   "))
        imgui.PopTextWrapPos()
    end

    imgui.PushItemWidth(150)
    imgui.InputText("Nickas##rl_n", R.nickas, ffi.sizeof(R.nickas))
    imgui.SameLine()
    imgui.PushItemWidth(200)
    imgui.InputText("Ieškoti tekste##rl_p", R.paieska, ffi.sizeof(R.paieska))
    imgui.PopItemWidth()
    imgui.PopItemWidth()
    imgui.SameLine()
    imgui.Checkbox("Naujausi viršuje##rl_nv", R.naujiVirsuje)
    imgui.SameLine()
    if imgui.SmallButton("Kopijuoti viską##rl_kv") then
        local t = {}
        for _, e in ipairs(rodomi) do t[#t + 1] = rlogas.eilute(e) end
        kopijavimas.kopijuoti(table.concat(t, "\n"), "rl_kv")
    end
    if imgui.IsItemHovered() then
        uzuomina(kopijavimas.raktas == "rl_kv" and localClock() - kopijavimas.t < 1.5 and "Nukopijuota!"
            or string.format("Kopijuoja rodomas žinutes (%d) nuo seniausios", #rodomi))
    end

    -- kas kiek rašė (paspaudus - filtras)
    table.sort(nickuTvarka, function(a, b) return pagalNicka[a] > pagalNicka[b] end)
    if imgui.CollapsingHeader(string.format("Kas kiek rašė (%d)##rl_kk", #nickuTvarka)) then
        for i, n in ipairs(nickuTvarka) do
            if i > 1 then imgui.SameLine() end
            if imgui.GetContentRegionAvail().x < 150 then imgui.NewLine() end
            if imgui.SmallButton(string.format("%s (%d)##rl_kn%d", n ~= "" and n or "(be nicko)", pagalNicka[n], i)) then
                irasyti(R.nickas, n)
            end
        end
        if nickF ~= "" then
            if imgui.SmallButton("Rodyti visus##rl_visi") then irasyti(R.nickas, "") end
        end
    end
    imgui.Separator()

    -- sąrašas (piešiamos tik matomos eilutės)
    imgui.BeginChild("##rl_sarasas", imgui.ImVec2(0, 0), false, imgui.WindowFlags.HorizontalScrollbar)
    local h = imgui.GetTextLineHeightWithSpacing()
    local n = #rodomi
    local x1 = imgui.CalcTextSize(kelios and "0000-00-00 00:00:00" or "00:00:00").x + 16
    local nickPlotis = 0
    for _, nk in ipairs(nickuTvarka) do nickPlotis = math.max(nickPlotis, imgui.CalcTextSize(nk).x) end
    local x2 = x1 + math.min(nickPlotis, 260) + 16
    local pirma = math.max(0, math.floor(imgui.GetScrollY() / h) - 1)
    local paskutine = math.min(n, pirma + math.ceil(imgui.GetWindowHeight() / h) + 2)
    if pirma > 0 then imgui.Dummy(imgui.ImVec2(1, pirma * h - imgui.GetStyle().ItemSpacing.y)) end
    for i = pirma + 1, paskutine do
        local e = R.naujiVirsuje[0] and rodomi[n - i + 1] or rodomi[i]
        local x0 = imgui.GetCursorPosX()
        if imgui.Selectable("##rl_e" .. i, false) then
            kopijavimas.kopijuoti(rlogas.eilute(e), "rl_e" .. i)
        end
        if imgui.IsItemHovered() then
            imgui.BeginTooltip()
            imgui.PushTextWrapPos(500)
            T(rlogas.eilute(e))
            imgui.PopTextWrapPos()
            if kopijavimas.raktas == "rl_e" .. i and localClock() - kopijavimas.t < 1.5 then T("Nukopijuota!", SPALVA_ZALIA) end
            imgui.EndTooltip()
        end
        imgui.SameLine(x0)
        TPilkas(kelios and (e.data .. " " .. e.laikas) or e.laikas)
        imgui.SameLine(x0 + x1)
        T(e.nickas, SPALVA_AKCENTAS)
        imgui.SameLine(x0 + x2)
        T(e.tekstas)
    end
    if paskutine < n then imgui.Dummy(imgui.ImVec2(1, (n - paskutine) * h)) end
    if n == 0 then TPilkas("Nieko nerasta.") end
    imgui.EndChild()
end

-- skiltys "Reklama" ir "Respawn"
local function autoSkiltis(A)
    local id = A.id
    if not A.ikelta then
        ffi.copy(A.tekstas, (nust[A.laukas] or ""):sub(1, 255))
        ffi.copy(A.atsakymas, (nust[id .. "Atsakymas"] or ""):sub(1, 255))
        A.ikelta = true
    end
    T(A.pavadinimas, nil, true)
    imgui.PushTextWrapPos(0)
    TPilkas(string.format("Kai kas nors į darbo raciją (/r) parašo „%s“, scriptas parašo nustatytą komandą. Po to įsijungia "
        .. "cooldown: jei per jį vėl prašo, į /r parašoma, kad per greit (ne dažniau nei kas %d s). "
        .. "Veikia ir tada, kai meniu uždarytas.", A.zodis, automatai.ATSAKYMO_PAUZE))
    imgui.PopTextWrapPos()
    imgui.Separator()

    zymimasis(id, "Įjungta", "reaguoti į „" .. A.zodis .. "“ racijoje")
    imgui.Spacing()

    T(A.lauko)
    imgui.PushItemWidth(-1)
    if imgui.InputText("##au_t" .. id, A.tekstas, 256) then
        nust[A.laukas] = ffi.string(A.tekstas)
        nustatymaiPakeisti = true
    end
    imgui.PopItemWidth()
    local k = automatai.komanda(A)
    if not k then
        T(A.tuscia, SPALVA_GELTONA)
    else
        local ilgis = #saugusLtu(k)
        TPilkas("Bus išsiųsta: " .. k)
        imgui.SameLine()
        T(string.format("(%d / 128)", ilgis), ilgis > 128 and SPALVA_RAUDONA or nil)
        if ilgis > 128 then imgui.SameLine() T("– per ilga, chatas tiek nepriims.", SPALVA_RAUDONA) end
    end
    imgui.Spacing()

    slankiklisInt(id .. "Cd", "Cooldown", 1, 15, "%d min")
    imgui.Spacing()

    if id == "reklama" then
        imgui.Separator()
        zymimasis("reklamaAuto", "Auto skelbimas", "pačiam rašyti reklamą į /d kas nustatytą laiką")
        slankiklisInt("reklamaAutoMin", "Kas kiek", 1, 60, "%d min")
        if nust.reklamaAuto then
            if not k then
                T("Žinutė nenustatyta – auto skelbimas nesiųs.", SPALVA_GELTONA)
            else
                local liko2 = automatai.liko2()
                T(liko2 > 0 and ("Kitas auto skelbimas po " .. automatai.laikas(liko2)) or "Auto skelbimas bus išsiųstas dabar.", SPALVA_ZALIA)
            end
            imgui.PushTextWrapPos(0)
            TPilkas("Laikas skaičiuojamas nuo paskutinės reklamos (ir tos, kurios paprašė racijoje), kad nesidubliuotų. "
                .. "Veikia ir uždarius meniu; kol scriptas renka duomenis per langus – palaukia.")
            imgui.PopTextWrapPos()
        end
        imgui.Spacing()
    end

    zymimasis(id .. "Atsakyti", "Per cooldown atsakyti į /r", "kad per greit prašo")
    if nust[id .. "Atsakyti"] then
        imgui.PushItemWidth(-1)
        if imgui.InputText("##au_a" .. id, A.atsakymas, 256) then
            nust[id .. "Atsakymas"] = ffi.string(A.atsakymas)
            nustatymaiPakeisti = true
        end
        imgui.PopItemWidth()
        TPilkas("{liko} – kiek liko iki kito karto, {nickas} – kas paprašė. Tuščia – numatyta žinutė:")
        TPilkas("„" .. NUMATYTI_NUSTATYMAI[id .. "Atsakymas"] .. "“")
    end
    imgui.Separator()

    -- būsena
    local liko = automatai.liko(A)
    local paskutine = nust[id .. "Paskutine"] or 0
    if paskutine > 0 then
        T(string.format("Paskutinį kartą: %s (%s)", os.date("%Y-%m-%d %H:%M:%S", paskutine), tostring(nust[id .. "Kas"] or "?")))
    else
        TPilkas("Dar nesiųsta.")
    end
    if liko > 0 then
        T("Cooldown: liko " .. automatai.laikas(liko), SPALVA_GELTONA)
        imgui.SameLine()
        if imgui.SmallButton("Nunulinti##au_nul" .. id) then
            nust[id .. "Paskutine"] = 0
            nustatymaiPakeisti = true
        end
    else
        T("Galima siųsti.", SPALVA_ZALIA)
    end
    if spalvotasMygtukas("Siųsti dabar##au_dabar" .. id, MYGTUKAS_ZALIAS) then
        if liko > 0 then
            paklausti(string.format("Cooldown dar nesibaigė (liko %s). Vis tiek siųsti %s?", automatai.laikas(liko), A.kilm),
                function() automatai.siusti(A, nil) end)
        else
            automatai.siusti(A, nil)
        end
    end
    if nust.dev then
        imgui.SameLine()
        if imgui.SmallButton("Testas: kažkas parašė „" .. A.zodis .. "“ (Dev)##au_test" .. id) then
            automatai.chatas("{E8E1B0}[racija]{EBC1F0} Vardas_Pavarde: (\132Testas\147): " .. A.zodis)
        end
    end
    imgui.Separator()

    T("Kas prašė (šią sesiją):")
    if #A.zurnalas == 0 then TPilkas("Dar niekas.") end
    for _, z in ipairs(A.zurnalas) do
        TPilkas(z.laikas) imgui.SameLine()
        T(z.nickas, SPALVA_AKCENTAS) imgui.SameLine()
        T("– " .. z.veiksmas)
    end
end

TURINYS.reklama = function() autoSkiltis(automatai[1]) end
TURINYS.respawn = function() autoSkiltis(automatai[2]) end

-- skiltis "Dienos misijos"
function misijos.atidarytiNarsykleje(url)
    if not tostring(url):match("^https?://") then return end
    local ok = pcall(function()
        pcall(ffi.cdef, "void* ShellExecuteA(void*, const char*, const char*, const char*, const char*, int);")
        ffi.load("shell32").ShellExecuteA(nil, "open", url, nil, nil, 1)
    end)
    if not ok then kopijavimas.kopijuoti(url, "ms_url") end
end

-- nuotraukos meniu viduje: parsiunčiamos į config\prekeiviai\nuotraukos ir rodomos atskirame lange
local vaizdai = {
    APLANKAS = DUOMENU_APLANKAS .. "\\nuotraukos",
    MAX_TEKSTURU = 6,          -- tiek laikom atmintyje (kiekviena ekrano nuotrauka ~ 8 MB)
    sarasas = {},              -- [url] = { busena = "siunciama"/"yra"/"klaida", kelias, tex, plotis, aukstis, klaida, naudota }
    perziura = nil,            -- { nuotraukos = {url...}, i, pavadinimas }
    atidaryta = new.bool(false),
}

-- PNG / JPEG / BMP / GIF dydis iš failo antraštės (be jokių bibliotekų)
function vaizdai.dydis(kelias)
    local f = io.open(kelias, "rb")
    if not f then return nil end
    local t = f:read(65536) or ""
    f:close()
    local function be(i, n) local v = 0 for k = 0, n - 1 do v = v * 256 + (t:byte(i + k) or 0) end return v end
    local function le(i, n) local v = 0 for k = n - 1, 0, -1 do v = v * 256 + (t:byte(i + k) or 0) end return v end
    if t:sub(1, 8) == "\137PNG\r\n\26\n" then return be(17, 4), be(21, 4), "png" end
    if t:sub(1, 3) == "GIF" then return le(7, 2), le(9, 2), "gif" end
    if t:sub(1, 2) == "BM" then return le(19, 4), math.abs(le(23, 4)), "bmp" end
    if t:sub(1, 2) == "\255\216" then
        local i = 3
        while i < #t do
            if t:byte(i) ~= 255 then i = i + 1 else
                local zym = t:byte(i + 1)
                if zym and zym >= 0xC0 and zym <= 0xCF and zym ~= 0xC4 and zym ~= 0xC8 and zym ~= 0xCC then
                    return be(i + 7, 2), be(i + 5, 2), "jpg"
                end
                i = i + 2 + be(i + 2, 2)
            end
        end
        return nil
    end
    if t:find("<html", 1, true) or t:find("<!DOCTYPE", 1, true) then return nil, nil, "html" end
    return nil
end

local function vaizdoFailas(url)
    local vardas = url:match("([%w%-_%.]+)$") or "nuotrauka"
    vardas = vardas:gsub("[^%w%-_%.]", "_")
    if not vardas:lower():match("%.png$") and not vardas:lower():match("%.jpe?g$") and not vardas:lower():match("%.gif$")
            and not vardas:lower():match("%.bmp$") then
        vardas = vardas .. ".img"
    end
    -- skirtingi adresai su tuo pačiu failo vardu nesusipainioja: pridedam trumpą kontrolinę sumą
    local suma = 0
    for k = 1, #url do suma = (suma * 31 + url:byte(k)) % 1000000007 end
    return vaizdai.APLANKAS .. "\\" .. string.format("%x", suma) .. "_" .. vardas
end

-- grąžina įrašą (pradeda siųsti, jei dar nesiųsta)
function vaizdai.gauti(url)
    local v = vaizdai.sarasas[url]
    if v then return v end
    v = { busena = "siunciama", kelias = vaizdoFailas(url) }
    vaizdai.sarasas[url] = v
    if doesFileExist(v.kelias) then
        v.busena = "yra"
        return v
    end
    lua_thread.create(function()
        local pavyko = atnaujinimai.parsisiusti(url, v.kelias, true)
        if not pavyko then
            v.busena, v.klaida = "klaida", "nepavyko parsiųsti"
            return
        end
        local w, h, tipas = vaizdai.dydis(v.kelias)
        if not w then
            os.remove(v.kelias)
            v.busena, v.klaida = "klaida", tipas == "html" and "vietoj nuotraukos gautas puslapis (gal nuotrauka ištrinta?)"
                or "nežinomas failo formatas"
            return
        end
        v.busena = "yra"
    end)
    return v
end

local function vaizdasAtlaisvinti(v)
    if v.tex then pcall(imgui.ReleaseTexture, v.tex) end
    v.tex = nil
end

-- tekstūra (kuriama piešimo metu); laikom ne daugiau MAX_TEKSTURU
function vaizdai.tekstura(v)
    if v.busena ~= "yra" then return nil end
    v.naudota = localClock()
    if v.tex then return v.tex end
    if not v.plotis then v.plotis, v.aukstis = vaizdai.dydis(v.kelias) end
    if not v.plotis then v.busena, v.klaida = "klaida", "netinkamas failas" return nil end
    local pavyko, tex = pcall(imgui.CreateTextureFromFile, v.kelias)
    if not pavyko or not tex then
        v.busena, v.klaida = "klaida", "nepavyko atidaryti nuotraukos (formatas?)"
        return nil
    end
    v.tex = tex
    -- per daug atmintyje - atlaisvinam seniausiai rodytą
    local su = {}
    for _, x in pairs(vaizdai.sarasas) do if x.tex then su[#su + 1] = x end end
    if #su > vaizdai.MAX_TEKSTURU then
        table.sort(su, function(a, b) return (a.naudota or 0) < (b.naudota or 0) end)
        for k = 1, #su - vaizdai.MAX_TEKSTURU do vaizdasAtlaisvinti(su[k]) end
    end
    return v.tex
end

function vaizdai.atidaryti(nuotraukos, i, pavadinimas)
    vaizdai.perziura = { nuotraukos = nuotraukos, i = i or 1, pavadinimas = pavadinimas }
    vaizdai.atidaryta[0] = true
    -- iškart pradedam siųsti visas tos anketos nuotraukas
    for _, u in ipairs(nuotraukos) do if u:match("^https?://") then vaizdai.gauti(u) end end
end

-- atskiras langas (piešiamas iš OnFrame po pagrindinio lango)
function vaizdai.piesti()
    local P = vaizdai.perziura
    if not P or not vaizdai.atidaryta[0] then
        if P then
            vaizdai.perziura = nil
            for _, x in pairs(vaizdai.sarasas) do vaizdasAtlaisvinti(x) end
        end
        return
    end
    local sx, sy = getScreenResolution()
    imgui.SetNextWindowSize(imgui.ImVec2(sx * 0.7, sy * 0.75), imgui.Cond.FirstUseEver)
    imgui.SetNextWindowPos(imgui.ImVec2(sx / 2, sy / 2), imgui.Cond.FirstUseEver, imgui.ImVec2(0.5, 0.5))
    if imgui.Begin("Nuotrauka##prkv_vaizdas", vaizdai.atidaryta, imgui.WindowFlags.NoCollapse) then
        local url = P.nuotraukos[P.i] or ""
        T(tostring(P.pavadinimas or "")) imgui.SameLine()
        TPilkas(string.format("%d / %d", P.i, #P.nuotraukos))
        imgui.SameLine()
        -- rodyklės klaviatūroje (jei mimgui versija jų neturi - tiesiog neveikia)
        local function rodykle(pav)
            local ok, r = pcall(function() return imgui.IsWindowFocused() and imgui.IsKeyPressed(imgui.GetKeyIndex(imgui.Key[pav])) end)
            return ok and r
        end
        if imgui.SmallButton("<##vz_atg") or rodykle("LeftArrow") then
            P.i = P.i > 1 and P.i - 1 or #P.nuotraukos
        end
        imgui.SameLine()
        if imgui.SmallButton(">##vz_pir") or rodykle("RightArrow") then
            P.i = P.i < #P.nuotraukos and P.i + 1 or 1
        end
        imgui.SameLine()
        if imgui.SmallButton("Atidaryti naršyklėje##vz_nar") then misijos.atidarytiNarsykleje(url) end
        imgui.SameLine()
        if imgui.SmallButton("Kopijuoti nuorodą##vz_kop") then kopijavimas.kopijuoti(url, "vz_kop") end
        kopijavimas.uzuomina("vz_kop")
        imgui.SameLine()
        if imgui.SmallButton("Uždaryti##vz_uzd") then vaizdai.atidaryta[0] = false end
        imgui.Separator()
        if not url:match("^https?://") then
            T("Šios nuotraukos adresas nežinomas (" .. url .. ") – anketa įkelta iš išsaugoto failo. Parsiųsk temą iš sarg.lt.", SPALVA_GELTONA)
        else
            local v = vaizdai.gauti(url)
            local tex = vaizdai.tekstura(v)
            if v.busena == "siunciama" then
                TPilkas("Siunčiama nuotrauka...")
            elseif v.busena == "klaida" then
                T("Nepavyko: " .. tostring(v.klaida), SPALVA_RAUDONA)
                if imgui.SmallButton("Bandyti dar kartą##vz_isn") then
                    os.remove(v.kelias)
                    vaizdai.sarasas[url] = nil
                end
            elseif tex then
                -- telpa į langą, proporcijos išlaikomos, ne didesnė nei originalas
                local vieta = imgui.GetContentRegionAvail()
                local mast = math.min(vieta.x / v.plotis, vieta.y / v.aukstis, 1)
                local w, h = v.plotis * mast, v.aukstis * mast
                imgui.SetCursorPosX(imgui.GetCursorPosX() + math.max(0, (vieta.x - w) / 2))
                imgui.Image(tex, imgui.ImVec2(w, h))
                if imgui.IsItemHovered() then
                    uzuomina(string.format("%d x %d, rodoma %d %%\n%s", v.plotis, v.aukstis, math.floor(mast * 100 + 0.5), url))
                end
            end
        end
    end
    imgui.End()
end

local TPILKAS_SPALVA = {}   -- žymė: pastabą rašyti pilkai (TPilkas)

TURINYS.misijos = function()
    local M = misijos
    if skaityti(M.nuo) == "" then
        local dabar = os.time()
        irasyti(M.nuo, os.date(DATOS_FORMATAS, dabar - ((tonumber(os.date("%w", dabar)) + 6) % 7) * 86400))
        irasyti(M.iki, os.date(DATOS_FORMATAS, dabar))
    end
    T("Dienos misijos", nil, true)
    imgui.PushTextWrapPos(0)
    TPilkas(string.format("Iš sarg.lt temos „Dienos misija“ paimamos anketos (nickas, misijos data, nuotraukos) ir tavo atsakymai "
        .. "„Patvirtinta“. Kiekvienai praėjusios dienos anketai scriptas pats paklausia serverio %s <nickas> <data> (veikia ir atsijungusiems) "
        .. "ir patikrina tos dienos misiją (įvykdyta – +%d %%). Paketai skaičiuojami skiltyje „Paketai“.",
        KOMANDOS.dstatistika:match("^(/%S+)"), M.MISIJA_PROC))
    imgui.PopTextWrapPos()
    imgui.Separator()

    -- šaltinis
    if M.siunciama then
        TPilkas(M.busena or "Siunčiama...")
    else
        if spalvotasMygtukas("Parsiųsti temą##ms_par", MYGTUKAS_ZALIAS) then M.parsiusti() end
        imgui.SameLine()
        if imgui.Button("Įkelti iš failo##ms_fail") then M.isFailu() end
        if imgui.IsItemHovered() then
            uzuomina("Jei sarg.lt nepasiekiamas: atsidaryk temos puslapį naršyklėje, Ctrl+S\n"
                .. "ir išsaugok kaip moonloader\\config\\prekeiviai\\misijos.html (kitą puslapį - misijos2.html ir t.t.)")
        end
        if nust.dev then
            imgui.SameLine()
            if imgui.SmallButton("Sugeneruoti (Dev)##ms_dev") then M.atsitiktiniai() end
        end
        imgui.SameLine()
        imgui.PushItemWidth(120)
        slankiklisInt("misijosPuslapiu", "paskutinių puslapių", 1, 20, "%d")
        imgui.PopItemWidth()
    end
    local D = M.duomenys
    if D then
        TPilkas(string.format("Anketų: %d   Gauta: %s   Šaltinis: %s", #(D.anketos or {}), tostring(D.gauta), tostring(D.saltinis)))
    end
    if M.busena and not M.siunciama then T(M.busena, SPALVA_GELTONA) end
    if nust.dev and M.derinimas and #M.derinimas > 0 and imgui.CollapsingHeader("Derinimas (ką scriptas gavo iš puslapio)##ms_der") then
        local eilutes = {}
        for _, d in ipairs(M.derinimas) do
            eilutes[#eilutes + 1] = string.format("== %s%s", tostring(d.saltinis), d.url and (" – " .. d.url) or "")
            if d.klaida then
                eilutes[#eilutes + 1] = "Klaida: " .. d.klaida
            else
                eilutes[#eilutes + 1] = string.format("Dydis: %d B   Pavadinimas: %s", d.dydis, d.pavadinimas)
                eilutes[#eilutes + 1] = string.format("<article>: %d   commentContent: %d   „Vardas_Pavard“: %d (JSON: %d)   citatų: %d   UTF-8 „ė“: %s",
                    d.straipsniu, d.turinio, d.vardu, d.vardu2, d.citatu, d.utf8 and "taip" or "ne")
                eilutes[#eilutes + 1] = string.format("%s   kanoninis: %s%s%s", d.puslapis, d.kanoninis,
                    d.prisijungti and "   (yra „Prisijungti“)" or "", d.cloudflare and "   CLOUDFLARE PATIKRA!" or "")
                if d.info then
                    eilutes[#eilutes + 1] = string.format("Atpažinta: anketų %d, patvirtinimų %d", d.info.anketu, d.info.vertinimu)
                    for _, n in ipairs(d.info.neatpazinta or {}) do eilutes[#eilutes + 1] = "  Neatpažinta: " .. n end
                end
                eilutes[#eilutes + 1] = "Puslapio pradžia: " .. tostring(d.pradzia)
                if d.aplink then eilutes[#eilutes + 1] = "HTML prieš pirmą „Vardas_Pavard“: " .. d.aplink end
                if d.failas then eilutes[#eilutes + 1] = "Failas: " .. d.failas end
            end
        end
        imgui.PushTextWrapPos(0)
        for _, e in ipairs(eilutes) do
            if e:sub(1, 2) == "==" then T(e, SPALVA_AKCENTAS) else TPilkas(e) end
        end
        imgui.PopTextWrapPos()
        if imgui.SmallButton("Kopijuoti derinimą##ms_kd") then kopijavimas.kopijuoti(table.concat(eilutes, "\n"), "ms_kd") end
        kopijavimas.uzuomina("ms_kd")
        imgui.SameLine()
        TPilkas("Parsiųsti puslapiai lieka config\\prekeiviai\\misijos_derinimas_N.html – gali man juos atsiųsti.")
    end
    imgui.Separator()

    -- laikotarpis ir tikrinimas
    imgui.PushItemWidth(100)
    imgui.InputText("Nuo##ms_nuo", M.nuo, ffi.sizeof(M.nuo))
    imgui.SameLine()
    imgui.InputText("Iki##ms_iki", M.iki, ffi.sizeof(M.iki))
    imgui.PopItemWidth()
    local dabar = os.time()
    local savDiena = (tonumber(os.date("%w", dabar)) + 6) % 7
    local function nustatyti(a, b) irasyti(M.nuo, os.date(DATOS_FORMATAS, a)) irasyti(M.iki, os.date(DATOS_FORMATAS, b)) end
    imgui.SameLine()
    if imgui.SmallButton("Vakar##ms_v") then nustatyti(dabar - 86400, dabar - 86400) end
    imgui.SameLine()
    if imgui.SmallButton("Ši savaitė##ms_s") then nustatyti(dabar - savDiena * 86400, dabar) end
    imgui.SameLine()
    if imgui.SmallButton("Praėjusi savaitė##ms_p") then nustatyti(dabar - (savDiena + 7) * 86400, dabar - (savDiena + 1) * 86400) end
    imgui.SameLine()
    if imgui.SmallButton("7 d.##ms_7") then nustatyti(dabar - 6 * 86400, dabar) end

    local nuoT, ikiT = skaityti(M.nuo), skaityti(M.iki)
    local laik = M.laikotarpyje(nuoT, ikiT)
    local netikrinta = 0
    local siandien = os.date(DATOS_FORMATAS)
    local senu = 0
    for _, a in ipairs(laik) do
        if a.data < siandien then
            senu = senu + 1
            if M.nebaigta(M.rezultatai[a.raktas]) then netikrinta = netikrinta + 1 end
        end
    end
    -- tikrinama visada automatiškai: naujos praėjusių dienų anketos (po parsiuntimo, pakeitus laikotarpį ar po 23:59)
    -- iškart; nepavykusios (serveris neatsakė ir pan.) - dar iki 2 kartų, kas 5 min.
    if not uzimtas and not M.vyksta and not M.siunciama then
        local dabarT, reikia = os.time(), false
        for _, a in ipairs(laik) do
            if a.data < siandien then
                local r, b = M.rezultatai[a.raktas], M.bandyta[a.raktas]
                if (not r and not b) or (r and M.nebaigta(r) and (not b or (b.kartu < 3 and dabarT - b.laikas >= 300))) then
                    reikia = true
                    break
                end
            end
        end
        if reikia then
            local function pazymeti(raktas)
                local b = M.bandyta[raktas] or { kartu = 0 }
                b.kartu, b.laikas = b.kartu + 1, dabarT
                M.bandyta[raktas] = b
            end
            for _, a in ipairs(laik) do
                if a.data < siandien and M.nebaigta(M.rezultatai[a.raktas]) then pazymeti(a.raktas) end
            end
            M.tikrinti(nuoT, ikiT)
        end
    end
    if M.vyksta and uzimtas then
        if imgui.SmallButton("Stabdyti##ms_stop") then M.stabdyti = true end
        imgui.SameLine()
        TPilkas(string.format("Tikrinama... %d / %d", M.vyksta.dabar, M.vyksta.viso))
    else
        TPilkas(string.format("Patikrinta %d / %d anketų%s", senu - netikrinta, senu,
            senu < #laik and string.format("   (šiandienos %d – bus patikrintos po 23:59)", #laik - senu) or ""))
    end
    if M.klaida then
        imgui.PushTextWrapPos(0)
        T(M.klaida, SPALVA_RAUDONA)
        imgui.PopTextWrapPos()
    end
    imgui.Separator()

    if #laik == 0 then
        TPilkas(D and "Šiame laikotarpyje anketų nėra." or "Anketų dar nėra. Spausk „Parsiųsti temą“.")
        return
    end

    -- filtras
    imgui.Checkbox("Tik su pastabomis / nepatvirtintos##ms_tp", M.tikPastabos)

    -- eilutės
    local eil, suv, suvTvarka = {}, {}, {}
    for _, a in ipairs(laik) do
        local siandienos = a.data >= siandien
        local r = not siandienos and M.rezultatai[a.raktas] or nil
        -- pastabos: { trumpas tekstas langelyje, visas tekstas užuominoje, spalva }
        local x = { a = a, r = r, pastabos = {}, siandienos = siandienos }
        local function pastaba(trumpas, ilgas, spalva) x.pastabos[#x.pastabos + 1] = { trumpas, ilgas or trumpas, spalva or SPALVA_GELTONA } end
        if a.data > siandien then pastaba("data ateityje", "Anketoje data ateityje: „" .. tostring(a.dataTekstas) .. "“", SPALVA_RAUDONA)
        elseif siandienos then pastaba("šiandien – po 23:59", "Šiandienos statistiką serveris įkelia tik po 23:59 – tikrink rytoj.", TPILKAS_SPALVA) end
        if a.kartu and a.kartu > 1 then pastaba("pateikta " .. a.kartu .. " k.", "Ta pati data pateikta " .. a.kartu .. " kartus") end
        if #(a.nuotraukos or {}) == 0 and not a.rankinis then pastaba("be nuotraukų", "Anketoje nerasta nuotraukų nuorodų") end
        if r and r.klaida then
            local trumpas = r.klaida:match("^serveris chate: „(.*)“$")
            trumpas = trumpas and ("serveris: " .. (#trumpas > 34 and (trumpas:sub(1, 32) .. "…") or trumpas))
                or (r.klaida:find("neatsakė", 1, true) and "serveris neatsakė") or "klaida"
            pastaba(trumpas, r.klaida, SPALVA_RAUDONA)
        end
        if a.vertinimas and a.vertinimas.busena == "atmesta" then pastaba("atmesta forume", nil, SPALVA_RAUDONA) end
        local sd = M.savaitesDiena(a.data)
        -- paketai skaičiuojami Paketų skiltyje, čia - tik dienos misija (+1 %)
        if r and not r.klaida then
            x.misOk, x.misTekstas = M.DIENOS[sd][2](r)
            x.proc = x.misOk == true and M.MISIJA_PROC or 0
        end
        -- suvestinė
        local k = a.nickas:lower()
        local s = suv[k]
        if not s then s = { nickas = a.nickas, anketu = 0, proc = 0, ivykdyta = 0, neivykdyta = 0, tikrinti = 0 } suv[k] = s suvTvarka[#suvTvarka + 1] = s end
        s.anketu = s.anketu + 1
        if x.proc then
            s.proc = s.proc + x.proc
            if x.misOk == true then s.ivykdyta = s.ivykdyta + 1 elseif x.misOk == false then s.neivykdyta = s.neivykdyta + 1 else s.tikrinti = s.tikrinti + 1 end
        end
        local rodyti = not M.tikPastabos[0] or (#x.pastabos > 0 and not siandienos)
            or not (a.vertinimas and a.vertinimas.busena == "patvirtinta")
        if rodyti then eil[#eil + 1] = x end
    end
    table.sort(eil, function(p, q)
        if p.a.data ~= q.a.data then return p.a.data > q.a.data end
        return p.a.nickas:lower() < q.a.nickas:lower()
    end)

    -- suvestinė pagal darbuotoją
    table.sort(suvTvarka, function(p, q) if p.proc ~= q.proc then return p.proc > q.proc end return p.nickas:lower() < q.nickas:lower() end)
    if imgui.CollapsingHeader(string.format("Suvestinė pagal darbuotoją (%d)##ms_suv", #suvTvarka)) then
        lentelesStulpeliai(5, "##ms_suvst", true)
        TPilkas("Nickas") imgui.NextColumn() TPilkas("Anketų") imgui.NextColumn()
        TPilkas("Dienos misijos: įvykdyta / ne / tikrinti") imgui.NextColumn() TPilkas("% už misijas") imgui.NextColumn() imgui.NextColumn()
        imgui.Separator()
        for _, s in ipairs(suvTvarka) do
            T(s.nickas, SPALVA_AKCENTAS) imgui.NextColumn()
            T(tostring(s.anketu)) imgui.NextColumn()
            T(string.format("%d / %d / %d", s.ivykdyta, s.neivykdyta, s.tikrinti)) imgui.NextColumn()
            T(tostring(s.proc), s.proc > 0 and SPALVA_ZALIA or nil) imgui.NextColumn()
            imgui.NextColumn()
        end
        stulpeliuPabaiga()
        if imgui.SmallButton("Kopijuoti suvestinę##ms_ks") then
            local t = { string.format("Dienos misijos %s - %s", nuoT, ikiT) }
            for _, s in ipairs(suvTvarka) do
                t[#t + 1] = string.format("%s - %d %% (dienos misijų įvykdyta %d iš %d anketų)", s.nickas, s.proc, s.ivykdyta, s.anketu)
            end
            kopijavimas.kopijuoti(table.concat(t, "\n"), "ms_ks")
        end
        kopijavimas.uzuomina("ms_ks")
        imgui.Separator()
    end

    -- lentelė
    imgui.BeginChild("##ms_lent", imgui.ImVec2(0, 0), false)
    lentelesStulpeliai(7, "##ms_st", true)
    do
        local plotis = imgui.GetWindowContentRegionWidth and imgui.GetWindowContentRegionWidth() or imgui.GetWindowWidth()
        -- pločiai pagal tekstą (kad nepriklausytų nuo šrifto dydžio): skaičių stulpeliai siauri
        local function w(t) return math.floor(imgui.CalcTextSize(t).x) + 18 end
        local ploc = { w("12-08 Ant"), w("Vardas_Pavardenis_X"), w("Dienos misija"), w("%"), w("Patvirtinta") }
        -- pastabų stulpelis - pagal ilgiausią pastabą (bet ne platesnis nei 40 % lango), likusi vieta - nuotraukoms
        local pastW = w("Pastabos")
        for _, x in ipairs(eil) do
            for _, pst in ipairs(x.pastabos) do pastW = math.max(pastW, w(pst[1])) end
        end
        ploc[6] = math.min(pastW, math.floor(plotis * 0.4))
        for k, pw in ipairs(ploc) do imgui.SetColumnWidth(k - 1, pw) end
    end
    TPilkas("Data") imgui.NextColumn()
    TPilkas("Nickas") imgui.NextColumn()
    TPilkas("Dienos misija") imgui.NextColumn()
    TPilkas("%") imgui.NextColumn()
    TPilkas("Forume") imgui.NextColumn()
    TPilkas("Pastabos") imgui.NextColumn()
    TPilkas("Nuotraukos") imgui.NextColumn()
    imgui.Separator()
    for i, x in ipairs(eil) do
        local a, r = x.a, x.r
        local sd = M.savaitesDiena(a.data)
        T(a.data:sub(6)) imgui.SameLine() TPilkas(M.SAVAITE[sd]:sub(1, 3))
        if imgui.IsItemHovered() then uzuomina(M.SAVAITE[sd] .. ": " .. M.DIENOS[sd][1] .. "\nAnketoje: „" .. tostring(a.dataTekstas) .. "“") end
        imgui.NextColumn()
        T(a.nickas, SPALVA_AKCENTAS)
        if a.autorius and a.autorius:lower() ~= a.nickas:lower() and imgui.IsItemHovered() then uzuomina("Forume parašė: " .. a.autorius) end
        imgui.NextColumn()
        if r and not r.klaida then
            if x.misOk == true then T("Įvykdyta", SPALVA_ZALIA)
            elseif x.misOk == false then T("Neįvykdyta", SPALVA_RAUDONA)
            else T("Tikrinti", SPALVA_GELTONA) end
            if imgui.IsItemHovered() then
                uzuomina(M.DIENOS[sd][1] .. "\n" .. tostring(x.misTekstas)
                    .. (x.misOk == nil and "\n(+1 % pridedamas tik kai įvykdyta automatiškai patikrinama)" or ""))
            end
            imgui.NextColumn()
            T(tostring(x.proc), x.proc > 0 and SPALVA_ZALIA or nil)
        else
            if x.siandienos then
                TPilkas("po 23:59")
            elseif r and r.klaida then
                local b = M.bandyta[a.raktas]
                TPilkas((b and b.kartu >= 3) and "nepavyko" or "bus bandoma")
                if imgui.IsItemHovered() then
                    uzuomina((b and b.kartu >= 3) and "Nepavyko 3 kartus – patikrink nicką anketoje (užvedus pelę ant pastabų – serverio atsakymas)"
                        or "Nepavyko – automatiškai bus bandoma dar kartą po kelių minučių")
                end
            else
                TPilkas("laukia")
            end
            imgui.NextColumn()
            TPilkas("–")
        end
        imgui.NextColumn()
        local v = a.vertinimas
        if v then
            T(v.busena == "patvirtinta" and "Patvirtinta" or "Atmesta", v.busena == "patvirtinta" and SPALVA_ZALIA or SPALVA_RAUDONA)
            if imgui.IsItemHovered() then uzuomina(string.format("%s, %s:\n%s", tostring(v.kas), tostring(v.kada):gsub("T", " "):gsub("Z", ""), tostring(v.tekstas))) end
        else
            TPilkas(a.rankinis and "ranka" or "laukia")
            if imgui.IsItemHovered() then
                uzuomina(a.rankinis and "Pridėta rankiniu būdu – forume šios anketos nėra"
                    or "Forume dar niekas neatsakė „Patvirtinta“ ar „Atmesta“, cituodamas šią anketą")
            end
        end
        imgui.NextColumn()
        if #x.pastabos > 0 then
            -- kiekviena pastaba atskiroje eilutėje, ilgos - laužomos pagal stulpelio plotį
            imgui.PushTextWrapPos(imgui.GetColumnOffset() + imgui.GetColumnWidth() - 8)
            imgui.BeginGroup()
            for _, p in ipairs(x.pastabos) do
                if p[3] == TPILKAS_SPALVA then TPilkas(p[1]) else T(p[1], p[3]) end
            end
            imgui.EndGroup()
            imgui.PopTextWrapPos()
            if imgui.IsItemHovered() then
                imgui.BeginTooltip()
                imgui.PushTextWrapPos(600)
                for _, p in ipairs(x.pastabos) do T("• " .. p[2]) end
                if r and r.komanda then TPilkas("Siųsta: " .. r.komanda) end
                if r and r.langas then TPilkas("Langas: " .. r.langas) end
                imgui.PopTextWrapPos()
                imgui.EndTooltip()
            end
        else
            TPilkas("")
        end
        imgui.NextColumn()
        for j, u in ipairs(a.nuotraukos or {}) do
            if j > 1 then imgui.SameLine() end
            if u:match("^https?://") then
                if imgui.SmallButton(j .. "##ms_n" .. i .. "_" .. j) then
                    vaizdai.atidaryti(a.nuotraukos, j, a.nickas .. " – " .. a.data)
                end
                if imgui.IsItemHovered() then
                    uzuomina(u .. "\nKairys – peržiūrėti meniu, dešinys – kopijuoti nuorodą, vidurinis – atidaryti naršyklėje")
                end
                if imgui.IsItemClicked(1) then kopijavimas.kopijuoti(u, "ms_n" .. i .. "_" .. j) end
                if imgui.IsItemClicked(2) then misijos.atidarytiNarsykleje(u) end
            else
                TPilkas(j .. "?")
                if imgui.IsItemHovered() then uzuomina(u .. "\n(adresas nežinomas - įkelta iš išsaugoto failo)") end
            end
        end
        imgui.NextColumn()
    end
    stulpeliuPabaiga()
    if #eil == 0 then TPilkas("Nieko nerasta.") end
    imgui.EndChild()
end

-- skiltis "Paketai"
TURINYS.paketai = function()
    local K = paketai
    if skaityti(K.nuo) == "" then
        local dabar = os.time()
        irasyti(K.nuo, os.date(DATOS_FORMATAS, dabar - ((tonumber(os.date("%w", dabar)) + 6) % 7) * 86400))
        irasyti(K.iki, os.date(DATOS_FORMATAS, dabar))
    end
    T("Paketai", nil, true)
    imgui.PushTextWrapPos(0)
    TPilkas(string.format("Visų darbuotojų atvežti paketai (nesvarbu, ar pildė dienos misijos anketą). Kiekvienai praėjusiai dienai "
        .. "%s <data>, tada kiekvienam tą dieną žaidusiam %s <nickas> <data>. Kas %d paketai – 1 %%, daugiausia %d %% per dieną. "
        .. "Tikrinama automatiškai, fone; šiandiena – po 23:59. Paspaudus nicką – kiekviena diena.",
        KOMANDOS.visidarbuotojai:match("^(/%S+)"), KOMANDOS.dstatistika:match("^(/%S+)"), misijos.PAKETAI, misijos.MAX_PROC))
    imgui.PopTextWrapPos()
    imgui.Separator()

    imgui.PushItemWidth(100)
    imgui.InputText("Nuo##pk_nuo", K.nuo, ffi.sizeof(K.nuo))
    imgui.SameLine()
    imgui.InputText("Iki##pk_iki", K.iki, ffi.sizeof(K.iki))
    imgui.PopItemWidth()
    local dabar = os.time()
    local savDiena = (tonumber(os.date("%w", dabar)) + 6) % 7
    local function nustatyti(a, b) irasyti(K.nuo, os.date(DATOS_FORMATAS, a)) irasyti(K.iki, os.date(DATOS_FORMATAS, b)) end
    imgui.SameLine()
    if imgui.SmallButton("Vakar##pk_v") then nustatyti(dabar - 86400, dabar - 86400) end
    imgui.SameLine()
    if imgui.SmallButton("Ši savaitė##pk_s") then nustatyti(dabar - savDiena * 86400, dabar) end
    imgui.SameLine()
    if imgui.SmallButton("Praėjusi savaitė##pk_p") then nustatyti(dabar - (savDiena + 7) * 86400, dabar - (savDiena + 1) * 86400) end
    imgui.SameLine()
    if imgui.SmallButton("7 d.##pk_7") then nustatyti(dabar - 6 * 86400, dabar) end

    local nuoT, ikiT = skaityti(K.nuo), skaityti(K.iki)
    local dienos = misijos.dienos(nuoT, ikiT)

    -- automatinis tikrinimas (kaip dienos misijose): nauji - iškart, nepavykę - dar iki 2 kartų kas 5 min
    if not uzimtas and not K.vyksta and #dienos > 0 then
        local trDienos, trZmones = K.trukstami(nuoT, ikiT)
        local dabarT, reikia = os.time(), false
        local function galima(raktas)
            local b = K.bandyta[raktas]
            return not b or (b.kartu < 3 and dabarT - b.laikas >= 300)
        end
        for _, d in ipairs(trDienos) do if galima("d:" .. d) then reikia = true break end end
        if not reikia then
            for _, z in ipairs(trZmones) do
                local r = K.rezultatai[z.raktas]
                if (not r and not K.bandyta[z.raktas]) or (r and galima(z.raktas)) then reikia = true break end
            end
        end
        if reikia then
            local function pazymeti(raktas)
                local b = K.bandyta[raktas] or { kartu = 0 }
                b.kartu, b.laikas = b.kartu + 1, dabarT
                K.bandyta[raktas] = b
            end
            for _, d in ipairs(trDienos) do pazymeti("d:" .. d) end
            for _, z in ipairs(trZmones) do pazymeti(z.raktas) end
            K.tikrinti(nuoT, ikiT)
        end
    end

    local lent = K.lentele(nuoT, ikiT)
    local netikrinta, viso, visoPak, visoProc = 0, 0, 0, 0
    for _, x in ipairs(lent) do
        netikrinta, viso = netikrinta + x.netikrinta, viso + #x.dienos
        visoPak, visoProc = visoPak + x.paketai, visoProc + x.proc
    end
    local beSarasu = 0
    for _, d in ipairs(dienos) do if not misijos.darbuotojai[d] then beSarasu = beSarasu + 1 end end
    if K.vyksta and uzimtas then
        if imgui.SmallButton("Stabdyti##pk_stop") then K.stabdyti = true end
        imgui.SameLine()
        TPilkas(string.format("Tikrinama... %d / %d", K.vyksta.dabar, K.vyksta.viso))
    else
        TPilkas(string.format("Patikrinta %d / %d%s%s", viso - netikrinta, viso,
            beSarasu > 0 and string.format("   (%d d. be darbuotojų sąrašo)", beSarasu) or "",
            ikiT >= os.date(DATOS_FORMATAS) and "   (šiandiena – po 23:59)" or ""))
    end
    if K.klaida then
        imgui.PushTextWrapPos(0)
        T(K.klaida, SPALVA_RAUDONA)
        imgui.PopTextWrapPos()
    end
    imgui.Separator()
    if #lent == 0 then
        TPilkas(#dienos == 0 and "Pasirink laikotarpį (praėjusias dienas)." or "Duomenų dar nėra – renkama...")
        return
    end

    T(string.format("Iš viso: %d paketų, %d %%", visoPak, visoProc), SPALVA_ZALIA)
    imgui.SameLine()
    if imgui.SmallButton("Kopijuoti##pk_kop") then
        local t = { string.format("Paketai %s - %s", nuoT, ikiT) }
        for _, x in ipairs(lent) do t[#t + 1] = string.format("%s - %d %% (%d paketų)", x.nickas, x.proc, x.paketai) end
        kopijavimas.kopijuoti(table.concat(t, "\n"), "pk_kop")
    end
    kopijavimas.uzuomina("pk_kop")

    -- lentelė
    imgui.BeginChild("##pk_lent", imgui.ImVec2(0, 0), false)
    lentelesStulpeliai(4, "##pk_st", true)
    local function w(t) return math.floor(imgui.CalcTextSize(t).x) + 24 end
    imgui.SetColumnWidth(0, w("Vardas_Pavardenis_XXX"))
    imgui.SetColumnWidth(1, w("Paketų"))
    imgui.SetColumnWidth(2, w("100 %"))
    TPilkas("Nickas") imgui.NextColumn()
    TPilkas("Paketų") imgui.NextColumn()
    TPilkas("%") imgui.NextColumn()
    TPilkas("Dienos") imgui.NextColumn()
    imgui.Separator()
    for i, x in ipairs(lent) do
        local isskl = K.isskleista[x.nickas]
        if imgui.Selectable((isskl and "- " or "+ ") .. x.nickas .. "##pk_n" .. i, false) then K.isskleista[x.nickas] = not isskl or nil end
        imgui.NextColumn()
        if x.paketai == 0 then TPilkas("0") else T(tostring(x.paketai)) end
        imgui.NextColumn()
        if x.proc == 0 then TPilkas("0") else T(tostring(x.proc), SPALVA_ZALIA) end
        imgui.NextColumn()
        TPilkas(string.format("su paketais: %d d.%s", x.dienu, x.netikrinta > 0 and string.format(", netikrinta: %d", x.netikrinta) or ""))
        imgui.NextColumn()
        if isskl then
            for _, d in ipairs(x.dienos) do
                TPilkas("    " .. d.data .. " " .. misijos.SAVAITE[misijos.savaitesDiena(d.data)]:sub(1, 3)) imgui.NextColumn()
                local r = d.r
                if r and not r.klaida then
                    TPilkas(tostring(r.paketai or 0)) imgui.NextColumn()
                    local p = misijos.procentai(r.paketai)
                    TPilkas(p > 0 and ("+" .. p) or "0") imgui.NextColumn()
                    TPilkas(r.nezaide and "tą dieną nežaidė" or "") imgui.NextColumn()
                else
                    TPilkas("–") imgui.NextColumn()
                    TPilkas("–") imgui.NextColumn()
                    if r and r.klaida then
                        local b = K.bandyta[x.nickas:lower() .. "|" .. d.data]
                        T((b and b.kartu >= 3) and "nepavyko" or "nepavyko, bus bandoma dar", SPALVA_RAUDONA)
                        if imgui.IsItemHovered() then uzuomina(r.klaida .. (r.komanda and ("\nSiųsta: " .. r.komanda) or "")) end
                    else
                        TPilkas("laukia")
                    end
                    imgui.NextColumn()
                end
            end
        end
    end
    stulpeliuPabaiga()
    imgui.EndChild()
end

TURINYS.apzvalga = function()
    local A = apzvalga
    if skaityti(A.nuo) == "" then
        -- numatyta: praėjusi pilna savaitė (Pr-Sk)
        local dabar = os.time()
        local savDiena = (tonumber(os.date("%w", dabar)) + 6) % 7
        irasyti(A.nuo, os.date(DATOS_FORMATAS, dabar - (savDiena + 7) * 86400))
        irasyti(A.iki, os.date(DATOS_FORMATAS, dabar - (savDiena + 1) * 86400))
    end
    T("Savaitės apžvalga", nil, true)
    imgui.PushTextWrapPos(0)
    TPilkas(string.format("Visa laikotarpio darbo suvestinė atskirame lange (tinka forumui; 1080p ekrane viskas telpa į vieną F8 nuotrauką, mažesniame – 2 puslapiai): %s <data> – iškvietimai, pardavimai, "
        .. "minutės su uniforma, darbo pelnas; %s <data> – kas parduota; %s – paketai; /dirbau – kada naujieji įsidarbino ir ar tikrai išėjo; "
        .. "nauji darbuotojai – lyginant su diena prieš laikotarpį. Renkama paspaudus „Analizuoti“, fone; šiandiena – po 23:59.",
        KOMANDOS.visidarbuotojai:match("^(/%S+)"), KOMANDOS.statistika:match("^(/%S+)"), KOMANDOS.dstatistika:match("^(/%S+)")))
    imgui.PopTextWrapPos()
    imgui.Separator()

    imgui.PushItemWidth(100)
    imgui.InputText("Nuo##apz_nuo", A.nuo, ffi.sizeof(A.nuo))
    imgui.SameLine()
    imgui.InputText("Iki##apz_iki", A.iki, ffi.sizeof(A.iki))
    imgui.PopItemWidth()
    local dabar = os.time()
    local savDiena = (tonumber(os.date("%w", dabar)) + 6) % 7
    local function nustatyti(a, b) irasyti(A.nuo, os.date(DATOS_FORMATAS, a)) irasyti(A.iki, os.date(DATOS_FORMATAS, b)) end
    imgui.SameLine()
    if imgui.SmallButton("Praėjusi savaitė##apz_p") then nustatyti(dabar - (savDiena + 7) * 86400, dabar - (savDiena + 1) * 86400) end
    imgui.SameLine()
    if imgui.SmallButton("Ši savaitė##apz_s") then nustatyti(dabar - savDiena * 86400, dabar) end
    imgui.SameLine()
    if imgui.SmallButton("7 d.##apz_7") then nustatyti(dabar - 7 * 86400, dabar - 86400) end

    local nuoT, ikiT = skaityti(A.nuo), skaityti(A.iki)
    local dienos = misijos.dienos(nuoT, ikiT)

    if A.vyksta and uzimtas then
        if imgui.SmallButton("Stabdyti##apz_stop") then A.stabdyti = true end
        imgui.SameLine()
        TPilkas(string.format("Renkama... %d / %d   %s", A.vyksta.dabar, A.vyksta.viso, A.vyksta.tekstas or ""))
    elseif #dienos == 0 then
        T("Pasirink laikotarpį (praėjusias dienas).", SPALVA_GELTONA)
    else
        local tr = A.kiekTruksta(nuoT, ikiT)
        if tr.viso > 0 then
            if spalvotasMygtukas("Analizuoti##apz_an", MYGTUKAS_ZALIAS) then A.rinkti(nuoT, ikiT) end
            imgui.SameLine()
        end
        if imgui.Button("Analizuoti iš naujo##apz_isn") then
            paklausti(string.format("Surinkti visus %s – %s duomenis iš naujo? Bus siunčiamos visos komandos dar kartą (gali užtrukti kelias minutes).",
                nuoT, ikiT), function() A.isNaujo(nuoT, ikiT) end)
        end
        if tr.viso == 0 then
            T(string.format("Visi duomenys surinkti (%d d.).", #dienos), SPALVA_ZALIA)
        else
            imgui.PushTextWrapPos(0)
            TPilkas("Dar trūksta: " .. table.concat(tr.dalys, ", ") .. ". Spausk „Analizuoti“ – renkama fone.")
            imgui.PopTextWrapPos()
        end
    end
    if A.klaida then
        imgui.PushTextWrapPos(0)
        T(A.klaida, SPALVA_RAUDONA)
        imgui.PopTextWrapPos()
    end
    imgui.Spacing()
    if spalvotasMygtukas((A.atidaryta[0] and "Apžvalga atidaryta (uždaryti)" or "Atidaryti apžvalgą") .. "##apz_atid",
            imgui.ImVec4(0.86, 0.42, 0.02, 1), imgui.ImVec2(-1, 38)) then
        A.atidaryta[0] = not A.atidaryta[0]
    end
    imgui.Spacing()
    if #dienos > 0 then
        local S = A.suvestine(nuoT, ikiT)
        local V = S.visi
        imgui.Separator()
        T(string.format("%s – %s:", nuoT, ikiT))
        TPilkas(string.format("Iškvietimai: %d   Pardavimai: %d   Su uniforma: %s   Paketai: %d   Procentai: %d %%",
            V.iskv, V.pard, A.trukme(V.uniforma), V.paketai, V.pliusai))
        TPilkas(string.format("Darbo pelnas: %s €   Nauji: %s   Išėjo: %s",
            formatuotiSuma(V.dp), S.nauji and tostring(#S.nauji) or "–", S.isejo and tostring(#S.isejo) or "–"))
        local top = S.zmones[1]
        if top and top.pliusai > 0 then
            T(string.format("Savaitės darbuotojas: %s (%d %%)", top.nickas, top.pliusai), SPALVA_AKCENTAS)
        end
        if imgui.SmallButton("Kopijuoti tekstu##apz_kop") then kopijavimas.kopijuoti(A.tekstu(S, nuoT, ikiT), "apz_kop") end
        kopijavimas.uzuomina("apz_kop")
    end
end

---------------------------------------------------------------- UI: SAVAITĖS APŽVALGOS LANGAS
-- Atskiras paprastas langas (forumui): plokščios spalvos, oranžinė – tik akcentams. Du puslapiai
-- (Suvestinė, Darbuotojai): jei ekranas platus (1080p) – šalia vienas kito, kitaip – po vieną; kiekvienas telpa į vieną ekrano nuotrauką (F8); langas prisitaiko
-- prie turinio aukščio. Piešiamas savo OnFrame, todėl gali būti atidarytas ir uždarius pagrindinį meniu.
apzvalga.SPALVOS = {
    fonas    = { 0.075, 0.070, 0.066, 1.00 },   -- visiškai nepermatomas (savininko noras)
    korta    = { 0.115, 0.105, 0.098, 1 },
    eilute   = { 0.140, 0.128, 0.118, 1 },
    linija   = { 0.30, 0.27, 0.25, 1 },
    oranzine = { 1.00, 0.58, 0.12, 1 },
    tekstas  = { 0.94, 0.92, 0.89, 1 },
    pilkas   = { 0.62, 0.59, 0.56, 1 },
    raudona  = { 0.95, 0.40, 0.35, 1 },
    zalia    = { 0.50, 0.82, 0.42, 1 },
}
apzvalga.sriftai = {}
apzvalga.PLOTIS = 880            -- turinio plotis (px), kai puslapiai rodomi po vieną
apzvalga.KAIRE, apzvalga.DESINE, apzvalga.TARPAS = 800, 900, 24   -- kai telpa (1080p): abu puslapiai šalia
apzvalga.EILUCIU_PUSLAPYJE = 26  -- darbuotojų lentelėje; daugiau – keli puslapiai
apzvalga.puslapis, apzvalga.darbPuslapis = 1, 1
apzvalga.PUSLAPIAI = { "Suvestinė", "Darbuotojai" }
apzvalga.TRUMPOS_DIENOS = { [0] = "Sk", "Pr", "An", "Tr", "Kt", "Pn", "Št" }

function apzvalga.v4(vardas, alfa)
    local v = apzvalga.SPALVOS[vardas]
    return imgui.ImVec4(v[1], v[2], v[3], alfa or v[4])
end
function apzvalga.c(vardas, alfa) return imgui.ColorConvertFloat4ToU32(apzvalga.v4(vardas, alfa)) end

-- laikas su uniforma - minutėmis (savininko noras), pvz. "6.914 min."
function apzvalga.trukme(min) return formatuotiSuma(math.floor(min or 0)) .. " min." end
-- lentelėse - tik skaičius minutėmis
function apzvalga.valmin(min) return formatuotiSuma(math.floor(min or 0)) end

local function V2(x, y) return imgui.ImVec2(x, y) end

-- tekstas į DrawList (su pasirinktu šriftu); grąžina plotį, aukštį
function apzvalga.rasyti(dl, x, y, tekstas, spalva, sriftas)
    if sriftas then imgui.PushFont(sriftas) end
    dl:AddText(V2(x, y), spalva, tekstas)
    local d = imgui.CalcTextSize(tekstas)
    if sriftas then imgui.PopFont() end
    return d.x, d.y
end
function apzvalga.matuoti(tekstas, sriftas)
    if sriftas then imgui.PushFont(sriftas) end
    local d = imgui.CalcTextSize(tekstas)
    if sriftas then imgui.PopFont() end
    return d.x, d.y
end

-- žodžių sąrašas -> eilutės, telpančios į plotį
function apzvalga.lauzyti(zodziai, skyriklis, plotisPx)
    local eil, dabar = {}, ""
    for i, z in ipairs(zodziai) do
        local naujas = dabar == "" and z or (dabar .. skyriklis .. z)
        if dabar ~= "" and apzvalga.matuoti(naujas) > plotisPx then
            eil[#eil + 1] = dabar .. skyriklis
            dabar = z
        else
            dabar = naujas
        end
        if i == #zodziai then eil[#eil + 1] = dabar end
    end
    return eil
end

-- skilties pavadinimas su plona linija; grąžina aukštį
function apzvalga.antraste(dl, x, y, w, tekstas)
    local C = apzvalga.c
    local tw = apzvalga.rasyti(dl, x, y, tekstas, C("tekstas"), titulinisSriftas)
    dl:AddLine(V2(x + tw + 10, y + 11), V2(x + w, y + 11), C("linija"), 1)
    return 30
end

-- paprasta lentelė. st = { { "Antraštė", lankstus = true, kaire = true } }, eil = { { langeliai..., spalvos = {}, pilka = bool,
-- zymos = { { tekstas, spalva } } (po 2-o stulpelio teksto) } }, suma = { langeliai } (storu šriftu). Grąžina aukštį.
function apzvalga.lentele(dl, x, y, w, st, eil, suma)
    local A, C = apzvalga, apzvalga.c
    local plociai, viso, lankstus = {}, 0, nil
    for si, s in ipairs(st) do
        local pl = A.matuoti(s[1])
        for _, e in ipairs(eil) do
            local ew = A.matuoti(tostring(e[si] or ""))
            if si == 2 and e.zymos then for _, z in ipairs(e.zymos) do ew = ew + 8 + A.matuoti(z[1]) end end
            pl = math.max(pl, ew)
        end
        if suma then pl = math.max(pl, A.matuoti(tostring(suma[si] or ""), titulinisSriftas)) end
        plociai[si] = pl
        viso = viso + pl
        if s.lankstus then lankstus = si end
    end
    -- tarpai tarp stulpelių: kiek telpa (6-18 px), likusi vieta - lanksčiam stulpeliui
    local tarpas = math.max(6, math.min(18, math.floor((w - 16 - viso) / #st)))
    viso = 0
    for si = 1, #st do
        plociai[si] = plociai[si] + tarpas
        if si ~= lankstus then viso = viso + plociai[si] end
    end
    if lankstus then plociai[lankstus] = math.max(plociai[lankstus], w - 16 - viso) end
    local eh = 23
    local auk = (#eil + 1 + (suma and 1 or 0)) * eh + 10
    dl:AddRectFilled(V2(x, y), V2(x + w, y + auk), C("korta"), 4)
    local function langeliai(ry, r, spalvos, sriftas)
        local lx = x + 8
        for si, s in ipairs(st) do
            local t = tostring(r[si] or "")
            local tw = A.matuoti(t, sriftas)
            local tx = s.kaire and lx + 6 or (lx + plociai[si] / 2 - tw / 2)
            A.rasyti(dl, tx, ry + 3, t, spalvos[si] or spalvos.visi, sriftas)
            if si == 2 and r.zymos then
                local zx = tx + tw + 8
                for _, z in ipairs(r.zymos) do
                    zx = zx + A.rasyti(dl, zx, ry + 3, z[1], C(z[2])) + 8
                end
            end
            lx = lx + plociai[si]
        end
    end
    local hy = y + 5
    local antr = {}
    for si, s in ipairs(st) do antr[si] = s[1] end
    langeliai(hy, antr, { visi = C("pilkas") })
    dl:AddLine(V2(x + 6, hy + eh), V2(x + w - 6, hy + eh), C("linija"), 1)
    for i, r in ipairs(eil) do
        local ry = hy + i * eh
        if i % 2 == 0 then dl:AddRectFilled(V2(x + 4, ry), V2(x + w - 4, ry + eh), C("eilute")) end
        local sp = r.spalvos or {}
        sp.visi = sp.visi or (r.pilka and C("pilkas") or C("tekstas"))
        langeliai(ry, r, sp)
    end
    if suma then
        local sy = hy + (#eil + 1) * eh
        dl:AddLine(V2(x + 6, sy), V2(x + w - 6, sy), C("oranzine", 0.6), 1)
        langeliai(sy, suma, { visi = C("oranzine") }, titulinisSriftas)
    end
    return auk
end

function apzvalga.piesti()
    local A = apzvalga
    if not A.atidaryta[0] then return end
    local nuoT, ikiT = skaityti(A.nuo), skaityti(A.iki)
    local laikas = localClock()
    local raktas = nuoT .. "|" .. ikiT
    if not A.cache or A.cache.raktas ~= raktas or laikas - A.cache.laikas > 0.5 then
        A.cache = { raktas = raktas, laikas = laikas, S = A.suvestine(nuoT, ikiT), tr = A.kiekTruksta(nuoT, ikiT) }
    end
    local sx, sy = getScreenResolution()
    imgui.SetNextWindowPos(V2(sx / 2, sy / 2), imgui.Cond.FirstUseEver, V2(0.5, 0.5))
    local k = imgui.Col
    local spalvos = {
        { k.WindowBg, "fonas" }, { k.Border, "linija" }, { k.ScrollbarBg, "fonas" },
        { k.ScrollbarGrab, "linija" }, { k.ScrollbarGrabHovered, "oranzine", 0.7 }, { k.ScrollbarGrabActive, "oranzine" },
        { k.Button, "eilute" }, { k.ButtonHovered, "linija" }, { k.ButtonActive, "oranzine", 0.6 },
        { k.Text, "tekstas" }, { k.TextDisabled, "pilkas" },
    }
    for _, x in ipairs(spalvos) do imgui.PushStyleColor(x[1], A.v4(x[2], x[3])) end
    -- šiek tiek apvalūs kampai ir didesni tarpai tik šiam langui (stilius skaitomas per Begin)
    local st = imgui.GetStyle()
    local senasKampas, senasTarpas = st.WindowRounding, imgui.ImVec2(st.WindowPadding.x, st.WindowPadding.y)
    st.WindowRounding, st.WindowPadding = 6, V2(18, 16)
    local matomas = imgui.Begin("Savaitės apžvalga##prkv_apz", A.atidaryta,
        imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoCollapse + imgui.WindowFlags.AlwaysAutoResize)
    st.WindowRounding, st.WindowPadding = senasKampas, senasTarpas
    if matomas then A.turinys(A.cache.S, nuoT, ikiT, A.cache.tr) end
    imgui.End()
    imgui.PopStyleColor(#spalvos)
end

function apzvalga.turinys(S, nuoT, ikiT, tr)
    local A, C = apzvalga, apzvalga.c
    local dl = imgui.GetWindowDrawList()
    local p = imgui.GetCursorScreenPos()
    local sx = getScreenResolution()
    local salia = sx >= A.KAIRE + A.DESINE + A.TARPAS + 60
    local w = salia and (A.KAIRE + A.DESINE + A.TARPAS) or A.PLOTIS
    local x0, y = p.x, p.y
    local n = #S.dienos
    local V = S.visi

    ---- antraštė
    A.rasyti(dl, x0, y, "PREKEIVIAI", C("oranzine"), titulinisSriftas)
    A.rasyti(dl, x0, y + 22, "Savaitės apžvalga", C("tekstas"), A.sriftai.antraste or titulinisSriftas)
    local laikotarpis = string.format("%s – %s", nuoT, ikiT)
    local lw = A.matuoti(laikotarpis, titulinisSriftas)
    A.rasyti(dl, x0 + w - lw - 34, y + 28, laikotarpis, C("tekstas"), titulinisSriftas)
    imgui.SetCursorScreenPos(V2(x0 + w - 24, y))
    if imgui.Button("×##apz_x", V2(24, 22)) then A.atidaryta[0] = false end
    y = y + 60
    dl:AddRectFilled(V2(x0, y), V2(x0 + w, y + 2), C("oranzine"))
    y = y + 12

    ---- puslapiai (kai netelpa šalia)
    imgui.SetCursorScreenPos(V2(x0, y))
    for i, pav in ipairs(salia and {} or A.PUSLAPIAI) do
        if i > 1 then imgui.SameLine(0, 6) end
        local pazymeta = i == A.puslapis
        if pazymeta then
            imgui.PushStyleColor(imgui.Col.Button, A.v4("oranzine"))
            imgui.PushStyleColor(imgui.Col.ButtonHovered, A.v4("oranzine"))
            imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.08, 0.06, 0.04, 1))
        end
        if imgui.Button(pav .. "##apz_p" .. i) then A.puslapis = i end
        if pazymeta then imgui.PopStyleColor(3) end
    end
    local info = string.format("%d d.  •  darbuotojų: %d, žaidė: %d", n, #S.zmones, S.aktyviu or 0)
    A.rasyti(dl, salia and x0 or (x0 + w - A.matuoti(info)), y + 4, info, C("pilkas"))
    y = y + (salia and 30 or 36)

    ---- rinkimo eiga / klaidos
    if A.vyksta and A.vyksta.viso > 0 then
        A.rasyti(dl, x0, y, string.format("Renkama %d / %d: %s", A.vyksta.dabar, A.vyksta.viso, A.vyksta.tekstas or ""), C("oranzine"))
        y = y + 26
    elseif n == 0 then
        A.rasyti(dl, x0, y, "Pasirink laikotarpį (praėjusias dienas) skiltyje „Savaitės apžvalga“.", C("oranzine"))
        y = y + 26
    elseif tr and tr.viso > 0 then
        A.rasyti(dl, x0, y, "Duomenys nepilni – spausk „Analizuoti“ skiltyje „Savaitės apžvalga“.", C("oranzine"))
        y = y + 26
    end
    if A.klaida then
        A.rasyti(dl, x0, y, A.klaida, C("raudona"))
        y = y + 26
    end

    if A.puslapis > #A.PUSLAPIAI then A.puslapis = 1 end
    local function suvestine(x0, y, w)
        ---- skaičiai (4 x 2)
        local tarpas, ch = 8, 58
        local cw = (w - 3 * tarpas) / 4
        local laukeliai = {
            { "Iškvietimai", formatuotiSuma(V.iskv) },
            { "Pardavimai", formatuotiSuma(V.pard) },
            { "Su uniforma", A.trukme(V.uniforma) },
            { "Paketai", formatuotiSuma(V.paketai) },
            { "Procentai", formatuotiSuma(V.pliusai) .. " %", "zalia" },
            { "Darbo pelnas", formatuotiSuma(V.dp) .. " €" },
            { "Žaidė", string.format("%d iš %d", S.aktyviu or 0, #S.zmones) },
            { "Nauji / išėjo", S.nauji and string.format("%d / %d", #S.nauji, #S.isejo) or "–" },
        }
        for i, l in ipairs(laukeliai) do
            local lx = x0 + ((i - 1) % 4) * (cw + tarpas)
            local ly = y + math.floor((i - 1) / 4) * (ch + tarpas)
            dl:AddRectFilled(V2(lx, ly), V2(lx + cw, ly + ch), C("korta"), 4)
            A.rasyti(dl, lx + 12, ly + 7, l[1], C("pilkas"))
            local sriftas = A.sriftai.didelis
            if A.matuoti(l[2], sriftas) > cw - 20 then sriftas = titulinisSriftas end
            A.rasyti(dl, lx + 12, ly + 26, l[2], C(l[3] or "tekstas"), sriftas)
        end
        y = y + 2 * ch + tarpas + 20

        ---- pagal dienas
        y = y + A.antraste(dl, x0, y, w, "Pagal dienas")
        local eil = {}
        for _, dd in ipairs(S.dienuDuomenys) do
            local sd = A.TRUMPOS_DIENOS[misijos.savaitesDiena(dd.data) or 0]
            eil[#eil + 1] = { dd.data:sub(6) .. " " .. sd, tostring(dd.zmoniu), tostring(dd.iskv), tostring(dd.pard),
                A.valmin(dd.uniforma), tostring(dd.paketai), tostring(dd.pliusai), formatuotiSuma(dd.dp), spalvos = { [7] = C("zalia") } }
        end
        y = y + A.lentele(dl, x0, y, w,
            { { "Diena", kaire = true, lankstus = true }, { "Žaidė" }, { "Iškv." }, { "Pard." }, { "Min. su unif." }, { "Paketai" }, { "%" }, { "D. p." } },
            eil, n > 0 and { "Iš viso", "", tostring(V.iskv), tostring(V.pard), A.valmin(V.uniforma), tostring(V.paketai), tostring(V.pliusai),
                formatuotiSuma(V.dp) } or nil) + 20

        ---- parduota (/statistika)
        y = y + A.antraste(dl, x0, y, w, "Parduota" .. (S.trukstaStatistikos > 0 and string.format(" (trūksta %d d.)", S.trukstaStatistikos) or ""))
        if #S.prekes == 0 then
            A.rasyti(dl, x0, y, "Dar nėra " .. KOMANDOS.statistika:match("^(/%S+)") .. " duomenų.", C("pilkas"))
            y = y + 30
        else
            -- viena kortelė, 3 stulpeliai (iš viršaus žemyn): ginklai, po jų narkotikai - kad kairė pusė nebūtų per aukšta
            local eile = {}
            for _, e in ipairs(S.prekes) do if not (e.vnt and e.vnt ~= "") then eile[#eile + 1] = e end end
            for _, e in ipairs(S.prekes) do if e.vnt and e.vnt ~= "" then eile[#eile + 1] = e end end
            local STULP = 3
            local eiluciu = math.max(1, math.ceil(#eile / STULP))
            local gw = w / STULP
            local eh = 22
            local auk = eiluciu * eh + 12
            dl:AddRectFilled(V2(x0, y), V2(x0 + w, y + auk), C("korta"), 4)
            for si = 1, STULP - 1 do
                dl:AddLine(V2(x0 + si * gw, y + 8), V2(x0 + si * gw, y + auk - 8), C("linija"), 1)
            end
            for i, e in ipairs(eile) do
                local gx = x0 + math.floor((i - 1) / eiluciu) * gw
                local ey = y + 6 + ((i - 1) % eiluciu) * eh
                local spalva = e.kiekis == 0 and C("pilkas") or C("tekstas")
                A.rasyti(dl, gx + 14, ey + 2, e.pav, spalva)
                local t = formatuotiSuma(e.kiekis) .. ((e.vnt and e.vnt ~= "") and (" " .. e.vnt .. ".") or "")
                A.rasyti(dl, gx + gw - 14 - A.matuoti(t), ey + 2, t, e.kiekis == 0 and C("pilkas") or C("oranzine"))
            end
            y = y + auk + 20
        end

        return y
    end

    local function darbuotojai(x0, y, w)
        ---- savaitės darbuotojas (top 1 pagal pliusus)
        local top = S.zmones[1]
        if top and top.pliusai > 0 then
            local h = 50
            dl:AddRectFilled(V2(x0, y), V2(x0 + w, y + h), C("korta"), 4)
            dl:AddRectFilled(V2(x0, y), V2(x0 + 4, y + h), C("oranzine"), 2)
            A.rasyti(dl, x0 + 16, y + 6, "Savaitės darbuotojas", C("pilkas"))
            local nw = A.rasyti(dl, x0 + 16, y + 23, top.nickas, C("oranzine"), A.sriftai.didelis or titulinisSriftas)
            local info = string.format("%d %%  •  %d pard.  •  %d iškv.  •  %s su unif.  •  %d paketų",
                top.pliusai, top.pard, top.iskv, A.trukme(top.uniforma), top.paketai)
            A.rasyti(dl, x0 + 16 + nw + 18, y + 29, info, C("tekstas"))
            y = y + h + 10
        end

        ---- darbuotojų lentelė (po EILUCIU_PUSLAPYJE)
        local viso = #S.zmones
        local psl = math.max(1, math.ceil(viso / A.EILUCIU_PUSLAPYJE))
        if A.darbPuslapis > psl then A.darbPuslapis = psl end
        local nuo = (A.darbPuslapis - 1) * A.EILUCIU_PUSLAPYJE + 1
        local iki = math.min(viso, nuo + A.EILUCIU_PUSLAPYJE - 1)
        local eil = {}
        for i = nuo, iki do
            local x = S.zmones[i]
            local r = { tostring(i), x.nickas, x.dienu .. " d.", tostring(x.iskv), tostring(x.pard), A.valmin(x.uniforma),
                tostring(x.paketai), tostring(x.pliusai), x.misijos > 0 and ("+" .. x.misijos) or "0", formatuotiSuma(x.dp) }
            r.pilka = x.dienu == 0
            r.spalvos = { [1] = C("pilkas") }
            if x.pliusai > 0 then r.spalvos[8] = C("zalia") end
            if x.misijos > 0 then r.spalvos[9] = C("zalia") end
            r.zymos = {}
            if x.naujas then
                r.zymos[#r.zymos + 1] = { "naujas", "zalia" }
                if type(x.naujas) == "string" then r.zymos[#r.zymos + 1] = { x.naujas, "pilkas" } end
            end
            if x.isejo then
                r.zymos[#r.zymos + 1] = { "išėjo", "raudona" }
                if type(x.isejo) == "string" then r.zymos[#r.zymos + 1] = { x.isejo, "pilkas" } end
            end
            eil[#eil + 1] = r
        end
        local suma = psl == A.darbPuslapis and { "", "Iš viso", "", tostring(V.iskv), tostring(V.pard), A.valmin(V.uniforma),
            tostring(V.paketai), tostring(V.pliusai), "+" .. V.misijos, formatuotiSuma(V.dp) } or nil
        y = y + A.lentele(dl, x0, y, w,
            { { "#" }, { "Darbuotojas", kaire = true, lankstus = true }, { "Žaidė" }, { "Iškv." }, { "Pard." }, { "Min. su unif." },
              { "Paketai" }, { "%" }, { "Misijų %" }, { "D. p." } }, eil, suma) + 6
        A.rasyti(dl, x0, y, "Min. su unif. – minutės su darbo uniforma.  Misijų % – už dienos misijas (jau įskaičiuoti į %).  D. p. – darbo pelnas.", C("pilkas"))
        y = y + 21
        -- už ką procentai (taisyklės - kaip Pliusų skiltyje) ir iš ko susidarė suma
        local P = pliusai
        local taisykles = {
            "Procentai: kas " .. P.ISKV .. " iškv. – 1 %",
            "kas " .. P.PARD .. " pard. – 1 %",
            string.format("kas %d min. su unif. – 1 %% (tą dieną %d iškv. arba %d pard.)", P.MIN, P.ISKV, P.PARD),
            string.format("kas %d paketai – 1 %% (iki %d %% per dieną)", misijos.PAKETAI, misijos.MAX_PROC),
            string.format("įvykdyta dienos misija – %d %%", misijos.MISIJA_PROC),
        }
        for _, e in ipairs(A.lauzyti(taisykles, ", ", w - 4)) do
            A.rasyti(dl, x0, y, e, C("pilkas"))
            y = y + 21
        end
        A.rasyti(dl, x0, y, string.format("Iš viso %d %%: už darbą %d %%, už paketus %d %%, už dienos misijas %d %%.",
            V.pliusai, V.darbo, V.proc, V.misijos), C("pilkas"))
        y = y + 26
        if psl > 1 then
            imgui.SetCursorScreenPos(V2(x0, y))
            if imgui.SmallButton("<##apz_dp") and A.darbPuslapis > 1 then A.darbPuslapis = A.darbPuslapis - 1 end
            imgui.SameLine()
            imgui.TextDisabled(string.format("%d / %d psl.", A.darbPuslapis, psl))
            imgui.SameLine()
            if imgui.SmallButton(">##apz_dn") and A.darbPuslapis < psl then A.darbPuslapis = A.darbPuslapis + 1 end
            y = y + 28
        end
        if S.nauji then
            y = y + 8
            for _, e in ipairs({ { "Nauji", S.nauji, "zalia" }, { "Išėjo", S.isejo, "raudona" } }) do
                local pav = string.format("%s (%d): ", e[1], #e[2])
                local pw = A.rasyti(dl, x0, y, pav, C(e[3]), titulinisSriftas)
                local vardai = {}
                for _, z in ipairs(e[2]) do vardai[#vardai + 1] = z.nickas .. (z.data and (" (" .. z.data .. ")") or "") end
                local eil2 = A.lauzyti(#vardai > 0 and vardai or { "nėra" }, ", ", w - pw - 10)
                for i, t in ipairs(eil2) do A.rasyti(dl, x0 + pw + 6, y + 1 + (i - 1) * 21, t, C("tekstas")) end
                y = y + #eil2 * 21 + 6
            end
            y = y + 10
        end

        return y
    end

    if salia then
        y = math.max(suvestine(x0, y, A.KAIRE), darbuotojai(x0 + A.KAIRE + A.TARPAS, y, A.DESINE))
    elseif A.puslapis == 1 then
        y = suvestine(x0, y, w)
    else
        y = darbuotojai(x0, y, w)
    end

    ---- apačioje - tik „Uždaryti“ (analizė, iš naujo ir kopijavimas - skiltyje)
    imgui.SetCursorScreenPos(V2(x0, y))
    if imgui.Button("Uždaryti##apz_uzd") then A.atidaryta[0] = false end
    imgui.Dummy(V2(w, 2))
end

-- apžvalga tekstu (forumui / žinutei)
function apzvalga.tekstu(S, nuoT, ikiT)
    local A, V = apzvalga, S.visi
    local t = {
        string.format("Prekeivių savaitės apžvalga %s – %s", nuoT, ikiT), "",
        string.format("Iškvietimai: %d | Pardavimai: %d | Su uniforma: %s | Paketai: %d | Procentai: %d %%",
            V.iskv, V.pard, A.trukme(V.uniforma), V.paketai, V.pliusai),
        string.format("Darbo pelnas: %s € | Nauji darbuotojai: %s | Išėjo: %s",
            formatuotiSuma(V.dp), S.nauji and tostring(#S.nauji) or "–", S.isejo and tostring(#S.isejo) or "–"),
    }
    if #S.prekes > 0 then
        t[#t + 1] = ""
        t[#t + 1] = "Parduota:"
        for _, e in ipairs(S.prekes) do
            t[#t + 1] = string.format("%s: %s%s", e.pav, formatuotiSuma(e.kiekis), (e.vnt and e.vnt ~= "") and (" " .. e.vnt .. ".") or "")
        end
    end
    local top = S.zmones[1]
    if top and top.pliusai > 0 then
        t[#t + 1] = ""
        t[#t + 1] = string.format("Savaitės darbuotojas: %s – %d %% (%d pard., %d iškv., %s su unif., %d paketų)",
            top.nickas, top.pliusai, top.pard, top.iskv, A.trukme(top.uniforma), top.paketai)
    end
    t[#t + 1] = ""
    t[#t + 1] = "Darbuotojai:"
    for i, x in ipairs(S.zmones) do
        t[#t + 1] = string.format("%d. %s – %d %% (%d pard., %d iškv., %s su unif., %d paketų%s), D. p. %s €%s", i, x.nickas,
            x.pliusai, x.pard, x.iskv, A.trukme(x.uniforma), x.paketai,
            x.misijos > 0 and (", +" .. x.misijos .. " % už dienos misijas") or "", formatuotiSuma(x.dp),
            x.naujas and (" (naujas" .. (type(x.naujas) == "string" and (", " .. x.naujas) or "") .. ")") or "")
    end
    if S.nauji then
        t[#t + 1] = ""
        local function sar(l)
            local v = {}
            for _, z in ipairs(l) do v[#v + 1] = z.nickas .. (z.data and (" (" .. z.data .. ")") or "") end
            return #v > 0 and table.concat(v, ", ") or "nėra"
        end
        t[#t + 1] = "Nauji: " .. sar(S.nauji)
        t[#t + 1] = "Išėjo: " .. sar(S.isejo)
    end
    return table.concat(t, "\n")
end

TURINYS.pakeitimai = function()
    T("Pakeitimai", nil, true)
    TPilkas("Dabartinė versija: v" .. tostring(thisScript().version) .. ". Naujausi pakeitimai viršuje.")
    imgui.Separator()
    imgui.BeginChild("##pakeitimai", imgui.ImVec2(0, 0), false)
    for i, v in ipairs(PAKEITIMAI) do
        if i == 1 and imgui.SetNextItemOpen then imgui.SetNextItemOpen(true, imgui.Cond.Once) end
        local antraste = "v" .. v.versija .. (v.pavadinimas and ("  –  " .. v.pavadinimas) or "") .. "##pk" .. i
        local smulkus = not v.pavadinimas
        if smulkus then imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.65, 0.65, 0.65, 1)) end
        local atidaryta = imgui.CollapsingHeader(antraste)
        if smulkus then imgui.PopStyleColor() end
        if atidaryta then
            imgui.PushTextWrapPos(0)
            for _, e in ipairs(v.pakeitimai) do T("•  " .. e) end
            imgui.PopTextWrapPos()
            imgui.Spacing()
        end
    end
    imgui.EndChild()
end

---------------------------------------------------------------- UI: LANGAS
-- Lietuviškos raidės (Latin Extended-A), kabutės „“ ir €
KONST.LT_SIMBOLIAI = ffi.new("ImWchar[9]", 0x0020, 0x00FF, 0x0100, 0x017F, 0x2010, 0x205E, 0x20AC, 0x20AC, 0)

---------------------------------------------------------------- UI: JUODA TEMA + VAIVORYKŠTĖ
-- Temos (Nustatymai -> Išvaizda): 1 klasikinė (pilka, kampuota), 2 mėlyna (numatytoji), 3 smaragdinė (plokščios
-- kortelės), 4-7 kaip mėlyna, tik kito akcento (violetinė, raudona, auksinė, ledinė). SPALVA_AKCENTAS keičiama vietoje.
local function juodaTema()
    local TEMU_AKCENTAI = {
        [2] = { 0.33, 0.62, 0.98 }, [4] = { 0.66, 0.45, 0.98 }, [5] = { 0.95, 0.33, 0.36 },
        [6] = { 0.98, 0.72, 0.25 }, [7] = { 0.30, 0.85, 0.95 },
    }
    local st = imgui.GetStyle()
    local c, k = st.Colors, imgui.Col
    local tema = nust.tema
    -- nežinoma (pvz. išimta "Gėj + ss") -> mėlyna
    if tema ~= 1 and tema ~= 3 and not TEMU_AKCENTAI[tema] then
        tema = 2
        nust.tema = 2
        nustatymaiPakeisti = true
    end
    local function v4(r, g, b, al) return imgui.ImVec4(r, g, b, al or 1) end
    local function v2(x, y) return imgui.ImVec2(x, y) end
    local A = SPALVA_AKCENTAS
    if tema == 1 then A.x, A.y, A.z = 0.75, 0.75, 0.75
    elseif tema == 3 then A.x, A.y, A.z = 0.22, 0.82, 0.64
    else A.x, A.y, A.z = TEMU_AKCENTAI[tema][1], TEMU_AKCENTAI[tema][2], TEMU_AKCENTAI[tema][3] end
    local a = A

    -- bendra visoms
    st.WindowRounding      = 0          -- pagrindinis langas kampuotas dėl savos pavadinimo juostos
    st.WindowBorderSize    = 1
    st.PopupBorderSize     = 1
    st.SelectableTextAlign = v2(0, 0.5)
    c[k.WindowBg]          = v4(0, 0, 0)
    c[k.TitleBg]           = v4(0, 0, 0)
    c[k.TitleBgActive]     = v4(0.06, 0.06, 0.06)
    c[k.TitleBgCollapsed]  = v4(0, 0, 0)
    c[k.BorderShadow]      = v4(0, 0, 0, 0)
    c[k.ScrollbarBg]       = v4(0, 0, 0, 0)
    c[k.ResizeGrip]        = v4(0, 0, 0, 0)
    c[k.PlotHistogram]     = v4(0.30, 0.85, 0.30)
    c[k.ModalWindowDimBg]  = v4(0, 0, 0, 0.6)
    c[k.SeparatorHovered]  = v4(a.x, a.y, a.z, 0.70)
    c[k.SeparatorActive]   = v4(a.x, a.y, a.z)
    c[k.ResizeGripHovered] = v4(a.x, a.y, a.z, 0.50)
    c[k.ResizeGripActive]  = v4(a.x, a.y, a.z, 0.80)

    if tema == 1 then
        -- klasikinė: kaip iki 2.17.1
        st.ChildBorderSize, st.FrameBorderSize = 1, 1
        st.ChildRounding, st.FrameRounding, st.PopupRounding, st.GrabRounding, st.ScrollbarRounding = 0, 0, 0, 0, 9
        st.WindowPadding, st.FramePadding = v2(8, 8), v2(4, 3)
        st.ItemSpacing, st.ItemInnerSpacing = v2(8, 4), v2(4, 4)
        st.ScrollbarSize, st.GrabMinSize = 14, 10
        c[k.Text], c[k.TextDisabled] = v4(1, 1, 1), v4(0.50, 0.50, 0.50)
        c[k.ChildBg], c[k.PopupBg] = v4(0, 0, 0, 0), v4(0.02, 0.02, 0.02)
        c[k.Border], c[k.Separator] = v4(0.33, 0.33, 0.33), v4(0.33, 0.33, 0.33)
        c[k.FrameBg], c[k.FrameBgHovered], c[k.FrameBgActive] = v4(0.12, 0.12, 0.12), v4(0.18, 0.18, 0.18), v4(0.23, 0.23, 0.23)
        c[k.Button], c[k.ButtonHovered], c[k.ButtonActive] = v4(0.16, 0.16, 0.16), v4(0.24, 0.24, 0.24), v4(0.30, 0.30, 0.30)
        c[k.Header], c[k.HeaderHovered], c[k.HeaderActive] = v4(0.20, 0.20, 0.20), v4(0.26, 0.26, 0.26), v4(0.31, 0.31, 0.31)
        c[k.ScrollbarGrab], c[k.ScrollbarGrabHovered], c[k.ScrollbarGrabActive] = v4(0.30, 0.30, 0.30), v4(0.38, 0.38, 0.38), v4(0.46, 0.46, 0.46)
        c[k.SliderGrab], c[k.SliderGrabActive] = v4(0.55, 0.55, 0.55), v4(0.75, 0.75, 0.75)
        c[k.CheckMark], c[k.TextSelectedBg] = v4(0.85, 0.85, 0.85), v4(0.30, 0.30, 0.30)
        return
    end
    if tema == 3 then
        -- smaragdinė: plokščios kortelės (šviesesnis meniu ir turinio fonas), laukai be rėmelių, daugiau oro
        st.ChildBorderSize, st.FrameBorderSize = 0, 0
        st.ChildRounding, st.FrameRounding, st.PopupRounding, st.GrabRounding, st.ScrollbarRounding = 8, 6, 8, 6, 10
        st.WindowPadding, st.FramePadding = v2(14, 12), v2(10, 5)
        st.ItemSpacing, st.ItemInnerSpacing = v2(10, 7), v2(6, 4)
        st.ScrollbarSize, st.GrabMinSize = 11, 12
        c[k.Text], c[k.TextDisabled] = v4(0.92, 0.94, 0.93), v4(0.52, 0.58, 0.56)
        c[k.ChildBg], c[k.PopupBg] = v4(0.055, 0.062, 0.066), v4(0.06, 0.07, 0.075)
        c[k.Border], c[k.Separator] = v4(0.17, 0.20, 0.20), v4(0.18, 0.22, 0.22)
        c[k.FrameBg], c[k.FrameBgHovered], c[k.FrameBgActive] = v4(0.11, 0.125, 0.13), v4(0.15, 0.175, 0.18), v4(0.18, 0.215, 0.22)
        c[k.Button], c[k.ButtonHovered], c[k.ButtonActive] = v4(0.13, 0.15, 0.16), v4(0.11, 0.31, 0.26), v4(0.13, 0.40, 0.33)
        c[k.Header], c[k.HeaderHovered], c[k.HeaderActive] = v4(0.08, 0.25, 0.21), v4(0.10, 0.32, 0.27), v4(0.12, 0.40, 0.33)
        c[k.ScrollbarGrab], c[k.ScrollbarGrabHovered], c[k.ScrollbarGrabActive] = v4(0.20, 0.23, 0.23), v4(0.26, 0.31, 0.30), v4(a.x, a.y, a.z, 0.8)
        c[k.SliderGrab], c[k.SliderGrabActive] = v4(a.x * 0.85, a.y * 0.85, a.z * 0.85), v4(a.x, a.y, a.z)
        c[k.CheckMark], c[k.TextSelectedBg] = v4(a.x, a.y, a.z), v4(a.x, a.y, a.z, 0.30)
        return
    end

    -- mėlyna ir kitos akcento temos: rėmeliai, apvalesni laukai
    st.ChildBorderSize, st.FrameBorderSize = 1, 1
    st.ChildRounding, st.FrameRounding, st.PopupRounding, st.GrabRounding, st.ScrollbarRounding = 5, 4, 6, 4, 8
    st.WindowPadding, st.FramePadding = v2(12, 10), v2(8, 4)
    st.ItemSpacing, st.ItemInnerSpacing = v2(8, 6), v2(6, 4)
    st.ScrollbarSize, st.GrabMinSize = 12, 10
    c[k.Text], c[k.TextDisabled] = v4(0.93, 0.93, 0.93), v4(0.56, 0.57, 0.60)
    c[k.ChildBg], c[k.PopupBg] = v4(0, 0, 0, 0), v4(0.04, 0.04, 0.05)
    c[k.SliderGrab], c[k.SliderGrabActive] = v4(a.x * 0.85, a.y * 0.85, a.z * 0.85), v4(a.x, a.y, a.z)
    c[k.CheckMark], c[k.TextSelectedBg] = v4(a.x, a.y, a.z), v4(a.x, a.y, a.z, 0.35)

    c[k.Border], c[k.Separator] = v4(0.30, 0.30, 0.32), v4(0.30, 0.30, 0.32)
    c[k.FrameBg], c[k.FrameBgHovered], c[k.FrameBgActive] = v4(0.12, 0.12, 0.12), v4(0.18, 0.18, 0.18), v4(0.23, 0.23, 0.23)
    c[k.Button], c[k.ButtonHovered], c[k.ButtonActive] = v4(0.16, 0.16, 0.16), v4(0.24, 0.24, 0.24), v4(0.30, 0.30, 0.30)
    -- pažymėti punktai ir eilutės - tamsus akcento atspalvis
    c[k.Header], c[k.HeaderHovered], c[k.HeaderActive] = v4(a.x * 0.42, a.y * 0.42, a.z * 0.42), v4(a.x * 0.53, a.y * 0.53, a.z * 0.53),
        v4(a.x * 0.63, a.y * 0.63, a.z * 0.63)
    c[k.ScrollbarGrab], c[k.ScrollbarGrabHovered], c[k.ScrollbarGrabActive] = v4(0.30, 0.30, 0.30), v4(0.38, 0.38, 0.38), v4(0.46, 0.46, 0.46)
end

KONST.SRIFTO_DYDIS = nust.sriftas  -- pagrindinio šrifto dydis (Nustatymai)
local TITULO_AUKSTIS = 36

-- pavadinimo juosta (juoda, apačioje akcento linija); grąžina true, jei paspausta "X"
local function pavadinimoJuosta(pavadinimas)
    local p = imgui.GetWindowPos()
    local w = imgui.GetWindowWidth()
    local dl = imgui.GetWindowDrawList()
    dl:PushClipRect(p, imgui.ImVec2(p.x + w, p.y + TITULO_AUKSTIS), false)

    dl:AddRectFilled(p, imgui.ImVec2(p.x + w, p.y + TITULO_AUKSTIS), 0xFF000000)
    dl:AddLine(imgui.ImVec2(p.x, p.y + TITULO_AUKSTIS - 1), imgui.ImVec2(p.x + w, p.y + TITULO_AUKSTIS - 1),
        imgui.ColorConvertFloat4ToU32(imgui.ImVec4(SPALVA_AKCENTAS.x, SPALVA_AKCENTAS.y, SPALVA_AKCENTAS.z, 0.85)), 2)
    if titulinisSriftas then imgui.PushFont(titulinisSriftas) end
    local dydis = imgui.CalcTextSize(pavadinimas)
    local ty = p.y + (TITULO_AUKSTIS - dydis.y) / 2
    dl:AddText(imgui.ImVec2(p.x + 14, ty), 0xFFFFFFFF, pavadinimas)
    if titulinisSriftas then imgui.PopFont() end
    -- versija šalia pavadinimo
    local ver = "v" .. tostring(thisScript().version)
    local vd = imgui.CalcTextSize(ver)
    dl:AddText(imgui.ImVec2(p.x + 14 + dydis.x + 10, ty + dydis.y - vd.y - 1),
        imgui.ColorConvertFloat4ToU32(imgui.GetStyle().Colors[imgui.Col.TextDisabled]), ver)
    dl:PopClipRect()
    imgui.SetCursorPos(imgui.ImVec2(w - 28 - imgui.GetStyle().WindowPadding.x, 4))
    imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(0.14, 0.14, 0.14, 1))
    imgui.PushStyleColor(imgui.Col.ButtonHovered, imgui.ImVec4(0.22, 0.22, 0.22, 1))
    imgui.PushStyleColor(imgui.Col.ButtonActive, imgui.ImVec4(0.30, 0.30, 0.30, 1))
    local uzdaryti = imgui.Button("X##uzdaryti", imgui.ImVec2(28, TITULO_AUKSTIS - 8))
    imgui.PopStyleColor(3)
    imgui.SetCursorPos(imgui.ImVec2(imgui.GetStyle().WindowPadding.x, TITULO_AUKSTIS + 8))
    return uzdaryti
end

imgui.OnInitialize(function()
    local io = imgui.GetIO()
    io.IniFilename = nil
    local aplankas = getFolderPath(0x14)
    local sriftas, storas = aplankas .. "\\arial.ttf", aplankas .. "\\arialbd.ttf"
    if doesFileExist(sriftas) then
        if not doesFileExist(storas) then storas = sriftas end
        io.Fonts:Clear()
        io.Fonts:AddFontFromFileTTF(sriftas, KONST.SRIFTO_DYDIS, nil, KONST.LT_SIMBOLIAI)
        titulinisSriftas = io.Fonts:AddFontFromFileTTF(storas, KONST.SRIFTO_DYDIS + 3, nil, KONST.LT_SIMBOLIAI)
        -- savaitės apžvalgai: dideli skaičiai ir antraštė
        apzvalga.sriftai.didelis = io.Fonts:AddFontFromFileTTF(storas, KONST.SRIFTO_DYDIS + 7, nil, KONST.LT_SIMBOLIAI)
        apzvalga.sriftai.antraste = io.Fonts:AddFontFromFileTTF(storas, KONST.SRIFTO_DYDIS + 9, nil, KONST.LT_SIMBOLIAI)
    end
    imgui.StyleColorsDark()
    juodaTema()
    langoAlfa()
end)

imgui.OnFrame(function() return ui.atidarytas[0] end, function()
    -- tema pakeista Nustatymuose: pritaikom prieš piešiant langą
    if ui.temaPakeista then
        ui.temaPakeista = false
        juodaTema()
        langoAlfa()
    end
    local sx, sy = getScreenResolution()
    imgui.SetNextWindowPos(imgui.ImVec2(sx / 2, sy / 2), imgui.Cond.FirstUseEver, imgui.ImVec2(0.5, 0.5))
    -- mažiausias dydis 1150x700 (mažesniame ekrane - visas ekranas), kad langas nesusitrauktų
    local minW, minH = math.min(1150, sx - 20), math.min(700, sy - 20)
    imgui.SetNextWindowSizeConstraints(imgui.ImVec2(minW, minH), imgui.ImVec2(math.max(minW, sx), math.max(minH, sy)))
    imgui.SetNextWindowSize(imgui.ImVec2(minW, minH), imgui.Cond.FirstUseEver)
    -- pats langas neslenka (slenka tik meniu ir turinys viduje)
    imgui.Begin("Prekeivių meniu", ui.atidarytas, imgui.WindowFlags.NoCollapse + imgui.WindowFlags.NoTitleBar
        + imgui.WindowFlags.NoScrollbar + imgui.WindowFlags.NoScrollWithMouse)
    if pavadinimoJuosta("Prekeivių meniu") then ui.atidarytas[0] = false end

    -- prasidėjo patikra: rodom jos statusą
    if statusas.perjungti then
        statusas.perjungti = false
        ui.skirtukas = "statusas"
    end
    if ui.skirtukas == "statusas" and not rodytiStatusoPunkta() then ui.skirtukas = "pagrindinis" end
    if ui.skirtukas ~= "pardavimai" then pardavimai.matomas = false end

    -- kairysis meniu
    local apaciosAukstis = imgui.GetTextLineHeightWithSpacing() + 10
    imgui.BeginChild("##meniu", imgui.ImVec2(205, -apaciosAukstis), true)
    local MENIU_EILUTE = imgui.ImVec2(0, imgui.GetTextLineHeight() + 6)
    -- pažymėto punkto juostelė kairėje
    local function zymeti(pazymeta)
        if not pazymeta then return end
        local a, b = imgui.GetItemRectMin(), imgui.GetItemRectMax()
        imgui.GetWindowDrawList():AddRectFilled(a, imgui.ImVec2(a.x + 3, b.y), imgui.ColorConvertFloat4ToU32(SPALVA_AKCENTAS))
    end
    for _, s in ipairs(KONST.SKIRTUKAI) do
        if s.grupe then
            imgui.Spacing()
            imgui.Spacing()
            T(s.grupe, imgui.ImVec4(SPALVA_AKCENTAS.x, SPALVA_AKCENTAS.y, SPALVA_AKCENTAS.z, 0.85))
            imgui.Separator()
        elseif s.id == "statusas" then
            if rodytiStatusoPunkta() then
                local pav = s.pavadinimas
                local p = statusas.patikra
                local spalva = nil
                if uzimtas then
                    if eiga.viso > 0 then pav = string.format("%s (%d/%d)", pav, eiga.dabar, eiga.viso) end
                    spalva = SPALVA_ZALIA
                elseif p and p.busena == "nutraukta" then
                    spalva = SPALVA_RAUDONA
                end
                if spalva then imgui.PushStyleColor(imgui.Col.Text, spalva) end
                if imgui.Selectable("  " .. pav .. "##sk_" .. s.id, ui.skirtukas == s.id, 0, MENIU_EILUTE) then ui.skirtukas = s.id end
                zymeti(ui.skirtukas == s.id)
                if spalva then imgui.PopStyleColor() end
            end
        else
            if imgui.Selectable("  " .. s.pavadinimas .. "##sk_" .. s.id, ui.skirtukas == s.id, 0, MENIU_EILUTE) then ui.skirtukas = s.id end
            zymeti(ui.skirtukas == s.id)
        end
    end
    imgui.EndChild()

    imgui.SameLine()

    -- turinys
    imgui.BeginChild("##turinys", imgui.ImVec2(0, -apaciosAukstis), true)
    local rodyti = TURINYS[ui.skirtukas]
    if rodyti then rodyti() end
    imgui.EndChild()

    -- apatinė juosta: kelias sekundes rodo naujausią pranešimą (paspaudus - Statusas)
    imgui.Separator()
    local n = statusas.naujas
    if n and ui.skirtukas ~= "statusas" and localClock() - n.t < 8 then
        local tekstas = "* " .. n.tekstas
        imgui.SetCursorPosX(math.max(8, (imgui.GetWindowWidth() - imgui.CalcTextSize(tekstas).x) / 2))
        T(tekstas, KONST.STATUSO_SPALVOS[n.tipas] or SPALVA_ZALIA)
        if imgui.IsItemHovered() then uzuomina("Spausk, kad atidarytum Statusą") end
        if imgui.IsItemClicked() then ui.skirtukas = "statusas" end
    else
        local paraso = "Pagaminta xrm :)"
        imgui.SetCursorPosX((imgui.GetWindowWidth() - imgui.CalcTextSize(paraso).x) / 2)
        TPilkas(paraso)
    end

    -- patvirtinimo langas
    if ui.atidarytiPatvirtinima then
        imgui.OpenPopup("Patvirtinimas##prkv")
        ui.atidarytiPatvirtinima = false
    end
    if imgui.BeginPopupModal("Patvirtinimas##prkv", nil, imgui.WindowFlags.AlwaysAutoResize) then
        T(ui.patvirtinimas and ui.patvirtinimas.klausimas or "")
        imgui.Spacing()
        if spalvotasMygtukas("Taip", MYGTUKAS_RAUDONAS, imgui.ImVec2(120, 0)) then
            if ui.patvirtinimas then ui.patvirtinimas.veiksmas() end
            ui.patvirtinimas = nil
            imgui.CloseCurrentPopup()
        end
        imgui.SameLine()
        if imgui.Button("Ne", imgui.ImVec2(120, 0)) then
            ui.patvirtinimas = nil
            imgui.CloseCurrentPopup()
        end
        imgui.EndPopup()
    end

    imgui.End()
    -- nuotraukų peržiūra (atskiras langas)
    vaizdai.piesti()
end)

-- savaitės apžvalga: savas kadras, kad langas liktų ir uždarius pagrindinį meniu
imgui.OnFrame(function() return apzvalga.atidaryta[0] end, function() apzvalga.piesti() end)

---------------------------------------------------------------- MAIN
function main()
    if not isSampLoaded() or not isSampfuncsLoaded() then return end
    while not isSampAvailable() do wait(100) end

    math.randomseed(os.time())
    local config = getWorkingDirectory() .. "\\config"
    if not doesDirectoryExist(config) then createDirectory(config) end
    if not doesDirectoryExist(DUOMENU_APLANKAS) then createDirectory(DUOMENU_APLANKAS) end
    -- paskutinis pliusų skaičiavimas (kad nereiktų skaičiuoti iš naujo)
    local pl = skaitytiJson(FAILAI.pliusai)
    if pl and type(pl.datos) == "table" and type(pl.darbuotojai) == "table" then pliusai.duomenys = pl end
    local ms = skaitytiJson(FAILAI.misijos)
    if ms then
        if type(ms.duomenys) == "table" and type(ms.duomenys.anketos) == "table" then misijos.duomenys = ms.duomenys end
        if type(ms.rezultatai) == "table" then misijos.rezultatai = ms.rezultatai end
        if type(ms.darbuotojai) == "table" then misijos.darbuotojai = ms.darbuotojai end
    end
    local pk = skaitytiJson(FAILAI.paketai)
    if pk and type(pk.rezultatai) == "table" then paketai.rezultatai = pk.rezultatai end
    do
        -- iki 1.11.0 paketai buvo dienos misijų rezultatuose: perkeliam į Paketų skiltį
        local perkelta = false
        for k, r in pairs(misijos.rezultatai) do
            local be = k:match("^n:(.+)$")
            if not r.klaida and r.paketai and not paketai.rezultatai[be or k] then
                paketai.rezultatai[be or k] = { paketai = r.paketai, nezaide = r.nezaide, gauta = r.gauta }
                perkelta = true
            end
            if be then misijos.rezultatai[k] = nil end
        end
        if perkelta then paketai.issaugoti() end
    end
    local apz = skaitytiJson(FAILAI.apzvalga)
    if apz then
        if type(apz.statistika) == "table" then apzvalga.statistika = apz.statistika end
        if type(apz.dirbau) == "table" then apzvalga.dirbau = apz.dirbau end
    end
    local dzi = skaitytiJson(FAILAI.dzinutes)
    if dzi then dzinutes.istorija = dzi end
    local rl = skaitytiJson(FAILAI.rlogas)
    if rl and type(rl.irasai) == "table" then
        rlogas.duomenys = rl
        if rl.nuo then irasyti(rlogas.nuo, rl.nuo) irasyti(rlogas.iki, rl.iki or rl.nuo) end
    end
    sampRegisterChatCommand("pm", function() atidarytiMeniu() end)

    if nust.pasveikinimas then
        sampAddChatMessage(saugusLtu("* Prekeivių meniu įkeltas. Naudok /pm"), ZALIA)
    end

    -- ką tik atsinaujinom: parašom chate (svarbu, kad žmogus žinotų) ir statuse
    if doesFileExist(FAILAI.atnaujinta) then
        local f = io.open(FAILAI.atnaujinta, "r")
        local buvo = f and f:read("*a") or "?"
        if f then f:close() end
        os.remove(FAILAI.atnaujinta)
        local dabar = tostring(thisScript().version)
        local tekstas = apkarpyti(buvo) == dabar
            and string.format("Atsisiųsta iš naujo v%s.", dabar)
            or string.format("Atnaujinta iš v%s į v%s. Kas nauja - skiltyje Pakeitimai.", apkarpyti(buvo), dabar)
        sampAddChatMessage(saugusLtu("* Prekeivių meniu - " .. tekstas), ZALIA)
        pranesimas(tekstas)
    end
    -- prisegtos (per /pmversija pasirinktos) versijos automatiškai nekeičiam
    if nust.autoAtnaujinimai and not PRKV_PRISEGTA then atnaujinimai.tikrinti(false) end
    if nust.zurnalas then
        derinimas.valyti(false)
        derinimas.rasyti(string.format("==================== Prekeivių meniu v%s įkeltas ====================", tostring(thisScript().version)))
    end

    -- nustatymai išsaugomi ne dažniau nei kas sekundę (kad slankikliai nerašytų failo kas kadrą)
    while true do
        wait(1000)
        if nustatymaiPakeisti then
            nustatymaiPakeisti = false
            issaugotiNustatymus()
        end
        derinimas.issaugoti()
        statusas.kava()
        automatai.autoSkelbimas()
    end
end

-- išjungiant ar perkraunant scriptą neprarandam paskutinių žurnalo įrašų
function onScriptTerminate(skriptas)
    if skriptas == thisScript() then pcall(derinimas.issaugoti) end
end

-- >>> Prekeivių meniu versijos pasirinkimas
--------------------------------------------------------------------------------
-- Versijos pasirinkimas iš GitHub (/pmversija). Savarankiškas blokas: toks pat pridėtas
-- ir prie archyvinių versijų (versijos/prekeiviaiXYZ.lua), kad iš bet kurios būtų galima grįžti.
-- Pasirinkus ne naujausią versiją ji "prisegama" (config\prekeiviai\prisegta_versija.txt) ir
-- automatiniai atnaujinimai jos nebekeičia, kol nepasirenkama naujausia.
--------------------------------------------------------------------------------
do (function()
    local imgui = require "mimgui"
    local koduote = require "encoding"
    koduote.default = "CP1257"
    local utf8 = koduote.UTF8
    local REPO = "https://raw.githubusercontent.com/twistedwhitebranch/prkv/main/"
    local APLANKAS = getWorkingDirectory() .. "\\config\\prekeiviai"
    local PRISEGTA = APLANKAS .. "\\prisegta_versija.txt"
    local ATNAUJINTA = APLANKAS .. "\\atnaujinta.txt"
    local V = { langas = imgui.new.bool(false), sarasas = nil, pasirinkta = 1, busena = nil, vyksta = false, klausti = false }

    local function skaityti(kelias)
        local f = io.open(kelias, "rb")
        if not f then return nil end
        local t = f:read("*a")
        f:close()
        return t
    end
    local function rasyti(kelias, tekstas)
        if not doesDirectoryExist(APLANKAS) then createDirectory(APLANKAS) end
        local f = io.open(kelias, "wb")
        if not f then return false end
        f:write(tekstas)
        f:close()
        return true
    end
    local function chat(tekstas)
        local ok, t = pcall(function() return utf8:decode(tekstas) end)
        sampAddChatMessage(ok and t or tekstas, 0x33AA33)
    end
    local function dabartine() return tostring(thisScript().version) end

    -- prisegta tik tada, kai prisegta būtent ši versija (įkėlus kitą failą ranka - nebegalioja)
    local prisegta = (skaityti(PRISEGTA) or ""):match("^%s*(.-)%s*$")
    if prisegta ~= "" and prisegta == dabartine() then
        PRKV_PRISEGTA = prisegta
    else
        PRKV_PRISEGTA = nil
        if prisegta ~= "" then os.remove(PRISEGTA) end
    end

    local function parsisiusti(url, kelias)
        os.remove(kelias)
        local baigta = false
        local statusai = require("moonloader").download_status
        downloadUrlToFile(url .. "?t=" .. os.time(), kelias, function(_, status)
            if status == statusai.STATUS_ENDDOWNLOADDATA then baigta = true end
        end)
        local pradzia = os.clock()
        while not baigta and os.clock() - pradzia < 20 do wait(100) end
        wait(200)
        return baigta and doesFileExist(kelias)
    end

    local function gautiSarasa()
        if V.vyksta then return end
        V.vyksta, V.busena = true, "Gaunamas versijų sąrašas..."
        lua_thread.create(function()
            local tmp = APLANKAS .. "\\versijos_tmp.json"
            if not doesDirectoryExist(APLANKAS) then createDirectory(APLANKAS) end
            local ok = parsisiusti(REPO .. "versijos.json", tmp)
            local d = ok and decodeJson(skaityti(tmp) or "")
            os.remove(tmp)
            V.vyksta = false
            if type(d) == "table" and type(d.versijos) == "table" and #d.versijos > 0 then
                V.sarasas, V.busena = d.versijos, nil
                V.pasirinkta = 1
                for i, v in ipairs(d.versijos) do if v.versija == dabartine() then V.pasirinkta = i end end
            else
                V.busena = "Nepavyko gauti versijų sąrašo iš GitHub."
            end
        end)
    end

    local function idiegti(v, naujausia)
        if V.vyksta then return end
        V.vyksta, V.busena = true, "Siunčiama v" .. v.versija .. "..."
        lua_thread.create(function()
            local kelias = thisScript().path
            local tmp = kelias .. ".pasirinkta"
            if not parsisiusti(REPO .. v.failas, tmp) then
                V.vyksta, V.busena = false, "Nepavyko parsisiųsti v" .. v.versija .. "."
                return
            end
            local turinys = skaityti(tmp) or ""
            local failoVersija = turinys:match('script_version%("([^"]+)"%)')
            if #turinys < 10000 or not loadfile(tmp) or failoVersija ~= v.versija then
                os.remove(tmp)
                V.vyksta, V.busena = false, "Parsiųstas failas sugadintas ar ne tos versijos, nieko nekeičiu."
                return
            end
            os.remove(kelias .. ".bak")
            os.rename(kelias, kelias .. ".bak")
            if not os.rename(tmp, kelias) then
                os.rename(kelias .. ".bak", kelias)
                V.vyksta, V.busena = false, "Nepavyko pakeisti scripto failo."
                return
            end
            if naujausia then os.remove(PRISEGTA) else rasyti(PRISEGTA, v.versija) end
            rasyti(ATNAUJINTA, dabartine())
            chat("* Prekeivių meniu - įdiegta v" .. v.versija .. (naujausia and "" or " (prisegta, automatiniai atnaujinimai išjungti)")
                .. ", perkraunama...")
            wait(500)
            thisScript():reload()
        end)
    end

    function PRKV_VERSIJOS_ATIDARYTI()
        V.langas[0] = true
        V.klausti = false
        if not V.sarasas then gautiSarasa() end
    end

    imgui.OnFrame(function() return V.langas[0] end, function()
        imgui.SetNextWindowSize(imgui.ImVec2(520, 470), imgui.Cond.FirstUseEver)
        imgui.Begin("Prekeivių meniu versijos pasirinkimas##prkv_versijos", V.langas)
        imgui.Text("Dabartinė versija: v" .. dabartine() .. (PRKV_PRISEGTA and " (prisegta)" or ""))
        imgui.TextColored(imgui.ImVec4(1.00, 0.80, 0.20, 1.00),
            "Senesnės versijos gali nepalaikyti versijos parinkimo.")
        imgui.TextDisabled("Iš GitHub archyvo įdiegtose versijose jis visada yra per /pmversija.")
        imgui.TextDisabled("Pasirinkus ne naujausią versiją automatiniai atnaujinimai išjungiami,")
        imgui.TextDisabled("kol vėl nepasirinksi naujausios.")
        imgui.Separator()
        if V.busena then imgui.Text(V.busena) end
        if V.sarasas then
            imgui.BeginChild("##prkv_versiju_sarasas", imgui.ImVec2(0, -60), true)
            for i, v in ipairs(V.sarasas) do
                local zyme = "v" .. tostring(v.versija)
                if i == 1 then zyme = zyme .. "  (naujausia)" end
                if v.versija == dabartine() then zyme = zyme .. "  - dabar" end
                if v.pastaba and v.pastaba ~= "" then zyme = zyme .. "  - " .. v.pastaba end
                if imgui.Selectable(zyme .. "##prkv_v" .. i, V.pasirinkta == i) then
                    V.pasirinkta, V.klausti = i, false
                end
            end
            imgui.EndChild()
            local v = V.sarasas[V.pasirinkta]
            if v and not V.klausti then
                if imgui.Button("Įdiegti v" .. tostring(v.versija), imgui.ImVec2(200, 0)) and not V.vyksta then V.klausti = true end
                imgui.SameLine()
                if imgui.Button("Atnaujinti sąrašą", imgui.ImVec2(150, 0)) then gautiSarasa() end
            elseif v then
                imgui.Text("Įdiegti v" .. tostring(v.versija) .. "? Scriptas persikraus.")
                if imgui.Button("Taip", imgui.ImVec2(100, 0)) then
                    V.klausti = false
                    idiegti(v, V.pasirinkta == 1)
                end
                imgui.SameLine()
                if imgui.Button("Ne", imgui.ImVec2(100, 0)) then V.klausti = false end
            end
        elseif not V.vyksta then
            if imgui.Button("Gauti versijų sąrašą", imgui.ImVec2(200, 0)) then gautiSarasa() end
        end
        imgui.End()
    end)

    -- /pmversija užregistruojama, kai SA-MP pasiruošęs (scripto main lieka toks pat)
    local senasMain = main
    function main()
        lua_thread.create(function()
            while not isSampAvailable() do wait(100) end
            sampRegisterChatCommand("pmversija", PRKV_VERSIJOS_ATIDARYTI)
            if PRKV_PRISEGTA then
                wait(3000)
                chat("* Prekeivių meniu - versija v" .. PRKV_PRISEGTA .. " prisegta, automatiniai atnaujinimai išjungti. Pakeisti: /pmversija")
            end
        end)
        return senasMain()
    end
end)() end
-- <<< Prekeivių meniu versijos pasirinkimas
