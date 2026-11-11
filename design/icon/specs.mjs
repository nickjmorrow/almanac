// Almanac icon concepts, rendered with the icon-design skill's generator.
const {icon} = await import(`${process.env.HOME}/.claude/skills/icon-design/references/glass.mjs`);
import fs from 'fs';
const W='#fff', K='#000';
const rnd=(w)=>`stroke="#fff" stroke-width="${w}" stroke-linejoin="round" stroke-linecap="round"`;
// A calendar page: header band, a gap, the body, and two binder tabs over the top edge.
const page = `<rect x="44" y="56" width="168" height="162" rx="34" fill="${W}"/>
  <rect x="34" y="92" width="188" height="11" fill="${K}"/>
  <rect x="80" y="34" width="24" height="44" rx="12" fill="${W}"/><rect x="152" y="34" width="24" height="44" rx="12" fill="${W}"/>`;
const moonCut = `<circle cx="128" cy="160" r="42" fill="${K}"/><circle cx="149" cy="145" r="36" fill="${W}"/>`;
export const specs = [
  {id:'night-page-3', name:'Almanac', tile:['#6E70F5','#2E2A9E'], layers:[
    {kind:'white', y:[34,218], mask: page + moonCut}]},
  {id:'almanac', name:'Almanac', tile:['#3C3C42','#18181B'], layers:[
    {kind:'color', c:['#F3D98A','#C2A453'], y:[34,218], mask: page + moonCut}]},
  {id:'moon-over-page-2', name:'Almanac', tile:['#6E70F5','#2E2A9E'], layers:[
    {kind:'white', alpha:.55, bottom:.6, shadow:false, y:[44,190], mask:`<rect x="46" y="62" width="128" height="126" rx="28" fill="${W}"/><rect x="36" y="92" width="148" height="9" fill="${K}"/>
      <rect x="74" y="42" width="20" height="36" rx="10" fill="${W}"/><rect x="126" y="42" width="20" height="36" rx="10" fill="${W}"/>`},
    {kind:'white', y:[96,214], mask:`<circle cx="156" cy="156" r="58" fill="${W}"/><circle cx="182" cy="134" r="50" fill="${K}"/>`},
    {kind:'color', c:['#FFF1A8','#FFC93C'], y:[96,138], mask:`<path d="M196 96c3 15 8 20 22 24-14 4-19 9-22 24-3-15-8-20-22-24 14-4 19-9 22-24z" fill="${W}" ${rnd(5)}/>`}]},
];
for (const s of specs) fs.writeFileSync(`${s.id}.svg`, icon(s, 'flat'));
console.log(specs.map(s => s.id + '.svg').join(' '));
