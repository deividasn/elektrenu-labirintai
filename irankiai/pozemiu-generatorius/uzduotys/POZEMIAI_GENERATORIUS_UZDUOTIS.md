# Užduotis: „Požemių generatorius“ → Elektrėnų požemiai (three.js, vaikų 1.2.x ir 18+ 2.2.x)

2026-12-02. Deividas: „į Požemius ir Labirintus“. Generatorius paruoštas ir patikrintas – liko įdėti į žaidimą.
Įdėjimas **nepadarytas**, nes šioje sesijoje nebuvo naujausio Požemių kodo (1.2.0 `grafika120` liko kitos sesijos diske `/home/claude/pozemiai3`; Drive yra tik senesnis `pozemiai3_222.bundle` 2026-11-19).

## Kur generatorius
- Repo `deividasn/elektrenu-labirintai`, katalogas `irankiai/pozemiu-generatorius/` (`generatorius.js`, `generatorius.gd`, `README.md`, testai, MIT licencija).
- Peržiūra: https://claude.ai/artifact/X3kttMywABsoN9R2ymrgdn
- Projekto dokumentas: `claude/POZEMIU_GENERATORIUS.md`.

## Ką padaryti (vykdo Opus agentas su `pozemiai3` kodu)
Naujas režimas **„Nepažinti požemiai“** (darbinis pavadinimas) – kampanijos žemėlapyje atsiranda po 7 lygio arba kaip atskira kortelė meniu. Kiekvieną kartą – naujas požemis; mygtukas „Dienos požemis“ (`dienosSeka()` – visiems tą dieną vienodas, rekordas atskirai).

1. Nukopijuoti `generatorius.js` + licenciją į `src/logika/generatorius/`. Nekeisti algoritmo (kitaip nebesutaps su Godot).
2. `src/logika/lygis_is_generatoriaus.js`: generatoriaus rezultatas → Požemių lygio duomenys (tas pats formatas, kaip ranka padarytų lygių):
   - `SIENA` → tvirta uola (nekasama); `TUSCIA` (už požemio) → minkšta žemė (kasama) – žaidėjas gali kastis savo kelią;
   - `GRINDYS` kambariuose ir koridoriuose → iš anksto iškasti, neužimti langeliai (urvai); `BALA` → lava (`lava` tema) / vanduo (`samanos`) – kaukai ant vandens nestovi (Deivido taisyklė);
   - **įėjimas** → žaidėjo Aukuras (požemio širdis – lavos vartų modelis) ir Padavimų vartai (akmeninis portalas) šalia;
   - **bosas** → kryžiuočių tvirtovė (Komtūras arba Didysis magistras, pagal sunkumą); **elitas** → riteriai; **kova** `spawns` pagal `tier`: 1 knechtas, 2 arbaletininkas / vienuolis, 3 riteris;
   - **lobis** → Stebuklinga skrynia + aukso gyslos sienose aplink; **aukuras** → legenda arba „Pasiimk draugą“ (įkalintas draugas);
   - `torches` → sieniniai deglai; `props` – tik tie, kuriems Požemiai turi modelius (kolonos, kapai → Prosenelių kalnelio dekoracijos, laužai), kiti praleidžiami.
3. Dydis: Požemių žemėlapis turi tilpti į dabartinę ribą. Parinkti `kambariai` taip, kad `W,H` ≤ dabartinio didžiausio lygio (pasimatuoti; vidurkiai: 8 kamb. ≈ 56×55, 14 ≈ 70×66 plytelių). Jei per didelis – kitas `seka` (deterministiškai: `seka+1`).
4. Tema pagal Požemių temas: `lava` (lavos kambariai), `katakombos` (Prosenelių kalnelis), `ledas` (Šerkšno spąstai), `ola` – įprasta.
5. Žvaigždutės: ★ nugalėjai bosą, ★★ Aukuras nenusilpo per pusę, ★★★ visi lobiai + aukurai.
6. **18+ šakoje** – tas pats, tik kraupūs modeliai ir 18+ pavadinimai; šeimos monstrų nėra.
7. Testai: `node tests/sim.mjs --generatorius --seka=1..20` – boto žaidimas laimi bent 18 iš 20; Playwright PC 1366×768 ir telefonas 390×844 – JS klaidų 0; seni lygiai nepasikeitę.
8. Versija: vaikams 1.3.0, 18+ 2.3.0; diegimo ZIP kaip anksčiau (`ATNAUJINTI-POZEMIAI.bat`).

## Godot (kai bus perkėlimas)
`generatorius.gd` jau paruoštas ir duoda tą patį požemį – Godot versijoje tas pats žemėlapis su ta pačia sėkla.
