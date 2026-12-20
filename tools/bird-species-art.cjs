// Original bird illustrations. Run from any directory with the existing sharp
// dependency in pranidoctor-web. Output is shared by the two Flutter apps.
const fs = require('node:fs');
const path = require('node:path');
const { createRequire } = require('node:module');
const sharp = createRequire(path.resolve(__dirname, '../../pranidoctor-web/package.json'))('sharp');

// Body, light plumage, wing, accent and bird shape.
const birds = {
  budgerigar: ['#80b83f','#e3d758','#4c893d','#285b8a','budgie'],
  cockatiel: ['#929ba0','#edcf69','#596670','#e17c3e','crest'],
  ringneck: ['#83b942','#b0d359','#57943e','#b9564c','parakeet'],
  alexandrine: ['#77ad44','#a0c855','#4a853e','#a44749','parakeet'],
  blue_gold_macaw: ['#247db5','#e8bb42','#206793','#438842','macaw'],
  scarlet_macaw: ['#c94137','#e3bb46','#b33633','#377db1','macaw'],
  green_wing_macaw: ['#a93633','#d6a746','#478647','#276e9d','macaw'],
  hyacinth_macaw: ['#23599c','#3776bb','#1e467d','#e4b636','macaw'],
  african_grey: ['#858e95','#b8bdc0','#68747e','#b63c40','parrot'],
  peach_lovebird: ['#77ad46','#e7a36f','#529044','#d76d50','lovebird'],
  fischer_lovebird: ['#83b445','#e7a544','#5d963e','#e47838','lovebird'],
  sun_conure: ['#eaa735','#f2c341','#77a842','#dd6831','parakeet'],
  green_cheek_conure: ['#588c4d','#b6a58b','#428b57','#a44243','parakeet'],
  sulphur_cockatoo: ['#e9e5d4','#f4eedd','#c9c9b8','#e5b52d','crest'],
  blue_fronted_amazon: ['#569746','#86af49','#43834a','#467cb4','parrot'],
  rainbow_lorikeet: ['#3477a6','#638eaf','#509749','#e77b35','parakeet'],
  eastern_rosella: ['#c63d35','#e1bf43','#477eae','#4a8c45','parakeet'],
  common_myna: ['#765445','#4a3933','#5a453b','#d7a13c','myna'],
  hill_myna: ['#393e42','#4d5553','#2d3438','#e8ad37','myna'],
  rock_pigeon: ['#8993a0','#aab1b8','#697681','#43867b','pigeon'],
  zebra_finch: ['#8b9291','#d1bc9f','#777b77','#db7745','finch'],
  gouldian_finch: ['#78a64c','#e6c547','#548c48','#a05594','finch'],
  society_finch: ['#9b7358','#d6b58c','#765845','#b29270','finch'],
  java_sparrow: ['#828e9b','#c2b4b3','#697784','#e58487','finch'],
  canary: ['#e6c943','#f2d96c','#c9aa35','#d79d3d','finch'],
};

