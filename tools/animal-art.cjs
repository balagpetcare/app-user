// Original vector artwork for the service picker. Render with an installed sharp.
// Run from the workspace: node app-user/tools/animal-art.cjs
const fs = require('node:fs');
const path = require('node:path');
const { createRequire } = require('node:module');
const sharp = createRequire(path.resolve(__dirname, '../../pranidoctor-web/package.json'))('sharp');
const out = path.resolve(__dirname, '../assets/images/animals');
fs.mkdirSync(out, { recursive: true });
const ink = '#33433e';
const e = (x,y,rx,ry,c,extra='') => `<ellipse cx="${x}" cy="${y}" rx="${rx}" ry="${ry}" fill="${c}" ${extra}/>`;
const p = (d,c,extra='') => `<path d="${d}" fill="${c}" ${extra}/>`;
const line = (d,c=ink,w=2.5) => p(d,'none',`stroke="${c}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round"`);
const eye = (x,y) => e(x,y,3.2,4,ink)+e(x-1,y-1.5,1,1,'#fff');
const bg = c => e(60,59,45,45,c)+e(60,96,32,4,'#466c57','opacity=".13"');
const face = (c, muzzle) => e(60,59,29,31,c)+e(60,76,23,15,muzzle)+eye(48,56)+eye(72,56);
const art = {
  cow: bg('#dcebe1')+p('M39 36 Q24 30 28 18 Q36 30 46 30 M81 36 Q96 30 92 18 Q84 30 74 30','#b89569')+
    e(28,46,13,8,'#e5c4a3')+e(92,46,13,8,'#e5c4a3')+face('#f6eee0','#dca89d')+
    p('M43 35 Q57 25 64 31 L57 48 Q44 52 38 43Z',ink)+e(52,76,2.3,2,ink)+e(68,76,2.3,2,ink),
  goat: bg('#e4e9dc')+p('M42 38 Q30 25 39 13 Q39 27 50 33 M70 33 Q81 25 81 13 Q90 25 78 38','#a88b64')+
    e(29,48,13,6,'#c4ab87')+e(91,48,13,6,'#c4ab87')+
    p('M52 79 L60 98 L69 79Z','#a38768')+face('#d8c5a7','#eee0c5')+e(55,75,2,2,ink)+e(65,75,2,2,ink),
  chicken: bg('#f2e7d3')+p('M43 39 Q35 22 46 24 Q49 12 56 25 Q65 13 68 27 Q80 21 77 40Z','#c75d4e')+
    e(60,60,28,31,'#f2d69a')+e(65,82,8,10,'#c75d4e')+eye(48,55)+eye(72,55)+p('M51 65 L60 74 L69 65Z','#c98836'),
  duck: bg('#dcebe8')+e(60,61,30,31,'#b7d1c4')+p('M32 52 Q37 27 62 27 Q86 29 89 53 Q67 42 32 52Z','#407965')+
    eye(46,54)+eye(74,54)+p('M43 65 Q60 57 77 65 L73 75 Q60 82 47 75Z','#d8a34d')+line('M48 70 Q60 74 72 70','#9d6d32',1.5),
  dog: bg('#e9e4d7')+e(31,54,13,25,'#795540')+e(89,54,13,25,'#795540')+
    face('#bb8b5d','#f1d7ae')+p('M53 69 Q60 65 67 69 Q66 75 60 77 Q54 75 53 69Z',ink)+
    line('M60 77 Q60 83 54 84 M60 77 Q60 83 66 84'),
  cat: bg('#e7e3ec')+p('M31 46 L32 20 L51 33 L69 33 L88 20 L89 47Z','#b38c68')+
    p('M36 37 L36 26 L46 34 M74 34 L84 26 L84 37','#d6a3a1')+face('#c6a17b','#f0d7bd')+
    p('M55 68 L65 68 L60 73Z','#af7770')+line('M60 73 Q54 80 50 75 M60 73 Q66 80 70 75')+
    line('M39 68 L23 65 M39 73 L22 75 M81 68 L97 65 M81 73 L98 75',ink,1.5),
  rabbit: bg('#e7e8df')+e(48,30,9,22,'#c7b6a0','transform="rotate(-13 48 30)"')+
    e(72,30,9,22,'#c7b6a0','transform="rotate(13 72 30)"')+e(48,29,4,15,'#d9a6a1','transform="rotate(-13 48 29)"')+
    e(72,29,4,15,'#d9a6a1','transform="rotate(13 72 29)"')+e(60,68,29,25,'#d7c8b4')+
    e(49,77,10,8,'#efe3d2')+e(71,77,10,8,'#efe3d2')+eye(47,62)+eye(73,62)+p('M55 72 L65 72 L60 77Z','#a57572'),
  bird: bg('#dcebe1')+p('M36 72 L28 96 L49 80Z','#398672')+e(58,63,22,26,'#6aa58b')+
    e(67,43,19,18,'#86b99a')+p('M83 43 L95 48 L83 54Z','#d6a04d')+eye(73,40)+
    p('M44 56 Q70 59 64 78 Q48 77 42 67Z','#397f6d')+line('M52 85 L50 91 M64 85 L65 91',ink,2),
  reptile: bg('#e3ead8')+p('M24 85 Q40 96 55 79 Q66 68 68 52 Q71 37 84 39 Q94 41 97 52 Q99 61 86 65 L74 68 Q64 95 43 96 Q30 96 24 85Z','#71975e')+
    p('M48 76 L39 64 L47 66 L56 74 M68 63 L62 79 L70 79 L77 67','#577a48')+
    e(84,49,5,5,'#c8d88b')+eye(85,49)+line('M85 59 L96 57','#405d39',1.5),
  other_pet: bg('#e1e9e4')+e(60,62,16,14,'#709586','transform="rotate(-8 60 62)"')+
    e(36,45,8,11,'#709586','transform="rotate(-28 36 45)"')+e(51,35,8,11,'#709586','transform="rotate(-9 51 35)"')+
    e(70,35,8,11,'#709586','transform="rotate(9 70 35)"')+e(85,45,8,11,'#709586','transform="rotate(28 85 45)"')+
    p('M40 77 Q46 64 60 66 Q74 64 81 78 Q86 92 71 91 Q60 87 49 91 Q34 92 40 77Z','#709586'),
};
async function main() {
  for (const [name, body] of Object.entries(art)) {
    const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="120" height="110" viewBox="0 0 120 110">${body}</svg>`;
    fs.writeFileSync(path.join(out, name+'.svg'), svg);
    await sharp(Buffer.from(svg)).resize(240,220).png().toFile(path.join(out, name+'.png'));
  }
}
main().catch(e => { console.error(e); process.exitCode = 1; });
