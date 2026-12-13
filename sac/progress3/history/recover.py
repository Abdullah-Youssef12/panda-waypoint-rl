from pathlib import Path
import csv, numpy as np, collections
O=Path('Project/panda-waypoint-sac-review/output')
G=Path(__file__).resolve().parent.parent
C=G/'history/blocks'
D=Path(__file__).parent
def rows(p):
 with open(p,encoding='utf-8-sig') as f:return list(csv.DictReader(f))
def save(n,L):
 with open(G/n,'w',newline='') as f:
  w=csv.DictWriter(f,L[0].keys());w.writeheader();w.writerows(L)
L=[];B=[];H=[];total=0
for st,blocks in enumerate([[4,8,10,11,12,13],[14,15],[16,17,18,19,20,21,24,25,26],[0],[0]],1):
 if st<=3:
  data=np.loadtxt(D/f'replay{st}.csv',delimiter=',');i=0
 steps=0;wall=0;E=[]
 for n in blocks:
  if st==5:
   raw=rows(G/'history/training.csv');T=[]
   assert np.allclose(data[i:,0],[float(q['Reward']) for q in raw],atol=1e-6)
   for j in range(1,8):
    a=[r for r in raw if int(r['Episode'])==j];b=a[-1]
    T.append(dict(CaseId=b['CaseId'],Steps=len(a),Waypoints=b['Completed'],Termination=b['Reason'] or 'checkpoint_cutoff'))
   sec='';label='step1500'
  else:
   p=next(C.glob(f'{n:02d}-candidate-4-*')) if n else C/'block-01'
   label=p.name;T=rows(p/'training-episodes.csv');sec=float(rows(p/'actual-steps.csv')[0]['wall']);wall+=sec
  count=sum(int(t['Steps']) for t in T)
  assert count==(1500 if st==5 else 5000)
  for t in T:
   k=int(t['Steps']);steps+=k;total+=k
   a=data[i:i+k];i+=k
   reason=t['Termination'];cut=reason=='checkpoint_cutoff'
   assert not a[:-1,1].any() and bool(a[-1,1])==(not cut or st<3),(st,i,t,a[-1])
   E.append(dict(Stage=st,Block=label,Episode=len(E)+1,CaseId=t['CaseId'],Start=int(t.get('InitialWaypoint',1)),EndStep=steps,LineageStep=total,Steps=k,Holds=int(t.get('HoldsEarned',t['Waypoints'])),Termination=reason,Complete=int(not cut),Return=round(a[:,0].sum(),8)))
  skip=0
  if st==1:
   skip=sum(int(x['Transitions']) for x in rows(p/'hindsight.csv') if x['Inserted']=='1');i+=skip
  B.append(dict(Stage=st,Source=label,Online=count,ExcludedHER=skip,WallSeconds=sec))
 if st in [1,2,5]:assert i==len(data),(i,len(data))
 L+=E
 for start in sorted(set(e['Start'] for e in E)):
  z=[e for e in E if e['Start']==start];A=[e for e in z if e['Complete']]
  print(st,start,steps,round(wall,1),collections.Counter(e['Termination'] for e in z),sum(e['Steps'] for e in z),round(np.mean([e['Return'] for e in A]),3),round(np.std([e['Return'] for e in A],ddof=1),3))
assert total==91500
save('episodes.csv',L);save('blocks.csv',B)
