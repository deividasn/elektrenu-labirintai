# Užduotis: „Požemių generatorius“ → Elektrėnų labirintai (lengva web + Godot)

2026-12-02. Deividas: „į Požemius ir Labirintus“. Generatorius paruoštas ir patikrintas – liko įdėti į žaidimą.
Įdėjimas **nepadarytas**: repo `elektrenu-labirintai` turi tik surinktus failus (lengva `index.html` suspausta, Godot – eksportas). Šaltiniai – Deivido PC: lengvos `labirintai_lengva/src` (paskutinis commit bbb62a2 / 2026-11-17 kamera) ir Godot 0.5.0 Ultra projektas (`Downloads\labirintai-0.5.0\`). Reikia, kad Deividas atsiųstų šaltinių ZIP (Žaibo paštu arba prisegtų pokalbyje).

## Kur generatorius
Repo `deividasn/elektrenu-labirintai`, katalogas `irankiai/pozemiu-generatorius/` (JS + GDScript, vienodi rezultatai), peržiūra https://claude.ai/artifact/X3kttMywABsoN9R2ymrgdn

## Ką padaryti
**6-asis labirintas „Požemių labirintas“** (kas kartą kitas) + „Dienos požemis“. Vaikams draugiška: priešų nėra.

Bendras atvaizdavimas (abiem versijoms):
- 1 plytelė = 1 labirinto langelis (≈2 m). `SIENA` → aukšta siena (požemyje su lubomis ir deglais, kaip 3 ir 5 labirintuose), `GRINDYS` → grindys, `BALA` → balos su kaustikomis (nevaikščiojamos, kolizija), `lakeMask` → ledas (slidu, kaip Ledo rūmuose).
- **įėjimas** → startas (durys); **bosas** → prizas (pinigai + bilietas užtvankai), šviesos stulpas; **lobis** → monetų krūvelės / skrynia (+ monetos); **aukuras** → kompaso dalis arba „žemėlapio akmuo“, atidengiantis dalį mini žemėlapio; **elitas / kova `spawns`** → gyvūnėliai (žiurkės, šikšnosparniai, vabalai pagal temą), ne priešai.
- `torches` → deglai / lempos (Ultra – šešėlius meta 6 artimiausi, kaip dabar); `props` → esamos temų dekoracijos (kolonos, kapai → katakombų statinės / amforos, varvekliai, samanos ir šaknys, žvakės).
- Tema: `ledas` (Ledo rūmai), `katakombos` (Katakombos), `samanos` (Nendrynas), `ola` (Tuneliai); pasirinkimas meniu arba atsitiktinai iš sėklos.
- Dydis: `kambariai` 10–14 (≈60–70 plytelių pusė); kilpos 0.25 (pagal `LABIRINTU_TYRIMAS.md` – šiek tiek ratų, bet akligatviai lieka).
- Žvaigždutės pagal laiką (kaip kituose); prizas pirmą kartą per dieną – pilnas, kartojant ¼.

**Lengva versija (JS, be bibliotekų):** įdėti `generatorius.js` į `src/`, naujas `src/pozemis.js` sukuria tą pačią pasaulio struktūrą kaip `maze.js` (sienų blokai, grindys, šviestuvai). Surinkimas `node build.mjs`; dydis turi išlikti mažas (+~34 KB, gzip ~9 KB).

**Godot:** `generatorius.gd` → `res://labirintai/pozemiu_generatorius.gd` (class_name `PozemiuGeneratorius`); `labirintas.gd` papildyti šaka, kuri vietoj DFS tinklelio ima generatoriaus `grid`. Generavimas ~60 ms – daryti krovimo metu.

**Testai:** `--lab-testas` papildyti: 6-as labirintas 40 sėklų – robotas nueina nuo įėjimo iki prizo, siena nepralendama, kamera žemiau sienų; lengvoje – Playwright 20 sėklų, konsolė be klaidų. Versija 0.6.0, APK versijos kodas +1, tas pats raktas.
