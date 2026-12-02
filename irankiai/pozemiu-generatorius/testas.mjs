// Testas: node testas.mjs  – 5 temos × 200 sėklų × 3 dydžiai
import { generuoti, kontrSuma, TEMU_RAKTAI, GRINDYS } from './generatorius.js';

let klaidu = 0, viso = 0, laikas = 0;
const blogai = (m) => { klaidu++; if (klaidu < 20) console.log('KLAIDA', m); };

for (const tema of TEMU_RAKTAI) {
  for (const kambariai of [8, 24, 48]) {
    for (let s = 1; s <= 200; s++) {
      const p = { seka: s * 7919, kambariai, tema };
      const d = generuoti(p);
      viso++; laikas += d.stats.genMs;
      const k = `${tema}/${kambariai}/${p.seka}`;
      if (!d.valid) blogai(`${k}: nevalidus`);
      if (d.stats.reach !== d.stats.floorTiles) blogai(`${k}: ne visos grindys pasiekiamos`);
      if (d.entrance === d.boss) blogai(`${k}: įėjimas = bosas`);
      const rol = d.rooms.map(r => r.type);
      if (rol.filter(r => r === 'bosas').length !== 1) blogai(`${k}: ne vienas bosas`);
      if (rol.filter(r => r === 'iejimas').length !== 1) blogai(`${k}: ne vienas įėjimas`);
      if (kambariai >= 24 && !rol.includes('lobis')) blogai(`${k}: nėra lobio`);
      const E = d.rooms[d.entrance];
      if (d.grid[E.cy * d.W + E.cx] !== GRINDYS) blogai(`${k}: įėjimo centras ne grindys`);
      if (d.bfs[d.rooms[d.boss].cy * d.W + d.rooms[d.boss].cx] < 0) blogai(`${k}: boso nepasiekti`);
      // determinizmas
      if (s % 20 === 0 && kontrSuma(generuoti(p)) !== kontrSuma(d)) blogai(`${k}: nedeterministinis`);
    }
  }
}
console.log(`Patikrinta ${viso} požemių, klaidų ${klaidu}, vid. ${(laikas / viso).toFixed(1)} ms`);
process.exit(klaidu ? 1 : 0);
