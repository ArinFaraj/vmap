import json,sys
p=json.load(open(sys.argv[1])); N={n['id']:n for n in p['nodes']}
dt=p['timeDeltas'];self={}
for s,d in zip(p['samples'],dt): self[s]=self.get(s,0)+d
frames=float(sys.argv[2])
agg={}
for i,t in self.items():
    f=N[i]['callFrame'];k=(f['functionName'][:90] or '(anon)')+' @'+f['url'].split('/')[-1][:24]+':'+str(f['lineNumber']);agg[k]=agg.get(k,0)+t
tot={}
par={c:n['id'] for n in p['nodes'] for c in n.get('children',[])}
for i,t in self.items():
    seen=set();j=i
    while j is not None:
        f=N[j]['callFrame'];k=(f['functionName'][:90] or '(anon)')
        if k not in seen: seen.add(k);tot[k]=tot.get(k,0)+t
        j=par.get(j)
print('SELF');[print('  %.3f %s'%(t/1000/frames,k)) for k,t in sorted(agg.items(),key=lambda x:-x[1])[:28]]
print('TOTAL');[print('  %.3f %s'%(t/1000/frames,k)) for k,t in sorted(tot.items(),key=lambda x:-x[1])[:60]]
