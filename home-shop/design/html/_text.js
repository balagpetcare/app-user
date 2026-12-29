// Prints the design markup of one HTML screen as flat text, so a page implementation can be
// checked against the copy and the order of its blocks without opening a browser.
// Run: node home-shop/design/html/_text.js S01-shop-home.html [chars]
const fs = require('fs');
const path = require('path');

const file = process.argv[2];
const limit = Number(process.argv[3] || 4000);
const source = fs.readFileSync(path.join(__dirname, file), 'utf8');
const match = source.match(/<template id="screen">([\s\S]*?)<\/template>/);
const body = match ? match[1] : source;
const text = body
  .replace(/<script[\s\S]*?<\/script>/g, ' ')
  .replace(/<style[\s\S]*?<\/style>/g, ' ')
  .replace(/<[^>]+>/g, '\n')
  .split('\n')
  .map((line) => line.trim())
  .filter((line) => line.length > 0)
  .join(' | ');
process.stdout.write(text.slice(0, limit) + '\n');
