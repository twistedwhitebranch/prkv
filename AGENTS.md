# AGENTS.md – Prekeivių meniu (`prekeiviai.lua`)

MoonLoader (LuaJIT) scriptas SA-MP serveriui prekeivių darbui prižiūrėti. Atskiras nuo DPKT meniu, bet sukurtas
iš tos pačios infrastruktūros (UI dizainas, atnaujinimai, nustatymai). Autorius: Dex. UI – mimgui. Kalba – lietuvių.

## Failai

- `prekeiviai.lua` – visas scriptas viename faile (~3600 eil.). Atidaromas `/pm`; `/pmversija` – versijos
  pasirinkimas.
- `version.json` – dabartinė versija; pagal ją scriptas žaidime atsinaujina.
- `versijos.json`, `versijos/` – versijų archyvas. Kopijos pavadinimas – versijos skaitmenys be taškų:
  1.5.0 -> `versijos/prekeiviai150.lua`. `versijos.json` įraše `pastaba` – trumpas pavadinimas.
- `prekeiviai_pakeitimai.md` – pakeitimų istorija (`## 1.5.0 – Pavadinimas`, naujausia viršuje).
- Vartotojo duomenys žaidime: `moonloader\config\prekeiviai\` (`nustatymai.json`, `pliusai.json`, `rlogas.json`,
  `dzinutes.json` – žinučių versijos, `misijos.json`, `paketai.json`, `apzvalga.json` – /statistika). Aplankas sukuriamas paleidus scriptą (be jo neveikia atnaujinimai).

## Versijos

- Schema `1.Y.Z`: `Y` – nauja skiltis / funkcija, `Z` – pataisymai.
- `PAKEITIMAI` įrašas: `{ versija = "1.Y.Z", pavadinimas = "Trumpai", pakeitimai = { "...", } }`.

## Skiltys meniu (`KONST.SKIRTUKAI`, turinys – `TURINYS.<id>`)

- Pagrindinis, Statusas.
- Prekeiviai: **Pardavimai** (`/visipardavimai`, kainoraščio patikra), **Pliusai** (`/visidarbuotojai <data>`
  kiekvienai dienai; kas 2 iškvietimai = 1, kas 3 pardavimai = 1, kas 100 min su uniforma = 1, minutės tik tą dieną,
  kai ≥ 2 iškvietimai arba ≥ 3 pardavimai; minutės su uniforma – antras skaičius prie „Šiandien“).
- Direktorius: **/dzinute**, **/dzinute2** (scriptas pats pereina serverio langus: Keisti -> sąrašas -> Redaguoti ->
  įvedimas; `/dzinute2` dar rango pasirinkimas), **/rlogas** (kiekvienai dienai `/rlogas <data>`, verčia puslapius;
  paskutinis puslapis – mygtukas „Atgal“ vietoj „Toliau“), **Reklama** ir **Respawn** (`automatai` modulis:
  racijoje parašius raktinį žodį – komanda, cooldown 1–15 min, per cooldown atsakymas į `/r` ne dažniau nei kas 20 s;
  Reklamoje dar „Auto skelbimas“ – `automatai.autoSkelbimas()` iš main ciklo kas `reklamaAutoMin` min nuo
  `reklamaPaskutine`, palaukia kol `uzimtas`).
- **Dienos misijos** (Prekeiviai): anketos iš sarg.lt temos (`<article>` -> įrašo tekstas; svečio puslapyje
  `commentContent` nėra, todėl ieškoma keliais būdais; citatos `<blockquote>` išmetamos; atsakymai „Patvirtinta“
  cituoja anketą per `data-ipsquote-contentcommentid` arba autorių + laiką), tada `/dstatistika <nickas> <MMMM-MM-DD>`
  (veikia ir atsijungusiems) – tik savaitės dienos misijai (`misijos.DIENOS`, įvykdyta – +1 %, `MISIJA_PROC`).
  Savaitgaliui – `/pardavimai <nickas>` (po 20, „Toliau“ = 2 mygtukas, sąrašo eilutė 0). Šiandienos datos
  netikrinamos – serveris statistiką įkelia tik po 23:59. Tikrinama tik automatiškai.
- **Paketai** (Prekeiviai): visų darbuotojų paketai – `/visidarbuotojai <data>` (`misijos.darbuotojai`, bendras
  podėlis), tada kiekvienam žaidusiam `/dstatistika` (`misijos.uzklausti`, kuris paketus įrašo ir į
  `paketai.rezultatai`). Kas 5 paketai – 1 %, daugiausia 10 % per dieną. Pliusuose – stulpeliai „+ paketai“ ir „+ misijos“.
- **Savaitės apžvalga** (Prekeiviai): `apzvalga` modulis. Renka fone **tik paspaudus „Analizuoti“** (`apzvalga.rinkti`;
  savininkas nenori, kad pradėtų pats), „Analizuoti iš naujo“ – `apzvalga.isNaujo` išmeta laikotarpio duomenis ir renka viską:
  `/visidarbuotojai` kiekvienai dienai ir dienai prieš laikotarpį (nauji / išėję – lyginant sąrašus; sąraše `dp` – darbo
  pelnas; pliusai – `pliusai.dienos` + paketų % + `misijos.procentuZemelapis`, kaip Pliusų skiltyje), `/statistika <data>` („Statistika“ langas: „Prekė: N [g.|mg.]“), paketai kaip Paketų skiltyje, `/dirbau <nickas>` tik naujiems / išėjusiems pagal sąrašus (`apzvalga.kaita`):
  „Įsidarbinta|Paliktas darbas|Išmestas iš darbo YYYY-MM-DD HH:MM:SS „Prekeivis" dir: X“, naujausi viršuje; prie žymų pilka
  data (tik data). Įspėjimų ir
  blogų kainų apžvalgoje savininkas nenori (išimta 1.12.4). Atskiras langas `apzvalga.piesti()` savo `imgui.OnFrame`
  (veikia ir uždarius meniu), `AlwaysAutoResize`, piešiamas DrawList'u: paprastas, plokščias, oranžinė tik akcentams
  (savininko noras – ne „žiaurus“ dizainas). 2 puslapiai (Suvestinė / Darbuotojai): savininko 1080p ekrane –
  šalia vienas kito (`KAIRE` + `DESINE`), visa apžvalga turi tilpti į vieną F8 nuotrauką; mažesniame – po vieną; lentelės – `apzvalga.lentele()`. Darbas vadinamas „Prekeiviai“. Virš darbuotojų lentelės – „Savaitės darbuotojas“ (top 1 pagal pliusus). Lango apačioje – tik „Uždaryti“ (be datos / versijos ir kitų mygtukų; jie – skiltyje). Šriftai `apzvalga.sriftai.didelis/antraste`
  kuriami `OnInitialize`.
- Kita: Nustatymai, Pakeitimai.
- Naują skiltį aprašyti ir `KONST.PAGRINDINIO_SKILTYS` (Pagrindinio skilties sąrašas).

## Struktūra

Skiltys: SULIETUVINIMAS, NUSTATYMAI (`KOMANDOS`, `PAUZE`, `FAILAI`), VARTOTOJO NUSTATYMAI, PAGALBINĖS, BŪSENA,
ATSITIKTINIAI DUOMENYS, RINKIMO BŪSENA, PREKEIVIŲ PARDAVIMAI, PLIUSAI, DIREKTORIAUS ŽINUTĖS, POKALBIŲ IŠRAŠAS,
AUTOMATINIAI ATSAKYMAI RACIJOJE, SERVERIO ATSAKYMAI (hook'ai + `atnaujinimai`), UI dalys, MAIN, failo gale –
versijos pasirinkimo blokas (`/pmversija`, `PRKV_PRISEGTA`).

- Serverio langų „vaikščiojimas“ (`/dzinute`, `/rlogas`): kol `dzinutes.laukiama` nustatyta, `onShowDialog` visus
  langus deda į eilę ir neberodo; `dzLaukti()` ima naujausią langą (serveris kartais atsiunčia sąrašą du kartus),
  `dzAtsakyti()` atsako, `dzUzdaryti()` uždaro likusius. Atpažinti langus pagal stilių ir antraštę, ne pagal eilės
  numerį.
- Racijos eilutė: `{XXXXXX}[racija]{XXXXXX} Vardas_Pavarde: („Rangas“): tekstas` – parseris `automatai.racija()`.
- Atnaujinimai: repo `twistedwhitebranch/prkv`, tikrinamas `script_name` „Prekeivių meniu“.

## Git ir išleidimas

- **Į GitHub kelti tik tada, kai savininkas aiškiai parašo „kelk“** (ar pan.). Iki tol – tik lokalūs commit'ai.
  Automatiniai priminimai „push'inti“ nėra leidimas.
- Kiekvienas pakeitimas = nauja versija su pakeitimų įrašu. Be įrašo pakeitimų neišleisti.
- Išleidimo eiga (tvarka svarbi – scriptai žaidime atsinaujina pagal `version.json`):
  1. `script_version("X.Y.Z")` failo viršuje.
  2. Įrašas `PAKEITIMAI` lentelės viršuje (skiltis „PAKEITIMAI“ scripte) ir tas pats tekstas `*_pakeitimai.md` viršuje.
  3. Scripto kopija į `versijos/` (pavadinimas – žr. žemiau) ir įrašas `versijos.json` sąrašo pradžioje.
  4. `version.json` -> `{"versija": "X.Y.Z"}`.
  5. Commit žinutė: `vX.Y.Z: trumpai, kas pasikeitė`.
- Pakeitimų įrašai rašomi lietuviškai, vartotojui suprantamai: kas naujo, kur tai rasti meniu, kas pataisyta
  (su klaidos tekstu, jei jis buvo rodomas).

## Kodo taisyklės

- Visas kodas, kintamieji, komentarai ir UI tekstai – lietuviškai. Failas – UTF-8.
- **Koduotė:** serveris ir SA-MP chatas naudoja cp1257. Į serverį siunčiama tik per `siusti(komanda)` (ji kviečia
  `saugusLtu` ir įsimena komandą prieigos tikrinimui). Iš serverio ateinantis tekstas (chatas, langai) yra cp1257:
  prieš lyginant su lietuvišku tekstu – `u8(...)` (per `pcall`) arba lyginti su `ltu("...")`.
- `nuimtiSpalvas(t)` – nuima `{RRGGBB}` kodus; `apkarpyti(t)` – tarpus kraštuose.
- **LuaJIT riba – 200 lokalių pagrindiniame bloke.** Nauji moduliai – viena lentelė (`local modulis = {}` ir
  `function modulis.x()`), ne daug atskirų `local function`. Patikra:
  `texluac -l -l -p FAILAS.lua | awk '/^main/{m=1} m&&/^locals/{print; exit}'`
- Lokalus kintamasis turi būti apibrėžtas **aukščiau** nei naudojamas (kitaip Lua jį laiko globaliu ir gaunamas nil).
  Patikra, kad neliko netyčinių globalių:
  `texluac -l -l -p FAILAS.lua | grep -oE '(GETTABUP|SETTABUP).*_ENV "[A-Za-z_][A-Za-z0-9_]*"' | grep -oE '"[^"]+"$' | sort -u`
  – sąraše turi likti tik MoonLoader / Lua / SA-MP globalai.
- Failas suskirstytas į skiltis su antraštėmis `---------------------------------------------------------------- PAVADINIMAS`.
  Naujas modulis – nauja skiltis prieš „SERVERIO ATSAKYMAI“, jo UI – prieš `TURINYS.pakeitimai`.
- Komandos į serverį siunčiamos tik iš `lua_thread`, su `prieiga.pauze()` tarp jų (nustatymas „Pauzė tarp
  komandų“, kad neišmestų už flood). Ilgi veiksmai: `uzimtas = true`, `pradetiEiga(...)` / `baigtiEiga(...)`,
  stabdymo mygtukas.
- **Prieiga:** jei serveris į scripto komandą atsako „Tokios komandos nėra“, nustatoma `prieiga.klaida` – veiksmas
  turi sustoti ir parašyti, kuriai komandai trūksta prieigos.
- **Serverio langai** renkant duomenis perimami `onShowDialog` hook'e ir nerodomi (kai `nust.slepti`), surinktos
  chato eilutės paslepiamos `return false`.
- **Dev režimas** (`nust.dev`): kiekviena funkcija, kuri kreipiasi į serverį, turi atsitiktinių / pavyzdinių duomenų
  variantą ir nieko nesiunčia. Duomenims naudoti `VARDAI` / `PAVARDES`.
- Pranešimai: `pranesimas(t)`, `klaida(t)`, `statusoIrasas(t, tipas)` – rodomi skiltyje „Statusas“ (ir chate, jei
  įjungta). Derinimo žurnalas – `derinimas.rasyti(t)`.
- Nauji nustatymai – į `NUMATYTI_NUSTATYMAI` su komentaru; UI – `zymimasis`, `slankiklisInt`, `slankiklisFloat`.
  Teksto nustatymai turi savo `new.char` laukus.

## Serverio ypatumai

- Įvedimo laukas (dialogai, `/dzinute` eilutės) – **daugiausia 128 simboliai cp1257**, su spalvų kodais. Ilgesnę
  eilutę serveris ištrina.
- Serveris simbolį `'` išsaugo kaip `\'`. Sumose naudoti tašką: `300.000€`.
- Chato eilutė gali būti nukirpta (~143 simb.); pilnas tekstas – serverio lange, jei toks ateina.
- Datos komandose – `MMMM-MM-DD`. `datosLaikas()` grąžina dienos vidurdienį (dėl vasaros laiko).

## Patikrinimas prieš commit'ą

1. `texluac -p FAILAS.lua` – sintaksė.
2. Lokalių skaičius ir globalų sąrašas (komandos aukščiau).
3. Nauja logika (parseriai, skaičiavimai, langų eiga) – atskiras `texlua` testas: išsikirpti skiltį iš scripto,
   pakeisti MoonLoader funkcijas stub'ais (`sampSendChat`, `wait`, `lua_thread.create`, `u8`...) ir imituoti serverį
   pavyzdinėmis eilutėmis. Pavyzdžius imti iš savininko ekrano nuotraukų / pateiktų eilučių.
4. Žaidime testuoja savininkas – atsakyme visada pasakyti, kas tikrinta tik simuliacija.

## Ko nedaryti

- Nekeisti kito scripto, jei užduotis apie šį (Prekeivių meniu ir DPKT meniu – atskiri projektai, atskiri repo).
- Nedaryti flood'o, netikrų žaidėjų, botų ar serverio anti-cheat apėjimo funkcijų.
- Neįkelti asmeninių duomenų (el. pašto ir pan.) į repo ar išorines paslaugas.
