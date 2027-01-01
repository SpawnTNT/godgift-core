// L'épreuve, toutes les heures sur GitHub (godgift-core, .github/workflows/forge.yml) : rejoue les attaques écrites sur le réseau, contrôle que la forge voit encore ses sabotages, puis attaque au hasard.
// Ce fichier et ses journaux sont publics : une attaque qui perce n'y est que comptée, jamais montrée ni désignée. La graine du hasard se retrouve chez nous par l'heure.
// Usage : node epreuve.mjs <reseau.json> <forge.json> [attaques au hasard]     Aucun jeton, aucune clé, aucun texte exécuté : seulement des nombres.
import { readFileSync, writeFileSync } from 'node:fs'; import { piece, lire, ecrire, jouer, chercher, SABOTAGES, NOM, VERSION } from './garde.mjs';
const [, , R, F, N = 40000] = process.argv, json = f => { try { return JSON.parse(readFileSync(f, 'utf8')); } catch { return null; } }, d = json(R), avant = json(F) || {}, A = await piece(), sujet = `Pièce : ${NOM}`;
const memes = avant.nom === NOM && avant.version === VERSION ? avant : {}, attaques = { ...(memes.attaques || {}) };
for (const m of [...((d && d.fil) || [])]) { if (!String(m.quoi).startsWith(sujet) && !/^(Réponse - |Idée - )?Attaque/i.test(String(m.quoi))) continue; const l = lire(m.texte); if (!l || attaques[m.e]) continue; const x = await jouer(l, A); attaques[m.e] = x.perce.length ? { t: m.t, perce: true } : { t: m.t, de: m.de, a: ecrire(l), perce: false }; }
const vus = []; for (const [n, f] of Object.entries(SABOTAGES)) { const S = await piece(f); let v = []; for (let g = 1; g < 4 && !v.length; g++) v = await chercher(S, 4000, g * 7919); if (v.length) vus.push(n); }
const graine = 1 + (Math.floor(Date.now() / 1000) % 2147483000), t = await chercher(A, +N, graine), h = memes.hasard || { total: 0, perce: 0 };
const L = Object.entries(attaques).sort((a, b) => (a[1].t < b[1].t ? 1 : -1)).slice(0, 200), o = { maj: new Date().toISOString().slice(0, 19) + 'Z', nom: NOM, version: VERSION, hasard: { total: h.total + (+N), perce: h.perce + t.length }, sabotages: { vus: vus.length, total: Object.keys(SABOTAGES).length }, attaques: Object.fromEntries(L), perce: t.length + L.filter(([, x]) => x.perce).length };
writeFileSync(F, JSON.stringify(o)); console.log(`${NOM} v${VERSION} : ${o.hasard.total} attaques au hasard, ${L.length} écrites sur le réseau, ${o.perce} ont percé, ${vus.length}/${o.sabotages.total} sabotages vus`);
process.exit(o.perce || vus.length < o.sabotages.total ? 3 : 0);
