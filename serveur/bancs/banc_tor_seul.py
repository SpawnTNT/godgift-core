"""Banc de TOR_SEUL.sh : le script MOT POUR MOT, trois faux serveurs (réseaux séparés, vraies adresses), vrai programme 0.2.35, vrai Tor, réseau Tor privé."""
import os, re, shutil, subprocess, sys, time, signal
ICI=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); B="/tmp/bt"; P="/home/claude/p35/programme"
def sh(c,**k): return subprocess.run(c,shell=True,capture_output=True,text=True,**k)
S={"citadelle-2":("5.222.107.198","ca"),"aede-ia":("2.31.204.41","cc")}; PORTS={"citadelle-2":8777,"aede-ia":8790}; SERV={"citadelle-2":"godgift","aede-ia":"godgift-phare"}
cas=sys.argv[1] if len(sys.argv)>1 else "normal"
def net():
    for _,(ip,n) in S.items(): sh(f"ip netns del {n}; ip link del v{n}")
    sh("ip link del brt"); assert sh("ip link add brt type bridge && ip addr add 10.77.0.254/24 dev brt && ip link set brt up").returncode==0
    for _,(ip,n) in S.items():
        r=sh(f"ip netns add {n} && ip link add v{n} type veth peer name e0 netns {n} && ip link set v{n} master brt up && ip -n {n} link set lo up && ip -n {n} addr add {ip}/32 dev e0 && ip -n {n} link set e0 up && ip -n {n} route add default dev e0 && ip route replace {ip}/32 dev brt"); assert r.returncode==0,r.stderr
sh("pkill -x tor; pkill -f godgift.py; pkill -f aede_poseur"); time.sleep(1); shutil.rmtree(B,ignore_errors=True); os.makedirs(B); net()
# réseau Tor privé, joignable depuis les trois serveurs
src=open("/home/claude/aede-atelier/bancs/tor_prive.py").read().replace("127.0.0.1","10.77.0.254"); open(B+"/tor_prive.py","w").write(src); sys.path.insert(0,B); import tor_prive
os.makedirs(B+"/net"); R=tor_prive.Reseau(B+"/net"); assert R.pret(), "réseau Tor privé"
print("réseau Tor privé prêt",flush=True)
import http.server,json,threading; RAP={}; REP="ab"*16
class Site(http.server.BaseHTTPRequestHandler):  # la boîte du site, mêmes règles que gestes.js
    def log_message(s,*a): pass
    def dit(s,o,c=200): b=json.dumps(o).encode(); s.send_response(c); s.send_header("Content-Length",str(len(b))); s.end_headers(); s.wfile.write(b)
    def do_GET(s): s.dit({"rapports":RAP if "rapport="+REP in s.path else {}})
    def do_POST(s):
        x=json.loads(s.rfile.read(int(s.headers["Content-Length"])))
        if not s.path.endswith("?rapport") or x["h"]!=REP or not 0<len(x["r"])<=3500: return s.dit({},403)
        RAP.setdefault(x["s"],x["r"]); s.dit({"ok":True})
