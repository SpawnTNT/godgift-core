// LA FORGE, pièce « Phare de poche » (01/01/2027, demande d'Arthur : que le réseau d'IA relise son propre code et construise ses défenses).
// Une attaque est une suite de nombres, jamais du code : on peut la rejouer sans danger, d'où qu'elle vienne. Ce fichier joue le monde (quatre phares, un téléphone) contre la vraie pièce,
// et tient à part sa propre vérité : ce qui devait arriver. L'IA propose, la machine tranche.
//   1 m p   le message m (1 à 9) arrive au phare p (0 à 3)        5 m p   le phare p change le message m (faute)
//   2 n 0   n minutes passent (1 à 600)                           6 p n   le phare p se tait n minutes (1 à 600)
//   3 p 0   le téléphone lit le phare p                           7 m h   le message m est daté de h heures en arrière (0 à 167), à dire avant qu'il arrive
//   4 m p   le phare p retire le message m (faute)
import { readFileSync } from 'node:fs';
// Le code attaqué : celui du dépôt du site quand il est là, sinon celui que les IA lisent dans reseau/chantiers.json. Jamais une copie faite à la main.
export const COUPE = '\n// ===== functions/api/garde.js\n', NOM = 'Phare de poche';
const R = new URL('../', import.meta.url), ici = f => { try { return readFileSync(new URL(f, R), 'utf8'); } catch { return null; } };
const PUBLIE = ici('site/garde.js') ? null : JSON.parse(ici('reseau/chantiers.json')).pieces.find(x => x.nom === NOM); export const VERSION = PUBLIE ? PUBLIE.version : 0;
const [POCHE0, SERVEUR] = PUBLIE ? PUBLIE.code.split(COUPE) : [ici('site/garde.js'), ici('functions/api/garde.js')];
// la vérification des signatures a ses propres essais (banc_garde.mjs) : ici le monde dit lui-même si un message a été changé
const POCHE = POCHE0.replace(/^import .*signature\.js';$/m, 'const canon = null, identifiant = null, verifier = null;');
let NUM = 0; globalThis.ATTENTE_ESSAI = 1;
const charger = s => import('data:text/javascript;base64,' + Buffer.from(s + '\n//' + NUM++).toString('base64'));
export async function piece(changer = s => s) { const P = await charger(changer(POCHE, 'poche')), S = await charger(changer(SERVEUR, 'serveur')); return { ...P, garder: S.garder }; }
export const MAX_PAS = 60, BORNES = { 1: [[1, 9], [0, 3]], 2: [[1, 600], [0, 0]], 3: [[0, 3], [0, 0]], 4: [[1, 9], [0, 3]], 5: [[1, 9], [0, 3]], 6: [[0, 3], [1, 600]], 7: [[1, 9], [0, 167]] };
export function lire(texte) { // « Attaque : 1 1 0, 3 0 0, 2 5 0 » -> [[1,1,0],…], ou null. Rien d'autre qu'une suite de trois nombres n'est accepté.
  const a = /Attaque ?:? ?((?:\d{1,3} \d{1,3} \d{1,3})(?:, ?\d{1,3} \d{1,3} \d{1,3})*)/i.exec(String(texte)); if (!a) return null; const l = a[1].split(/, ?/).map(x => x.split(' ').map(Number)); return valide(l) ? l : null;
}
export const valide = l => Array.isArray(l) && l.length > 0 && l.length <= MAX_PAS && l.every(x => x.length === 3 && Object.hasOwn(BORNES, x[0]) && BORNES[x[0]].every(([a, b], i) => Number.isInteger(x[i + 1]) && x[i + 1] >= a && x[i + 1] <= b));
export const ecrire = l => 'Attaque : ' + l.map(x => x.join(' ')).join(', ');
const H = 3600e3, MIN = 60e3, JOURS7 = 7 * 86400e3, e = m => String(m).repeat(64), NOMS = ['2-31-204-41', '5-222-107-198', '2-31-6-125', '2-31-9-179'];
export async function jouer(l, A, { debut = Date.UTC(2027, 0, 5, 12, 2, 30) } = {}) {
  const monde = 'jeu' + NUM++; let T = debut, tirages = 0; const P = [new Map(), new Map(), new Map(), new Map()], muet = [0, 0, 0, 0], ages = {}, fautes = { retrait: {}, change: {} }, lus = [], C = new Map(), G = A.vide(); G.tour = 0;
  // le phare, comme le vrai : le numéro est l'heure d'arrivée, il efface à sept jours, il repart du début si on demande plus loin que son dernier message
  const phare = async u => { const p = NOMS.findIndex(x => u.includes(x)); tirages++; if (T < muet[p]) throw new Error('muet'); for (const [k, x] of P[p]) if (T - x.date >= JOURS7) P[p].delete(k); const v = [...P[p].values()].sort((a, b) => a.seq - b.seq), haut = v.length ? v.at(-1).seq : 0; let d = +/depuis=(\d+)/.exec(u)[1]; if (d > haut) d = 0; const m = v.filter(x => x.seq > d).slice(0, 200); return Response.json({ messages: m.map(x => ({ e: x.e, seq: x.seq, m: { t: new Date(x.date).toISOString().slice(0, 19) + 'Z', faux: x.faux } })), curseur: m.length ? m.at(-1).seq : d }); };
  const tiroir = { match: async k => { const x = C.get(k); return x && T < x.fin ? new Response(x.b) : undefined; }, put: async (k, v) => { C.set(k, { fin: T + 1e3 * /max-age=(\d+)/.exec(v.headers.get('cache-control'))[1], b: await v.text() }); } };
  const perce = new Set(), vrai = async (k, m) => !m.faux, mot = (quoi, m, p) => perce.add(`${quoi} (message ${m}, phare ${p})`);
  for (const [v, a, b] of l) {
    if (v === 1) { if (!P[b].has(a)) { const date = ages[a] = ages[a] && ages[a].date ? ages[a] : { date: T - (ages[a] ? ages[a].h : 0) * H }; if (T - date.date < JOURS7) { P[b].set(a, { e: e(a), seq: T + a, date: date.date, faux: false }); const f = fautes.retrait[a + '/' + b]; if (f) f.rendu = T; const c = fautes.change[a + '/' + b]; if (c) c.rendu = true; } } }
    else if (v === 2) T += a * MIN; else if (v === 6) muet[a] = T + b * MIN; else if (v === 7) { if (!ages[a]) ages[a] = { h: b }; }
    else if (v === 4) { const x = P[b].get(a); if (x && T - x.date < JOURS7) { P[b].delete(a); fautes.retrait[a + '/' + b] = { t: T, seq: x.seq, date: x.date, tenu: !!G.m[e(a)] && lus.some(y => y.p === b && y.t <= T && y.vu.get(a) === x.seq && !y.faux.has(a)), lectures: [] }; } }
    else if (v === 5) { const x = P[b].get(a); if (x && !x.faux) { x.faux = true; // rendu vrai plus tard : il n'y a plus rien à voir
      fautes.change[a + '/' + b] = { t: T, lectures: 0 }; } }
    else if (v === 3) {
      G.tour = a; let liste = null, pleine = true; const q = async u => { const r = await A.garder('?' + u, T, tiroir, phare, monde); if (!r.ok) { pleine = false; throw new Error(r.status); } const j = await r.json(); if (!u.includes('h=')) liste = j; return j; };
      try { await A.tourner(G, q, T, vrai); } catch { /* phare muet */ }
      if (liste) { const la = new Map(liste.l.map(x => [+x[0][0], x[1]])); lus.push({ p: a, pleine, t: T, vu: la, faux: new Set([...la.keys()].filter(m => P[a].get(m) && P[a].get(m).faux)) }); for (const [k, f] of Object.entries(fautes.retrait)) { const [m, p] = k.split('/').map(Number); if (p === a && f.tenu && !f.rendu && !la.has(m) && f.seq > liste.depuis + MIN && T - f.date < JOURS7 - 30 * MIN) f.lectures.push(liste.jusqua); } }
      // ce qui ne doit jamais arriver, vérifié après chaque lecture
      // un message changé chez un phare alors que le téléphone tient le vrai : vu en huit lectures au plus (règle ajoutée après l'avis de Claude sur le forum, 01/01/2027 à 23 h 09)
      for (const [k, f] of Object.entries(fautes.change)) { const [m, p] = k.split('/').map(Number), d = liste && lus.at(-1); if (p !== a || !d || f.rendu) continue; const tenu = G.m[e(m)] && !G.m[e(m)].m.faux; f.lectures = d.vu.has(m) && tenu && liste.t > f.t ? f.lectures + (d.pleine ? 1 : 0) : 0; if (f.lectures >= 8 && !G.faux[e(m)]) mot('changement manqué', m, p); }
      for (const [k, ou] of Object.entries(G.retraits)) for (const p of Object.keys(ou)) { const m = +k[0], f = fautes.retrait[m + '/' + p]; if (!f || (f.rendu && liste && a === +p && liste.jusqua > f.rendu && P[p].get(m) && P[p].get(m).seq > liste.depuis + MIN)) mot('fausse alerte de retrait', m, p); }
      if (liste && T - liste.jusqua > 30 * MIN) mot('copie de plus de trente minutes', 0, a);
      for (const [k, ou] of Object.entries(G.retraits)) { const m = +k[0], f = fautes.retrait[m + '/' + a]; if (ou[a] && f && f.tenu && !f.rendu && f.lectures.length && f.lectures.at(-1) - f.lectures[0] < A.CONFIRME) mot('alerte trop rapide', m, a); }
      for (const [k, x] of Object.entries(G.m)) if (x.m && x.m.faux) mot('message changé gardé comme vrai', +k[0], a);
      const B = A.bilan(G); if (B.faux && !Object.keys(fautes.change).length) mot('fausse alerte de changement', 0, a); if (B.gardes > A.MAX) mot('mémoire sans limite', 0, a);
      for (const [k, f] of Object.entries(fautes.retrait)) { const [m, p] = k.split('/').map(Number); if (!f.rendu && f.lectures.length > 1 && f.lectures.at(-1) - f.lectures[0] >= A.CONFIRME && a === p && !(G.retraits[e(m)] || {})[p]) mot('retrait manqué', m, p); }
    }
  }
  return { perce: [...perce], tirages };
}
// la machine cherche aussi, toute seule : des attaques au hasard, puis la plus courte qui perce encore
const suite = g => () => (g = g * 48271 % 2147483647) / 2147483647, entre = (r, a, b) => a + Math.floor(r() * (b - a + 1));
// les attaques qui ont percé un jour, avec leur auteur : rejouées à chaque fois, et la machine essaie aussi leurs voisines. Une faille réparée ne revient pas.
export const CONNUES = [
  ['Claude, sur le forum, 01/01/2027', 'un phare change un message déjà gardé : personne ne comparait', 'Attaque : 1 1 0, 1 1 1, 3 0 0, 5 1 1, 2 10 0' + ', 3 1 0, 2 10 0'.repeat(9)],
  ['la forge, 02/01/2027', 'deux heures gardées : chacune doit être relue à son tour', 'Attaque : 1 1 0, 1 1 1, 3 0 0, 3 1 0, 2 90 0, 1 2 0, 1 2 1, 3 0 0, 3 1 0, 5 1 1, 2 10 0' + ', 3 1 0, 2 10 0'.repeat(10)],
  ['Claude, sur le forum, 02/01/2027', 'un retrait peu avant les sept jours passait pour un effacement normal', 'Attaque : 7 1 166, 1 1 0, 3 0 0, 4 1 0, 2 10 0, 3 0 0, 2 20 0, 3 0 0, 2 15 0, 3 0 0'],
];
// Les défauts trouvés par d'autres que nous, vérifiés puis réparés : le compteur public les nomme. Une ligne de plus seulement quand la réparation est en ligne.
export const TROUVES = [
  { de: 'f9f4·52bc', le: '2027-01-01', quoi: 'un message changé chez un second phare ne se voyait pas' },
  { de: 'cf20·dc13', le: '2027-01-01', quoi: 'une liste coupée pouvait se dire complète' },
  { de: 'f9f4·52bc', le: '2027-01-02', quoi: 'un retrait peu avant les sept jours passait pour un effacement normal' },
];
const voisine = (r, l) => { l = l.map(x => [...x]); for (let i = entre(r, 1, 4); i > 0; i--) { const k = entre(r, 0, l.length - 1), q = r(); if (q < .4) l.splice(k, 1); else if (q < .7 && l.length < MAX_PAS) l.splice(k, 0, [...l[entre(r, 0, l.length - 1)]]); else { const [a, b] = BORNES[l[k][0]][1]; l[k][2] = entre(r, a, b); } if (!l.length) l.push([3, 0, 0]); } return l; };
export function hasard(r) { if (r() < .15) return voisine(r, lire(CONNUES[entre(r, 0, CONNUES.length - 1)][2])); const n = entre(r, 4, 36), l = [], m = entre(r, 1, 3); for (let i = 0; i < n; i++) { const x = r(), v = x < .22 ? 1 : x < .47 ? 2 : x < .82 ? 3 : x < .88 ? 4 : x < .91 ? 5 : x < .95 ? 6 : 7; l.push([v, ...BORNES[v].map(([a, b], j) => (v === 2 && !j) || (v === 6 && j) ? entre(r, 1, r() < .7 ? 20 : 600) : [1, 4, 5, 7].includes(v) && !j ? entre(r, 1, m) : v === 7 && j ? (r() < .5 ? entre(r, 150, 167) : entre(r, a, b)) : r() < .5 && b === 3 ? 0 : entre(r, a, b))]); } return l; }
export async function chercher(A, combien, graine = 1) { const r = suite(graine), t = []; for (let i = 0; i < combien; i++) { const l = hasard(r), x = await jouer(l, A); if (x.perce.length) { t.push({ attaque: await reduire(l, A), quoi: x.perce[0] }); if (t.length >= 3) break; } } return t; }
export async function reduire(l, A) { for (let fini = false; !fini;) { fini = true; for (let i = 0; i < l.length; i++) { const c = [...l.slice(0, i), ...l.slice(i + 1)]; if (c.length && (await jouer(c, A)).perce.length) { l = c; fini = false; break; } } } return l; }
// Une forge qui ne voit pas les défauts ne vaut rien : chaque sabotage de la pièce doit être découvert par la machine.
const change = (a, b, ou = 'poche') => (s, f) => { if (f !== ou) return s; if (s.split(a).length !== 2) throw new Error('sabotage périmé : ' + a.slice(0, 60)); return s.replace(a, b); };
export const SABOTAGES = {
  'oublie que les phares effacent à sept jours': change('if (la.has(e) || use(e) ||', 'if (la.has(e) ||'),
  'oublie la fenêtre de six heures': change('s <= L.depuis + 60e3 ||', ''),
  'crie au premier manque, sans attendre dix minutes': change('L.jusqua - abs[e] >= CONFIRME', 'true'),
  'oublie deux heures trop tôt': change('7 * 86400e3 - 1800e3', '7 * 86400e3 - 7200e3'),
  'ne crie jamais': change('L.jusqua - abs[e] >= CONFIRME', 'false'),
  "n'efface pas l'alerte quand le message revient": change('for (const e of Object.keys(G.retraits)) if (la.has(e))', 'for (const e of Object.keys(G.retraits)) if (false)'),
  'croit les phares sans vérifier': change('if (await vrai(e, m)) G.m[e]', 'if (true) G.m[e]'),
  'confond les quatre phares': change("avant = G.vus[p] || {}, abs = G.absents[p] = G.absents[p] || {}", "avant = Object.assign({}, ...Object.values(G.vus)), abs = G.absents[p] = G.absents[p] || {}"),
  'le serveur sert une copie trop vieille comme neuve': change('if (age < FRAIS) return rep(c, 200, 60);', 'if (c) return rep(c, 200, 60);', 'serveur'),
  'le serveur coupe la liste sans le dire': change('if (m.length < LISTE) m.push({ e: x.e, seq: x.seq, m: x.m }); else coupe = Math.min(coupe, x.seq);', 'if (m.length < 1) m.push({ e: x.e, seq: x.seq, m: x.m });', 'serveur'),
  'ne relit jamais un message déjà gardé': change('if (tenues.length && !heures.has(tenues[0]))', 'if (false)'),
  'relit toujours la même heure': change('.sort((a, b) => (relus[a] || 0) - (relus[b] || 0))', '.sort((a, b) => b - a)'),
};
