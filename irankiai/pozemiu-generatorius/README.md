# Požemių generatorius 0.1.0

Bendras procedūrinių požemių generatorius Deivido žaidimams: **Elektrėnų požemiai**, **Elektrėnų labirintai**, vėliau ir Gelmėms (ralis) ar Pelenų bunkeriams.
Dvi vienodos versijos: `generatorius.js` (naršyklė, three.js žaidimai) ir `generatorius.gd` (Godot 4.6). **Ta pati sėkla duoda tą patį požemį abiejose versijose** (patikrinta 600 požemių: tinklelis, įėjimas, bosas, padarai, dekoracijos ir pavadinimas sutampa).

Pagrindas: „Dungeon Forge“ (https://github.com/majidmanzarpour/threejs-procedural-dungeon, MIT, © 2026 Majid Manzarpour) – paimta tik generavimo logika be three.js. Licencija: `LICENSE_dungeon_forge.txt` (laikyti šalia).
Peržiūra telefone: https://claude.ai/artifact/X3kttMywABsoN9R2ymrgdn

## Kaip veikia
1. Išbarsto N kambarių (maži, vidutiniai, dideli; stačiakampiai, ovalūs, aštuoniakampiai) ir atstumia, kad nepersidengtų.
2. Sujungia centrus Delaunay trianguliacija → minimalus jungiamasis medis → kelios kilpos (ratai).
3. Rolės pagal kritinį kelią: didžiausias kambarys – **bosas**, toliausias akligatvis – **įėjimas**; giliausi akligatviai – **lobis** (iki 4); 2 **elito** kambariai kelyje prieš bosą; 2 **aukurai** (šventyklos) šalia kelio; kiti – **kova**. Sunkumas 0–1 auga tolstant nuo įėjimo.
4. Iškerta kambarius ir koridorius į plytelių tinklelį (kritinis kelias 3 pločio, kiti 2, į lobį kartais 1), apveda sienomis.
5. BFS patikra: visos grindys pasiekiamos iš įėjimo (kitaip – nauja sėkla, iki 5 kartų).
6. Dekoracijos (tik duomenys): kolonos, kapai, sarkofagai, žvakės, skrynios, aukuro kristalas, boso kristalas ir laužai, vėliavos, deglai ant sienų, šiukšlės, temos dalykai (lavos balos ir įtrūkimai, ledo ežerai ir varvekliai, samanos ir šaknys, kaulai). Padarų vietos su lygiu 1–3.

## API
```js
import { generuoti, dienosSeka, kontrSuma, iTeksta, TUSCIA, GRINDYS, SIENA, BALA } from './generatorius.js';
const d = generuoti({ seka: 12345, kambariai: 24, kilpos: 0.18, dekoras: 1, tema: 'lava' });
```
```gdscript
var d := PozemiuGeneratorius.generuoti({"seka": 12345, "kambariai": 24, "kilpos": 0.18, "dekoras": 1.0, "tema": "lava"})
```
| Parametras | Numatyta | Pastaba |
|---|---|---|
| `seka` | 1 | uint32; `dienosSeka()` / `dienos_seka()` = YYYYMMDD – „dienos požemis“ visiems vienodas |
| `kambariai` | 24 | 6–60. Vidutiniškai: 8 kamb. ≈ 56×55 plytelių, 14 ≈ 70×66, 24 ≈ 86×85, 48 ≈ 119×118 (su 5 plytelių kraštu) |
| `kilpos` | 0.18 | 0 – medis (daug akligatvių), 0.5 – daug ratų |
| `dekoras` | 1 | 0–2 |
| `tema` | `ola` | `ola`, `lava`, `ledas`, `katakombos`, `samanos` |

Rezultatas `d`:
- `W`, `H`; `grid[y*W+x]`: 0 tuščia (už požemio), 1 grindys, 2 siena, 3 bala (lava / vanduo / pelkė – nevaikščiojama).
- `roomId[i]` (−1 koridorius / siena), `corridor[i]`, `doorway[i]` (koridoriaus langelis prie kambario), `lakeMask[i]` (ledo ežeras – vaikščiojama), `bfs[i]` (žingsniai nuo įėjimo), `maxBfs`.
- `rooms[]`: `id, cx, cy, w, h, shape, type` (`iejimas|kova|elitas|lobis|aukuras|bosas`), `depth`, `difficulty`, `degree`, `lake`, `grave`.
- `edges[]`: `a, b, isLoop, isCritical`; `entrance`, `boss`, `maxDepth`.
- `spawns[]`: `x, y, tier (1–3), roomId`; `torches[]`: `x, y, dx, dy` (siena ir kryptis į grindis); `arches[]`: durų angos; `pools[]`.
- `props[]`: `kind, x, y, rot, scale, roomId` (+ `dx, dy` sieninėms). Rūšys: `ring, bossCrystal, brazier, chest, shrineCrystal, pillar, grave, sarco, candle, debris, icicle, shardIce, roots, moss, bones, crack, banner`.
- `name` (pvz. „Žarijų Pastrėvio krosnis“), `stats`.

Greitis: JS ~2–3 ms vienam požemiui (24 kambariai), GDScript ~60 ms – generuoti vieną kartą lygio pradžioje (arba gijoje).

## Testai
- `node testas.mjs` – 3 000 požemių (5 temos × 3 dydžiai × 200 sėklų): visi validūs, visos grindys pasiekiamos, 1 įėjimas, 1 bosas, lobis yra, deterministiška.
- Sutapimas su Godot: `node js_atskaita.mjs > js.txt`, tada Godot projekte su `generatorius.gd`:
  `godot --headless --path <proj> --script res://testas_godot.gd -- gd.txt` ir `diff js.txt gd.txt` – turi būti tuščia.

## Svarbu keičiant
Bet kuris pakeitimas – **abiejuose failuose vienodai**, tada sutapimo testas. Atsitiktinių skaičių eilė turi likti ta pati (net papildomas `rng` kvietimas sugadina sutapimą). JS `Math.round` ≠ Godot `round` – naudoti `_jsround`; rūšiavimas – stabilus (`_stable_sort`).