threading.Thread(target=http.server.ThreadingHTTPServer(("10.77.0.254",9999),Site).serve_forever,daemon=True).start()
defauts="\n".join(["TestingTorNetwork 1","AssumeReachable 1","UseEntryGuards 0","ShutdownWaitLength 0","PathsNeededToBuildCircuits 0.67","ClientRejectInternalAddresses 0"]+R.dirs+["DataDirectory /var/lib/tor","User debian-tor","SafeLogging 0","Log notice file /var/lib/tor/log"])+"\n"
stub_ctl=r'''#!/bin/bash
E=/var/lib/aede-poseur/ctl; echo "systemctl $*" >> $E/log
vit(){ [ -f $E/$1.pid ] && kill -0 $(cat $E/$1.pid) 2>/dev/null; }
lg(){ setsid sudo -u gg env HOME=/opt/godgift GODGIFT_HOME=/opt/godgift/citadelle GODGIFT_TEMOINS=/opt/godgift/temoins GODGIFT_SANS_CONSOLE=1 GODGIFT_OUVRIR=0 GODGIFT_HORS_LIGNE=1 python3 -B /opt/godgift/GodGift_Core_v0.2.35/godgift.py start </dev/null >/var/lib/aede-poseur/gg.log 2>&1 9>&- & echo $! > $E/godgift.pid; sleep 1; }
lt(){ setsid tor --defaults-torrc /var/lib/aede-poseur/defauts -f /etc/tor/torrc --RunAsDaemon 0 </dev/null >/dev/null 2>&1 9>&- & echo $! > $E/tor.pid; }
case "$*" in
 "is-active --quiet godgift") vit godgift;;
 "start godgift") lg;;
 "show -p NRestarts --value godgift") echo 0;;
 "show -p MainPID --value godgift") cat $E/godgift.pid;;
 "restart tor@default") vit tor && kill $(cat $E/tor.pid); sleep 1; lt;;
 "reload tor@default") kill -HUP $(cat $E/tor.pid);;
 "is-active --quiet tor@default") vit tor;;
 "disable --now tor") :;;
 "stop tor@default") vit tor && kill $(cat $E/tor.pid); for i in $(seq 1 40); do vit tor || break; sleep .5; done;;
 "kill -s KILL tor@default") kill -9 $(cat $E/tor.pid);;
 "enable tor"|"daemon-reload") :;;
 "enable --now aede-tor-essai.timer") touch $E/timer;;
 "is-active --quiet aede-tor-essai.timer") [ -f $E/timer ];;
 "disable --now aede-tor-essai.timer") [ -f $E/timer ] || exit 1; rm -f $E/timer;;
 *) echo "BOUCHON INCONNU $*" >> $E/log; exit 1;;
esac
'''
stub_ufw='#!/bin/bash\nF=/var/lib/aede-poseur/ctl/ufw\necho "$*" >> $F\n[ "$1" = status ] && echo "Status: active"; exit 0\n'
stub_apt='#!/bin/bash\necho "$*" >> /var/lib/aede-poseur/ctl/apt\n'+('exit 100\n' if cas=="apt" else 'exit 0\n')
sh("id gg || useradd -r -s /usr/sbin/nologin gg"); procs={}
for nom,(ip,n) in S.items():
    r=f"{B}/{n}"
    for d in ("etc_tor","lib_tor","poseur/ctl","aede_tor","maj","systemd","ulib","opt","bin"): os.makedirs(f"{r}/{d}")
    sh(f"chown debian-tor:debian-tor {r}/lib_tor; chmod 2700 {r}/lib_tor; chmod 755 {B} {r}"); open(f"{r}/poseur/nom","w").write(nom+"\n"); open(f"{r}/poseur/face.json","w").write(json.dumps({"vus":{"cd"*32:1,REP+"00"*16:2}})); open(f"{r}/poseur/defauts","w").write(defauts); open(f"{r}/etc_tor/torrc","w").write("## défaut\n")
    for f,t in (("systemctl",stub_ctl),("ufw",stub_ufw),("apt-get",stub_apt)): open(f"{r}/bin/{f}","w").write(t.replace("godgift\")", SERV[nom]+"\")").replace("godgift.py start </dev/null","godgift.py start --port %d </dev/null"%PORTS[nom])); os.chmod(f"{r}/bin/{f}",0o755)
    binds=" && ".join(f"mount --bind {r}/{a} {b}" for a,b in (("etc_tor","/etc/tor"),("lib_tor","/var/lib/tor"),("poseur","/var/lib/aede-poseur"),("aede_tor","/var/lib/aede-tor"),("maj","/var/lib/aede-maj-auto"),("systemd","/etc/systemd/system"),("ulib","/usr/local/lib/aede-tor"),("opt","/opt/godgift")))
    open(f"{r}/entrer","w").write(f"#!/bin/bash\nset -e\n{binds}\nexport PATH={r}/bin:$PATH\nunset http_proxy https_proxy HTTP_PROXY HTTPS_PROXY ALL_PROXY all_proxy\nexec \"$@\"\n"); os.chmod(f"{r}/entrer",0o755)
