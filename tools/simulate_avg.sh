#!/bin/sh
# Rata-rata simulasi pacing atas beberapa seed.  Contoh:  ./tools/simulate_avg.sh 2.5 150 off=0.75 med=0.4
# Argumen pertama = jam main/hari, kedua = hari maks, sisanya pengali percobaan (lihat tools/simulate.luau).
HOURS="$1"; MAXD="$2"; shift 2
for SEED in 1 2 3 4 5; do
  lune run tools/simulate.luau "$HOURS" "$MAXD" seed=$SEED "$@" | grep '^DAYS'
done | python3 -c '
import sys
rows=[l.split()[1].split(",") for l in sys.stdin]
names=["Mortal","QiGath","Found","GoldCore","Nascent","SpiritTr","Tribul","Immortal"]
target=[0.00,0.02,0.10,3.10,10.10,24.10,45.10,73.10]
out=[]
for i in range(8):
    vals=[float(r[i]) for r in rows if r[i]!="-"]
    if len(vals)<len(rows): out.append("%s:%s(%d/%d)"%(names[i],"-",len(vals),len(rows)))
    else: out.append("%s:%.1f(t%.1f)"%(names[i],sum(vals)/len(vals),target[i]))
print(" ".join(out))'
