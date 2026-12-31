#!/bin/bash
# aede-ia : le phare principal parle lui aussi directement aux trois autres phares (31/12/2026, demande d'Arthur : aucun centre).
# Posé le premier, il n'avait pas leurs adresses dans ses réglages : il recevait tout et n'appelait personne. Un seul réglage change : la liste des phares à lire, déjà publique.
# Ni arrêt, ni redémarrage, ni clé. Si les trois contacts n'arrivent pas en une minute, le réglage d'avant est remis.
set -u; umask 022; export LC_ALL=C.UTF-8 TZ=Europe/Paris
ok(){ echo "VERT $*"; }; ko(){ echo "ROUGE $*"; }
B=${ESSAI_B:-/opt/godgift-phare}; C=$B/citadelle; U=${ESSAI_UNITE:-/etc/systemd/system/godgift-phare.service}; QUI=${ESSAI_QUI:-ggphare}; L=${ESSAI_URL:-http://127.0.0.1:8790}
A=${ESSAI_PHARES:-http://5.222.107.198:8777,http://2.31.6.125:8777,http://2.31.9.179:8777}
echo "== Le phare principal parle aux autres - $(date '+%d/%m/%Y %H:%M:%S') Paris"
[ -n "${ESSAI_B:-}" ] || { [ "$(id -u)" = 0 ] && systemctl is-active --quiet godgift-phare; } || { ko "0 phare absent ou arrêté : rien touché"; exit 1; }
[ -d /var/lib/aede-maj-auto ] && [ -z "${ESSAI_B:-}" ] && { exec 9>/var/lib/aede-maj-auto/verrou; flock -w 600 9 || { ko "0 mise à jour en cours : rien touché"; exit 1; }; }
P=$(sed -n 's#^ExecStart=[^ ]*python3[^/]* \(/[^ ]*/godgift\.py\) start.*#\1#p' "$U" | head -1); [ -f "$P" ] && [ -f "$C/config.json" ] || { ko "1 programme ou réglages introuvables : rien touché"; grep ExecStart "$U"; exit 1; }
prog(){ (cd / && sudo -u "$QUI" env HOME="$B" GODGIFT_HOME="$C" GODGIFT_TEMOINS="$B/temoins" GODGIFT_SANS_CONSOLE=1 ${ESSAI_ENV:-} python3 -B - "$P" "$@" <<'PY'
import importlib.util, json, sys
s = importlib.util.spec_from_file_location("g", sys.argv[1]); g = importlib.util.module_from_spec(s); s.loader.exec_module(g)
quoi, val = sys.argv[2], sys.argv[3]
moi = g._origine(str(g.read_json(g.P("config.json"), {}).get("url_publique") or ""))
if quoi == "etat":
    c = g.read_json(g.P("config.json"), {}); assert g._vtuple(g.VERSION) >= (0, 2, 39), "version " + g.VERSION
    assert c.get("public") is True and c.get("phare") is True and moi, "ce n'est pas un phare public"
    vieux = c.get("phares"); autres = [u for u in g._phares_regles(c) if isinstance(u, str) and g._origine(u) != moi]
    print(json.dumps({"vieux": vieux, "absent": "phares" not in c, "autres": len(autres)}))
elif quoi == "poser":
    L = val.split(","); assert len(L) == len(set(L)) and all(g._origine(u) == u and u != moi for u in L)
    with g.modifier("config.json") as c: c["phares"] = L
else:
    d = json.loads(val)
    with g.modifier("config.json") as c:
        if d["absent"]: c.pop("phares", None)
        else: c["phares"] = d["vieux"]
PY
); }
E=$(prog etat -) || { ko "2 réglages non lus : rien touché"; exit 1; }
echo "avant : $E"; case "$E" in *'"autres": 0}'*) ok "2 il ne connaît aucun autre phare";; *) ko "2 il en connaît déjà : la cause est ailleurs, rien touché"; exit 1;; esac
prog poser "$A" && ok "3 liste écrite" || { prog remettre "$E"; ko "3 liste refusée : réglage d'avant remis"; exit 1; }
N=$(echo "$A" | tr ',' '\n' | wc -l); V=0
for i in $(seq ${ESSAI_TOURS:-12}); do sleep 5; V=$(curl -fs --max-time 5 "$L/gg/pouls" | python3 -I -c 'import json,sys; print(len({x["a"] for x in json.load(sys.stdin)["contacts"]}))' 2>/dev/null || echo 0); [ "${V:-0}" -ge "$N" ] && break; done
[ "${V:-0}" -ge "$N" ] && ok "4 il vient de parler à $V phares" || { prog remettre "$E" && echo "réglage d'avant remis"; ko "4 seulement ${V:-0} contact(s) sur $N"; exit 1; }
[ -n "${ESSAI_B:-}" ] || systemctl is-active --quiet godgift-phare && ok "5 phare toujours en marche, sans redémarrage"
echo "== FIN VERTE $(date +%T)"
