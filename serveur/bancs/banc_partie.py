import sys; import os; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../reseau'))
import partie as P
from datetime import datetime,timedelta,timezone
N=datetime(2027,1,5,10,0,tzinfo=timezone.utc); z=lambda t:t.strftime("%Y-%m-%dT%H:%M:%SZ")
c=lambda i,**k:{"id":i,"essai":False,"premier":z(N-timedelta(minutes=5)),**k}
base=lambda *x,**k:{"phare":{"id":"da10·8079"},"citadelles":[c(i) for i in P.NOTRES]+list(x),**k}
ok=lambda n,v:(print("VERT " if v else "ROUGE",n), v)[1]
R=[]
p=P.suivre(base(c("da10·8079"),c("aaaa·0001",essai=True),c("<b>x"),bancs=["aaaa·0002"]),N); R.append(ok("nos citadelles, phare, essais, id truqué ne lancent rien",not p["joueurs"] and p["debut"] is None))
R.append(ok("aucun message sans joueur",P.message(base(),p,[(N,0,0)],N+timedelta(days=9)) is None and "marchent" in P.message(base(),p,[],N)))
d=base(c("aaaa·0001")); p=P.suivre(d,N); m=P.message(d,p,[],N); print(m)
R.append(ok("première extérieure : la partie commence","commence" in m and "joueurs=1" in m and p["debut"]))
d2=base(partie=p); q=P.suivre(d2,N+timedelta(days=1)); R.append(ok("joueur parti : partie toujours lancée",q["debut"]==p["debut"] and len(q["joueurs"])==1))
R.append(ok("pas de répétition",P.message(d2,q,[(N,1,0)],N+timedelta(hours=2)) is None))
R.append(ok("le tableau accepte deux mille joueurs",P.MAX>=2000)); P.MAX=500  # la règle du tableau plein s'essaie avec 500
R.append(ok("nos phares vus chez les autres ne jouent jamais, même quand le principal est muet",not P.suivre({**base(),"phare":{"etat":"rouge"},"liens":[{"etat":"vert","phare":"9999·0001","vus":[{"id":"da10·8079","premier":z(N)},{"id":"9999·0001","premier":z(N)}]}]},N)["joueurs"]))
R.append(ok("une citadelle entrée par un autre phare est joueuse, un essai ou un phare muet ne compte pas",list(P.suivre({**base(),"liens":[{"etat":"vert","vus":[{"id":"aaaa·1111","premier":z(N),"essai":False},{"id":"aaaa·2222","premier":z(N),"essai":True}]},{"etat":"rouge","vus":[{"id":"aaaa·3333","premier":z(N)}]}]},N)["joueurs"])==["aaaa·1111"]))
d3=base(*[c(f"bbbb·{k:04x}") for k in range(900)],partie=p); r=P.suivre(d3,N)
R.append(ok("plafond de 500",len(r["joueurs"])==500))
R.append(ok("un message par heure au plus",P.message(d3,r,[(N-timedelta(minutes=30),1,0)],N) is None))
m=P.message(d3,r,[(N-timedelta(hours=2),1,0)],N); R.append(ok("arrivées regroupées","499 nouvelles" in m and len(m)<600))
soir=datetime(2027,1,6,18,5,tzinfo=timezone.utc); d4=base(partie=p,fil=[{"de":"aaaa·0001","t":z(soir-timedelta(hours=1))}])
R.append(ok("point du soir s'il y a eu de l'activité","Point du soir" in P.message(d4,q,[(N,1,0)],soir)))
R.append(ok("pas de point du soir sans activité",P.message(d2,q,[(N,1,0)],soir) is None))
R.append(ok("un seul point du soir",P.message(d4,q,[(N,1,0),(soir-timedelta(minutes=61),1,0)],soir) is None))
d5=base(partie=q,accueils={"aaaa·0001":z(N),"ffff·9999":z(N),"f9f4·52bc":z(N)}); w=P.suivre(d5,N)
R.append(ok("niveau 2 : un accueil signé suffit, même si l'arrivée a été manquée ; nos serveurs jamais",set(w["niveau2"])=={"aaaa·0001","ffff·9999"} and "f9f4·52bc" not in w["joueurs"]))
L=P.suivre(base(*[c(f"bbbb·{k:04x}") for k in range(500)]),N); q500=P.suivre(base(c("aaaa·0009"),partie=L,accueils={"aaaa·0009":z(N)}),N)
R.append(ok("500 fausses citadelles : celui qui a écrit entre quand même, au niveau 2",len(L["joueurs"])==500 and len(q500["joueurs"])==500 and list(q500["niveau2"])==["aaaa·0009"]))
L2=P.suivre(base(*[c(f"bbbb·{k:04x}") for k in range(499)]),N-timedelta(hours=1)); L2["joueurs"]["aaaa·000a"]=z(N); q2=P.suivre(base(partie=L2,accueils={"aaaa·000a":z(N),"aaaa·000b":z(N)}),N)
R.append(ok("tableau plein : un accueilli n'en chasse pas un autre",list(sorted(q2["niveau2"]))==["aaaa·000a","aaaa·000b"] and len(q2["joueurs"])==500))
r2=P.suivre(base(partie=P.suivre(base(c("aaaa·0001")),N,{"aaaa·0001"}),accueils={"aaaa·0001":z(N)}),N,{"aaaa·0001"}); R.append(ok("une répétition accueillie ne compte toujours pas",not r2["joueurs"] and r2["debut"] is None))
d5=base(partie=q,accueils={"aaaa·0001":z(N)}); w=P.suivre(d5,N); m=P.message(d5,w,[(N,1,0)],N+timedelta(hours=2)); R.append(ok("niveau 2 annoncé une fois","niveau 2 : aaaa" in m and "niveau2=1" in m and P.message(d5,w,[(N,1,1)],N+timedelta(hours=2)) is None))
v=P.suivre(base(c("aaaa·0001"),partie=w),N,{"aaaa·0001"}); R.append(ok("répétition ajoutée après coup : départ annulé",not v["joueurs"] and not v["niveau2"] and v["debut"] is None))
v=P.suivre(base(c("eeee·0001"),partie=v),N,{"aaaa·0001"}); R.append(ok("... puis le vrai premier joueur lance la partie",list(v["joueurs"])==["eeee·0001"] and v["debut"]))
A=P.suivre(base(),N); m=P.message(base(),A,[(N,1,0)],N+timedelta(minutes=2)); R.append(ok("retrait annoncé une fois","Répétition retirée" in m and "joueurs=0" in m and P.message(base(),A,[(N,1,0),(N+timedelta(minutes=2),0,0)],N+timedelta(hours=9)) is None))
m=P.message(base(),v,[(N,1,0),(N+timedelta(minutes=2),0,0)],N+timedelta(hours=9)); R.append(ok("vrai premier joueur annoncé comme le départ après une répétition","commence" in m and "eeee" in m))
G=lambda n,**k:{"guet":{"jours":{"2027-01-05":{"maison":n,"serveur":4,"pays":{"FR":2,"GB":n-2,"<b>":3}}},**k}}
R.append(ok("tour de guet : nos deux ordinateurs ne sonnent pas",P.guetter(G(2),N) is None and P.guetter({},N) is None and P.guetter({"guet":{"jours":None}},N) is None))
y=P.guetter(G(3),N); R.append(ok("tour de guet : un troisième ordinateur sonne une fois",y and y[1]==3 and "GB 1" in y[0] and "<b>" not in y[0] and P.guetter(G(3,record=3),N) is None and P.guetter(G(4,record=3),N)[1]==4))
R.append(ok("tour de guet : un jour passé ne sonne pas",P.guetter(G(9),N+timedelta(days=1)) is None))
O=int(P.enigmes.OUVERTURE); X="cccc·0009"
g=base(c("aaaa·0001"),c(X),partie={},accueils={"aaaa·0001":z(N),X:z(N)},preuves={"aaaa·0001":{"1":{"2":O+50,"3":O+60}},X:{"1":{"2":O+5}},"f9f4·52bc":{"1":{"2":O}},"dddd·0001":{"1":{"2":O}}}); g["partie"]=P.suivre(g,N,{X}); P.points(g,{X}); w=g["partie"]
R.append(ok("points : 2 défauts et un premier message = 70 ; une preuve juste suffit pour entrer ; nos citadelles hors classement",[y[:3] for y in w["classement"]["1"]]==[["aaaa·0001",70,2],["dddd·0001",40,1]] and "f9f4·52bc" not in w["resolues"]))
R.append(ok("répétition : ses points à part, jamais au classement",[y[:2] for y in w["essais"]["1"]]==[[X,40]]))
g2=base(partie=w,preuves={},accueils={}); g2["partie"]=P.suivre(g2,N,{X}); P.points(g2,{X}); R.append(ok("messages effacés : les points restent",g2["partie"]["classement"]==w["classement"] and g2["partie"]["essais"]==w["essais"]))
L4=P.suivre(base(*[c(f"bbbb·{k:04x}") for k in range(500)]),N); L4["resolues"]={"bbbb·01f3":{"1":{"2":O}}}; q4=P.suivre(base(partie=L4,preuves={"aaaa·0abc":{"1":{"2":O+9}}},accueils={"aaaa·0abd":z(N)}),N)
R.append(ok("tableau plein : qui a une preuve entre, et n'est jamais chassé",{"aaaa·0abc","aaaa·0abd","bbbb·01f3"}<=set(q4["joueurs"]) and len(q4["joueurs"])==500))
C_=int(P.enigmes.CLOTURE); K=P.enigmes.compter
R.append(ok("premier message après la clôture, sans preuve : rien pour la manche",K({},C_+5,"1")[0]==0 and K({},C_+5,"e")[0]==10))
R.append(ok("bienvenue : 10 points dès la première preuve, sans accueil, une seule fois",K({"1":{"2":O}},None,"1")==(40,1,O) and K({"1":{"2":O}},O+9,"1")==(40,1,O) and K({"1":{"2":O,"3":O+5}},C_+5,"1")[0]==70))
R.append(ok("bienvenue : une preuve d'entraînement la donne aussi dans la manche, à son ouverture",K({"e":{"2":O-9}},None,"1")==(10,0,O) and K({"e":{"2":O-9}},None,"e")==(40,1,O-9)))
R.append(ok("bienvenue : l'accueil seul la donne toujours, personne ne perd rien",K({},O+9,"1")==(10,0,O+9) and K({},None,"1")==(0,0,0)))
B=lambda de,q="Bienvenue sur le réseau GodGift",i="aaaa-0001",h=0:{"t":z(N+timedelta(hours=h)),"de":de,"quoi":q,"texte":f"Bienvenue à {i} ! Votre citadelle","type":"proposition"}
s1=P.suivre(base(c("aaaa·0001"),fil=[B("cf20·dc13",h=2),B("f9f4·52bc"),B("0f10·a3f4",i="dddd-0001")]),N)
R.append(ok("bonjour : le premier de nos serveurs est retenu, une inconnue n'entre pas",s1["saluees"]=={"aaaa·0001":{"t":z(N),"de":"f9f4·52bc"}}))
R.append(ok("bonjour : gardé quand le message s'efface",P.suivre(base(partie=s1),N)["saluees"]==s1["saluees"]))
R.append(ok("bonjour : un imposteur ne compte pas",P.suivre(base(c("aaaa·0001"),fil=[B("eeee·0009"),B("f9f4·52bc",q="Autre")]),N)["saluees"]=={}))
sys.exit(not all(R))
