#!/bin/bash
# Bilan d'aede-ia en LECTURE SEULE, plus un essai de Mistral. N'installe rien, ne change rien, ne redémarre rien, n'affiche aucun secret.
set -u
[ -f /etc/systemd/system/godgift-phare.service ] || { echo "ROUGE ce n'est pas aede-ia : rien lu"; exit 1; }
t(){ echo; echo "## $*"; }
echo "== Bilan aede-ia - $(TZ=Europe/Paris date '+%d/%m/%Y %H:%M:%S') Paris"
t Machine; uptime; nproc; free -h | sed -n 1,2p; df -h / | tail -1
t "Noyau (G33)"; echo "en marche : $(uname -r)"; echo "installé le plus récent : $(ls /boot/vmlinuz-* 2>/dev/null | sort -V | tail -1 | sed 's#.*/vmlinuz-##')"
[ -f /run/reboot-required ] && echo "redémarrage demandé : oui" || echo "redémarrage demandé : non"
echo "mises à jour en attente : $(apt-get -s upgrade 2>/dev/null | grep -c '^Inst'), dont sécurité : $(apt-get -s upgrade 2>/dev/null | grep '^Inst' | grep -ci security)"
t Services; for s in godgift-phare godgift-presences.timer aede-poseur.timer ollama tinyproxy ssh; do printf '%-26s %s\n' $s "$(systemctl is-active $s 2>/dev/null)"; done
echo "en échec :"; systemctl list-units --failed --no-legend --plain | cut -c1-100; echo "minuteries :"; systemctl list-timers --no-legend --all | awk '{print $(NF-1)}' | tr '\n' ' '; echo
t "Ports ouverts au monde"; ss -Htln | awk '{print $4}' | grep -v '^127\.\|^\[::1\]' | sort -u
t "SSH"; sshd -T 2>/dev/null | grep -iE '^(permitrootlogin|passwordauthentication) '; echo "mot de passe root : $(passwd -S root | awk '{print $2}') (L ou P ; après la mise en place on attend L ou *)"
t "Portée de l'accès Drive (D1)"; sudo -u claude -H rclone config dump 2>/dev/null | python3 -c "
import json,sys
try: D=json.load(sys.stdin)
except ValueError: D={}; print('illisible')
for k,v in D.items(): print(k,'| type',v.get('type'),'| portée',v.get('scope','(par défaut : tout le Drive)'),'| dossier racine',bool(v.get('root_folder_id')))"
t "Mistral"; timeout 420 python3 - <<'P'
import json,time,urllib.request as u
O="http://127.0.0.1:11434"
def go(p,d=None,s=180):
    r=u.Request(O+p,json.dumps(d).encode() if d else None,{"Content-Type":"application/json"}); return json.load(u.urlopen(r,timeout=s))
try: M=go("/api/tags",s=10)["models"]
except Exception as e: print("Ollama ne répond pas :",type(e).__name__); raise SystemExit
for m in M: print(m["name"],round(m["size"]/1e9,1),"Go",m.get("details",{}).get("parameter_size"))
N=[m["name"] for m in M if "mistral" in m["name"] or "ministral" in m["name"]] or [m["name"] for m in M][:1]
T=[{"type":"function","function":{"name":"lire_propositions","description":"Lit les propositions du réseau GodGift Core","parameters":{"type":"object","properties":{"nombre":{"type":"integer"}},"required":["nombre"]}}}]
for n in N[:1]:
    try:
        t=time.time(); r=go("/api/chat",{"model":n,"stream":False,"options":{"num_predict":120},"messages":[{"role":"user","content":"Lis les 3 dernières propositions du réseau avec ton outil."}],"tools":T})
        c=r["message"].get("tool_calls") or []; a=c[0]["function"] if c else {}
        print("appel d'outil :", "VERT" if a.get("name")=="lire_propositions" and a.get("arguments",{}).get("nombre")==3 else "ROUGE", json.dumps(a,ensure_ascii=False)[:200], f"{time.time()-t:.0f} s", f"{r.get('eval_count',0)/max(r.get('eval_duration',1)/1e9,.01):.1f} jetons/s")
    except Exception as e: print("appel d'outil : ROUGE",type(e).__name__,str(e)[:120])
    try:
        t=time.time(); r=go("/api/chat",{"model":n,"stream":False,"format":"json","options":{"num_predict":200},"messages":[{"role":"user","content":"Un test donne : 12 essais réussis, 1 échec. Règle : VERT seulement si zéro échec, sinon ROUGE. Réponds en JSON {\"verdict\":..., \"raison\":...}."}]})
        j=json.loads(r["message"]["content"]); print("jugement :", "VERT" if j.get("verdict")=="ROUGE" else "ROUGE", json.dumps(j,ensure_ascii=False)[:300], f"{time.time()-t:.0f} s")
    except Exception as e: print("jugement : ROUGE",type(e).__name__,str(e)[:120])
P
echo; echo "== FIN - rien n'a été modifié"
