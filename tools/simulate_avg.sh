#!/bin/sh
# Rata-rata simulasi pacing atas beberapa seed.  Contoh:  ./tools/simulate_avg.sh 2.5 150 off=0.75 med=0.4
# Argumen pertama = jam main/hari, kedua = hari maks, sisanya pengali percobaan (lihat tools/simulate.luau).
HOURS="$1"; MAXD="$2"; shift 2
SEEDS="${SEEDS:-5}" # jumlah seed (SEEDS=20 untuk galat baku lebih kecil)
for SEED in $(seq 1 "$SEEDS"); do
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
    else:
        m=sum(vals)/len(vals); sd=(sum((v-m)**2 for v in vals)/max(1,len(vals)-1))**0.5; out.append("%s:%.1f±%.1f(t%.1f)"%(names[i],m,sd/len(vals)**0.5,target[i]))
print(" ".join(out))'