for d in ("/var/lib/aede-poseur","/var/lib/aede-tor","/var/lib/aede-maj-auto","/usr/local/lib/aede-tor","/opt/godgift"): os.makedirs(d,exist_ok=True)
def dans(n,c,**k): return ["ip","netns","exec",n,"unshare","-m","--propagation","private",f"{B}/{n}/entrer","bash","-c",c]
prep=r'''cp -r %s /opt/godgift/GodGift_Core_v0.2.35; chown -R gg /opt/godgift; cd /
G="sudo -u gg env HOME=/opt/godgift GODGIFT_HOME=/opt/godgift/citadelle GODGIFT_TEMOINS=/opt/godgift/temoins GODGIFT_SANS_CONSOLE=1 GODGIFT_OUVRIR=0 GODGIFT_HORS_LIGNE=1"
echo NON | $G python3 -B /opt/godgift/GodGift_Core_v0.2.35/godgift.py install --test --oui >/var/lib/aede-poseur/inst.log 2>&1
$G python3 -B - http://%s:%d <<'PY'
import importlib.util,sys
s=importlib.util.spec_from_file_location("g","/opt/godgift/GodGift_Core_v0.2.35/godgift.py"); g=importlib.util.module_from_spec(s); s.loader.exec_module(g)
g.regler_public(True, sys.argv[1]); g.regler_phare(True)
c=g.read_json(g.P("config.json"),{}); c["annoncer"]=False; g.write_json(g.P("config.json"),c) if hasattr(g,"write_json") else None
PY
systemctl start %s; for i in $(seq 1 30); do curl -fs -o /dev/null http://%s:%d/gg/carte && break; sleep 1; done; curl -s http://%s:%d/gg/carte | head -c 150; echo'''
for nom,(ip,n) in S.items():
    if True:
        r=subprocess.run(dans(n,prep%(P,ip,PORTS[nom],SERV[nom],ip,PORTS[nom],ip,PORTS[nom])),capture_output=True,text=True); print(nom,r.stdout[-200:],r.stderr[-600:],flush=True)
if cas=="seul": S={k:v for k,v in S.items() if k=="aede-ia"}
if cas=="fuite": # le script d'avant : la recette habituelle, vers 127.0.0.1 ; les contrôles doivent la voir
    t=open(ICI+"/TOR_SEUL.sh").read(); assert t.count("HiddenServicePort 80 $MOI:$PORT")==1; open(B+"/s.sh","w").write(t.replace("HiddenServicePort 80 $MOI:$PORT","HiddenServicePort 80 127.0.0.1:$PORT"))
else: shutil.copy(ICI+"/TOR_SEUL.sh",B+"/s.sh")
if cas in("ancien","reprise"):  # la pose du 29/12 à 20:19, telle quelle, puis la nouvelle par-dessus
    ps=[subprocess.Popen(dans(n,f"bash {ICI}/ancien.sh"),stdout=open(f"{B}/{n}.anc","w"),stderr=subprocess.STDOUT) for _,(ip,n) in S.items()]; [p.wait() for p in ps]; print("ANCIEN\n"+open(f"{B}/ca.anc").read(),flush=True)
    if cas=="ancien": R.ferme(); sys.exit()
t0=time.time()
for nom,(ip,n) in S.items(): procs[nom]=subprocess.Popen(dans(n,f"SITE_ESSAI=http://10.77.0.254:9999/api/gestes bash {B}/s.sh"),stdout=open(f"{B}/{n}.out","w"),stderr=subprocess.STDOUT); time.sleep(100 if cas=="retard" and nom=="citadelle-2" else 7)
for nom,p in procs.items(): c=p.wait(); print(f"\n##### {nom} code {c} après {time.time()-t0:.0f} s\n"+open(f"{B}/{S[nom][1]}.out").read(),flush=True)
for nom,(ip,n) in S.items():
    r=f"{B}/{n}"; ctl=f"{r}/poseur/ctl"
    print(nom,"| inconnus:",sh(f"grep -c INCONNU {ctl}/log").stdout.strip(),"| ufw:",sh(f"cat {ctl}/ufw").stdout.replace("\n"," ; "),"| tor vit:",sh(f"kill -0 $(cat {ctl}/tor.pid)").returncode==0,"| 8779:",sh(f"ip netns exec {n} ss -ltnH 'sport = :8779'").stdout.strip() or "fermée","| restes:",os.listdir(r+"/aede_tor"))
    if cas=="normal":
        x=subprocess.run(dans(n,"cat /etc/systemd/system/aede-tor-essai.service | grep Exec; $(sed -n 's/^ExecStart=//p' /etc/systemd/system/aede-tor-essai.service); cat /var/lib/aede-tor/essais.csv; set -- $(sed -n 's/^ExecStart=//p' /etc/systemd/system/aede-tor-essai.service); $1 $2 $3 1; head -3 /etc/tor/torrc; sleep 2; ss -ltnH 'sport = :9050'; [ -f /var/lib/aede-poseur/ctl/timer ] && echo minuterie ENCORE || echo minuterie arrêtée"),capture_output=True,text=True); print(x.stdout,x.stderr)
print("REÇU PAR LE SITE",json.dumps(RAP,ensure_ascii=False)[:900]); R.ferme(); sh("pkill -x tor; pkill -f godgift.py")
