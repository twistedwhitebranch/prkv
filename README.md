# Prekeivių meniu

MoonLoader scriptas (SA-MP) prekeivių darbui prižiūrėti. Autorius: Dex.

- `prekeiviai.lua` – pats scriptas (dėti į `moonloader` aplanką), atidaromas `/pm`.
- `version.json` – dabartinė versija; pagal ją scriptas žaidime atsinaujina pats.
- `versijos.json` ir `versijos/` – visų versijų archyvas (`/pmversija`).
- `prekeiviai_pakeitimai.md` – pakeitimų istorija.

Kaip išleisti naują versiją: pakeisti `script_version` ir įrašą „Pakeitimai“ skiltyje `prekeiviai.lua`,
įdėti kopiją į `versijos/` ir įrašą į `versijos.json`, įkelti `prekeiviai.lua` ir tada pakeisti `version.json`
į tą pačią versiją.
