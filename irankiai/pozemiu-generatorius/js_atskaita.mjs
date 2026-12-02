import { generuoti, kontrSuma } from './generatorius.js';
const out=[];
for (const tema of ['ola','lava','ledas','katakombos','samanos']) for (const k of [8,24,48]) for (let s=1;s<=40;s++){
  const d=generuoti({seka:s*7919,kambariai:k,tema});
  out.push(`${tema} ${k} ${s*7919} ${kontrSuma(d)} ${d.W} ${d.H} ${d.entrance} ${d.boss} ${d.props.length*1000+d.spawns.length} ${d.name}`);
}
process.stdout.write(out.join('\n')+'\n');