const ellipse = (x,y,rx,ry,fill,extra='') => '<ellipse cx="'+x+'" cy="'+y+'" rx="'+rx+'" ry="'+ry+'" fill="'+fill+'" '+extra+'/>';
const pathShape = (d,fill,extra='') => '<path d="'+d+'" fill="'+fill+'" '+extra+'/>';
const stroke = (d,color,width=1.4) => pathShape(d,'none','stroke="'+color+'" stroke-width="'+width+'" stroke-linecap="round" stroke-linejoin="round"');
function artwork([body,light,wing,accent,shape], name) {
  const parrot = ['budgie','crest','parakeet','macaw','parrot','lovebird'].includes(shape);
  const longTail = ['macaw','parakeet','budgie','pigeon'].includes(shape);
  const small = shape === 'finch' || shape === 'lovebird';
  const headX = small ? 75 : 78;
  let art = ellipse(60,56,47,45,'#e5ebe2') +
    ellipse(60,100,37,3,'#45634f','opacity=".15"') +
    stroke('M19 91 Q50 87 100 91','#98754f',3.3);
  art += shape === 'macaw'
    ? pathShape('M48 65 Q39 83 13 103 Q34 98 58 76 L65 68Z',wing) +
      pathShape('M50 71 Q39 87 19 101 Q41 92 59 75Z',body) +
      stroke('M49 77 Q38 91 25 99',accent,1.3)
    : shape === 'parakeet'
    ? pathShape('M46 66 Q34 87 17 101 Q35 97 55 79 L62 71Z',wing) +
      pathShape('M49 72 L24 99 Q44 89 58 76Z',body)
    : longTail
    ? pathShape('M46 66 Q37 84 20 98 Q36 97 54 80 L62 71Z',wing) +
      pathShape('M49 72 L28 97 Q43 91 58 76Z',body)
    : pathShape('M46 66 L28 82 Q39 85 55 76Z',wing);
  art += ellipse(60,61,small?23:26,small?25:30,body,'transform="rotate(22 60 61)"') +
    pathShape('M63 48 Q84 51 78 70 Q72 82 57 83 Q69 70 63 48Z',light);
  if (shape === 'pigeon') art += pathShape('M64 46 Q80 44 83 55 Q76 64 64 65Z',accent);
  art += ellipse(headX,39,small?17:20,small?17:20,body);
  if (shape === 'crest') {
    art += pathShape('M63 25 Q62 17 69 8 Q67 19 74 23 Q75 14 82 8 Q77 20 80 25 Q71 31 63 25Z',light);
    art += ellipse(82,46,6,6,accent);
  } else if (shape === 'macaw') {
    art += pathShape('M76 48 Q91 47 86 63 Q82 78 64 83 Q74 66 69 53Z',light);
    art += pathShape('M78 27 Q94 30 95 43 Q92 55 81 55 Q74 51 72 42Z',
      name === 'hyacinth_macaw' ? accent : '#f1e8d4');
    art += stroke('M76 44 Q83 46 89 44 M77 48 Q84 50 89 47','#605447',1);
  } else if (shape === 'myna') {
    art += ellipse(86,42,8,6,accent);
  } else if (shape === 'lovebird') {
    art += pathShape('M66 28 Q86 22 91 40 Q89 54 76 54 Q65 48 66 28Z',light);
  } else if (name === 'rainbow_lorikeet') {
    art += pathShape('M69 50 Q87 48 82 64 Q77 72 68 75Z',accent);
  } else if (name === 'gouldian_finch') {
    art += ellipse(78,38,18,17,'#ba4844') + pathShape('M69 52 Q84 55 76 73 Q67 74 62 66Z',accent);
  } else if (name === 'zebra_finch') {
    art += ellipse(82,46,6,7,accent) + stroke('M70 48 L77 51 M68 51 L75 54','#57443b',1);
  } else if (name === 'java_sparrow') {
    art += pathShape('M63 30 Q69 21 82 21 Q97 29 96 39 Q84 33 76 45Z','#434d59');
    art += ellipse(79,44,8,6,'#eee5df');
  }
  if (name === 'ringneck' || name === 'alexandrine') {
    art += stroke('M66 46 Q74 56 84 53','#384a32',2);
    if (name === 'alexandrine') art += ellipse(54,55,6,4,accent);
  }
  if (shape === 'budgie') {
    for (let i=0;i<4;i++) art += stroke('M'+(62+i*4)+' 29 q2 2 4 0','#465e39',1);
  }
  art += parrot
    ? pathShape('M91 38 Q104 39 100 49 Q96 53 92 53 Q96 47 89 45Z', shape === 'macaw' ? '#42474b' : '#d59b50')
    : pathShape('M92 39 L104 44 L92 48Z',accent);
  art += ellipse(86,36,3.5,4,'#333a36') + ellipse(85,35,1,1,'#fff');
  art += pathShape('M44 49 Q62 43 70 58 Q72 70 52 79 Q43 78 38 72Z',wing) +
    stroke('M45 64 Q55 70 63 62 M43 69 Q53 75 60 69',body,1.5);
  if (shape === 'pigeon') art += stroke('M45 58 Q54 66 66 59 M42 64 Q52 72 63 66','#475762',2.4);
  if (shape === 'macaw') {
    const flight = ['blue_gold_macaw','hyacinth_macaw'].includes(name) ? wing : accent;
    art += pathShape('M41 65 Q54 72 68 59 Q66 74 51 80 L37 87Z',flight) +
      stroke('M43 72 Q55 77 64 68 M40 78 Q51 81 59 75',wing,1.3);
  }
  if (name === 'african_grey') art += pathShape('M44 77 L30 96 Q39 96 52 80Z',accent);
  if (shape === 'budgie') {
    for (let i=0;i<3;i++) art += stroke('M'+(45+i*5)+' 54 q1 4 4 5','#344e37',1.4);
  }
  art += stroke('M57 84 L55 90 l-5 2 M68 82 L68 90 l5 2','#76583f',1.8);
  return '<svg xmlns="http://www.w3.org/2000/svg" width="240" height="220" viewBox="0 0 120 110">'+art+'</svg>';
}

async function main() {
  const dirs = ['app-user', 'app-partner'].map(app => path.resolve(__dirname, '../../', app, 'assets/images/animals'));
  for (const dir of dirs) fs.mkdirSync(dir, { recursive: true });
  for (const [name, palette] of Object.entries(birds)) {
    const png = await sharp(Buffer.from(artwork(palette, name))).png().toBuffer();
    for (const dir of dirs) fs.writeFileSync(path.join(dir, 'bird_'+name+'.png'), png);
  }
  if (process.argv.includes('--preview')) {
    const tiles = await Promise.all(Object.entries(birds).map(async ([name, palette], index) => ({
      input: await sharp(Buffer.from(artwork(palette, name))).resize(150, 138).png().toBuffer(),
      left: (index % 5) * 150, top: Math.floor(index / 5) * 138,
    })));
    await sharp({ create: { width: 750, height: Math.ceil(tiles.length / 5) * 138,
      channels: 4, background: '#f5f7f3' } }).composite(tiles).png()
      .toFile(path.resolve(__dirname, '../../reports/bird-art-preview.png'));
  }
}
main().catch(error => { console.error(error); process.exitCode = 1; });
