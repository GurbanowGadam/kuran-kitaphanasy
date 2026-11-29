// Builds assets/namaz_wagtlary/hijri_umalqura.json: the Umm al-Qura month
// starts from ICU (Node.js Intl, calendar "islamic-umalqura"), as one start
// date plus month lengths ("0" = 29 days, "1" = 30 days).
//
//   node tools/namaz_wagtlary/build_hijri.mjs [firstYear] [lastYear]
import { writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const firstYear = Number(process.argv[2] ?? 1440);
const lastYear = Number(process.argv[3] ?? 1500);
const fmt = new Intl.DateTimeFormat('en-u-ca-islamic-umalqura', {
  year: 'numeric', month: 'numeric', day: 'numeric', timeZone: 'UTC',
});
const hijri = (ms) => {
  const p = Object.fromEntries(
    fmt.formatToParts(new Date(ms)).map((x) => [x.type, x.value]),
  );
  return [Number(p.relatedYear ?? p.year), Number(p.month), Number(p.day)];
};
const DAY = 86400000;
// Find 1 Muharram firstYear by walking from a safe Gregorian guess.
let t = Date.UTC(Math.floor((firstYear - 1) * 0.970229 + 621.5643) - 1, 0, 1);
for (;;) {
  const [y, m, d] = hijri(t);
  if (y === firstYear && m === 1 && d === 1) break;
  if (y > firstYear) throw new Error('missed start');
  t += DAY;
}
const start = new Date(t).toISOString().slice(0, 10);
let lengths = '';
let y = firstYear, m = 1, len = 0;
for (;;) {
  const [hy, hm, hd] = hijri(t);
  if (hd === 1 && len > 0) {
    if (len !== 29 && len !== 30) throw new Error(`bad month ${y}/${m}: ${len}`);
    lengths += len === 30 ? '1' : '0';
    len = 0;
    if (hy > lastYear) break;
    if (!(hy === y && hm === m + 1) && !(hy === y + 1 && hm === 1 && m === 12)) {
      throw new Error(`gap at ${hy}/${hm}`);
    }
    y = hy; m = hm;
  }
  len++;
  t += DAY;
}
const out = {
  format: 1,
  calendar: 'islamic-umalqura',
  source: `ICU ${process.versions.icu} via Node.js ${process.version} Intl`,
  firstYear,
  firstMonthStart: start,
  monthLengths: lengths,
};
const path = fileURLToPath(
  new URL('../../assets/namaz_wagtlary/hijri_umalqura.json', import.meta.url),
);
writeFileSync(path, JSON.stringify(out) + '\n');
console.log(`wrote ${path}: ${firstYear}-${lastYear}, ${lengths.length} months from ${start}`);
