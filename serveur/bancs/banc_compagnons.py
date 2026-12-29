import sys; sys.path.insert(0,__import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'../../reseau')); sys.dont_write_bytecode=True
import partie as P; from datetime import datetime,timedelta
N=int(datetime(2026,12,30,12,tzinfo=P.PARIS).timestamp()); J=lambda k:(datetime(2026,12,30)+timedelta(days=k)).strftime("%Y-%m-%d")
def b(jours,pres=None,**k): return {"partie":{"joueurs":{"aaaa·0001":"x","aaaa·0002":"x"},"resolues":{"aaaa·0001":{"e":{"2":N}},"aaaa·0002":{"e":{"2":N-60}},"eeee·0009":{"e":{"2":N-999}}},**({"presence":pres} if pres else {})},"jours":{x:{"c":{"aaaa·0001":{"h":[1]},"zzzz·0009":{"h":[1]}}} for x in jours}}
def V(t,c): print(("VERT  " if c else "ROUGE ")+t)
p=P.compagnons(b([J(0)]),{"eeee·0009"}); V("ordre de la première preuve, essai exclu",[x[0] for x in p["compagnons"]]==["aaaa·0002","aaaa·0001"])
V("inconnue ignorée",list(p["presence"])==["aaaa·0001"])
p=P.compagnons(b([J(21)],{"aaaa·0001":[J(0),J(8),J(15)]})); V("les jours anciens restent : quatre semaines tenues",dict((x[0],x[2]) for x in p["compagnons"])=={"aaaa·0001":4,"aaaa·0002":1})
p=P.compagnons(b([J(0),J(1),J(6)])); V("sept jours de suite = une seule semaine",dict((x[0],x[2]) for x in p["compagnons"])["aaaa·0001"]==1)
p=P.compagnons(b([J(40)],{"aaaa·0001":[J(0)]})); V("revenir après un mois ne rattrape pas",dict((x[0],x[2]) for x in p["compagnons"])["aaaa·0001"]==1)
d=b([]); d["partie"]["joueurs"]={"bbbb·%04d"%i:"x" for i in range(40)}; d["partie"]["resolues"]={i:{"e":{"2":N+k}} for k,i in enumerate(d["partie"]["joueurs"])}; V("vingt et une places, pas une de plus",len(P.compagnons(d)["compagnons"])==21)
