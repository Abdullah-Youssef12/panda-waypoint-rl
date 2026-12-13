"""Audit each recorded transition from the physical trajectories, independent of MATLAB counters."""
from pathlib import Path
import csv,math,sys,json,hashlib
import numpy as np
root=Path(sys.argv[1])
def read(file):
    with (root/file).open() as f:return list(csv.DictReader(f))
def write(file,rows):
    with (root/file).open('w',newline='') as f:
        w=csv.DictWriter(f,list(rows[0]))
        w.writeheader()
        w.writerows(rows)
def wilson(k,n):
    z=1.959963984540054
    p=k/n
    c=(p+z*z/2/n)/(1+z*z/n)
    r=z*math.sqrt(p*(1-p)/n+z*z/4/n**2)/(1+z*z/n)
    return max(0,100*(c-r)),min(100,100*(c+r))
def audit(r,c,file):
    t=read(file)
    def array(cols):
        return np.array([[float(s[z]) for z in cols] for s in t])
    def col(k):return array([k]).ravel()
    def joint(k):return array([k+str(i) for i in range(1,8)])
    x0=np.array([float(r['Start'+i]) for i in 'XYZ'])
    xyz=np.vstack((x0,array('XYZ')))
    targets=np.array([[float(c[f'W{i}{z}']) for z in 'XYZ'] for i in range(1,5)])
    joints=np.vstack(([float(c[f'q{i}']) for i in range(1,8)],joint('Q')))
    u=joint('Increment')
    n=len(t)
    assert 0<n==int(r['Steps'])<=400 and abs(n*.05-float(r['SimulatedSeconds']))<1e-8
    assert np.array_equal(col('Step'),np.arange(1,n+1))
    assert sum(col('Done'))==col('Done')[-1]==1
    assert max(abs(col('InputTime')-1+np.arange(n)/400))<1e-10
    assert max(abs(col('NextTime')-1+np.arange(1,n+1)/400))<1e-10
    assert np.max(abs(np.diff(joints,axis=0)-u))<1e-9
    assert np.max(abs(u))<=.01000000001
    safe=not (int(r['JointLimit']) or int(r['Collision']))
    expected=np.clip(joint('Requested'),-.01,.01)
    if not safe:expected[-1]=0
    assert np.max(abs(u-expected))<1e-10
    idx=col('ActiveWaypoint').astype(int)-1
    off=targets[idx]-xyz[:-1]
    assert np.max(np.abs(array(['InputOffset'+z for z in 'XYZ'])-1.6*off))<1e-8
    dist=np.linalg.norm(targets[idx]-xyz[1:],axis=1)
    prev=np.linalg.norm(off,axis=1)
    assert np.max(abs(dist-col('ErrorM')))<1e-9
    du=np.diff(np.vstack([np.zeros(7),u]),axis=0)
    sq=(du**2).sum(axis=1)
    count=hold=0
    best=[0]*4; entries=[None]*4; times=[None]*4; starts=[0,None,None,None]
    breaks=[0]*4
    for j,s in enumerate(t):
        assert idx[j]==count
        if j==n-1 and not safe:
            assert float(s['Reward'])==-12 and not int(s['HoldEvent'])
            continue
        inside=dist[j]<=.02
        if inside and entries[count] is None:entries[count]=j+1
        valid=inside and prev[j]<=.02
        assert int(s['HoldEvent'])==valid
        if hold and not valid:breaks[count]+=1
        hold=hold+1 if valid else 0
        best[count]=max(best[count],hold)
        hit=hold==10
        assert int(s['WaypointEvent'])==hit
        if hit:
            times[count]=j+1
            count+=1
            if count<4:
                starts[count]=j+1
                hold=0
        assert int(s['Dwell'])==hold and int(s['Completed'])==count
        timeout=j==399 and count<4
        assert int(s['TimeoutEvent'])==timeout and int(s['SuccessEvent'])==(count==4)
        rew=20*(prev[j]-dist[j])+.05*valid+4*hit+8*(count==4)-.01*sq[j]-.01-4*timeout
        assert abs(rew-float(s['Reward']))<1e-8
    assert count==int(r['Waypoints']) and (count==4)==int(r['Success'])
    assert r['Termination']==('success' if count==4 else 'joint_limit' if int(r['JointLimit']) else 'self_collision' if int(r['Collision']) else 'timeout')
    assert abs(sq.sum()-float(r['SquaredActionChangeRad2']))<1e-9
    assert abs(dist[-1]-float(r['FinalErrorM']))<1e-9
    assert abs(col('Reward').sum()-float(r['Return']))<1e-7
    lengths=np.linalg.norm(np.diff(np.vstack([x0,targets]),axis=0),axis=1)
    path=np.linalg.norm(np.diff(xyz,axis=0),axis=1).sum()
    vec=targets[0]-x0
    axis=np.argmax(abs(vec))
    bins=np.floor(np.clip((x0-[.30,-.30,.15])/[.35,.60,.45]*2,0,1)).astype(int)
    r.update({k:v for k,v in c.items() if k not in r})
    r.update(DirectM=lengths.sum(),PathM=path,Efficiency=lengths.sum()/path if path and count==4 else '',
             JointTravelRad=np.abs(u).sum(),SquaredChangePerStep=sq.mean(),InitialDirection=('+' if vec[axis]>0 else '-')+'XYZ'[axis],
             StartRegion=''.join('H' if i else 'L' for i in bins),LongestLegM=max(lengths),
             HoldBreaks=sum(breaks),PeakAbsRad=np.max(abs(u)),PeakJoint=int(np.unravel_index(np.argmax(abs(u)),u.shape)[1])+1)
    for i in range(4):
        v=dist[idx==i]
        for key,value in dict(LegM=lengths[i],Active=int(len(v)>0),Reached=int(entries[i]!=None),Completed=int(times[i]!=None),
          FirstEntryS=entries[i]*.05 if entries[i] else '',CompletedAtS=times[i]*.05 if times[i] else '',
          ReachFromActivationS=(entries[i]-starts[i])*.05 if entries[i] else '',
          HoldCompleteFromActivationS=(times[i]-starts[i])*.05 if times[i] else '',
          BestHoldSteps=best[i],Breaks=breaks[i],ClosestM=min(v) if len(v) else '',LastErrorM=v[-1] if len(v) else '').items():
            r[f'W{i+1}'+key]=value
    if count<4:
        pos=np.where(idx==count)[0]
        close=pos[np.argmin(dist[pos])]
        mode=r['Termination'] if not safe else ('No entry' if not entries[count] else 'Hold incomplete')
        failures.append(dict(CaseId=r['CaseId'],Cause=mode,ActiveWaypoint=count+1,ActivationStep=starts[count],ClosestStep=close+1,
            ClosestCM=dist[close]*100,FinalCM=dist[-1]*100,BestHoldSteps=best[count],HoldBreaks=breaks[count],StepsAfterClosest=n-1-close,
            Last20ProgressMM=1000*(prev[max(pos[0],n-20)]-dist[-1]),PathM=path,Trace=str(file)))
    return r
def values(rows,k):return np.array([float(r[k]) for r in rows])
def summarize(rows):
    n=len(rows);k=int(sum(values(rows,'Success')))
    lo,hi=wilson(k,n)
    return dict(Routes=n,Successes=k,SuccessPct=100*k/n,Low95=lo,High95=hi,Holds=int(sum(values(rows,'Waypoints'))),
        Timeouts=sum(r['Termination']=='timeout' for r in rows),Collisions=int(sum(values(rows,'Collision'))),JointLimits=int(sum(values(rows,'JointLimit'))),
        MeanFinalCM=values(rows,'FinalErrorM').mean()*100,MeanSquaredChanges=values(rows,'SquaredActionChangeRad2').mean())
if __name__=='__main__':
    assert (root/'complete.txt').is_file()
    assert hashlib.sha256((root/'locked.mat').read_bytes()).hexdigest()==(root/'dataset.sha256').read_text().strip()
    routes=read('routes.csv')
    cases={r['CaseId']:r for r in routes}
    failures=[];rows=[]
    for seed in sorted({r['GroupSeed'] for r in routes}):
        group=read('seed'+seed+'/episodes.csv')
        assert len(group)==50
        for r in group:
            cid=r['CaseId']
            c=cases.pop(cid)
            assert c['GroupSeed']==r['GroupSeed']==seed
            rows.append(audit(r,c,Path('seed'+seed)/('trace-'+cid+'.csv')))
    assert not cases and len(rows)==1000
    if failures:write('failures.csv',failures)
    stats=[]
    for name,subset in [('All',rows),('Completed',[r for r in rows if int(r['Success'])])]:
        if not subset:continue
        for metric in ['Steps','SimulatedSeconds','WallSeconds','FinalErrorM','MeanErrorM','MaxErrorM','MeanIncrementRad','MaxIncrementRad','SquaredActionChangeRad2','SquaredChangePerStep','JointTravelRad','DirectM','PathM','Efficiency','Return']:
            if metric=='Efficiency' and name=='All':continue
            v=values(subset,metric)
            stats.append(dict(Scope=name,Metric=metric,N=len(v),Mean=v.mean(),SD=v.std(ddof=1) if len(v)>1 else '',Minimum=v.min(),Median=np.median(v),P95=np.quantile(v,.95),Maximum=v.max()))
    write('statistics.csv',stats)
    for field in ['DirectM','LongestLegM','StartX','StartY','StartZ']:
        for i,r in enumerate(sorted(rows,key=lambda r:float(r[field]))):
            r[field+'Third']=['Low','Middle','High'][min(i*3//1000,2)]
    write('per-route.csv',rows)
    breakdown=[]
    for field in ['GroupSeed','DirectMThird','LongestLegMThird','StartXThird','StartYThird','StartZThird','StartRegion','InitialDirection']:
        for v in sorted(set(r[field] for r in rows)):
            subset=[r for r in rows if r[field]==v]
            breakdown.append(dict(Group=field,Value=v,**summarize(subset)))
    write('subgroups.csv',breakdown)
    wp=[];legs=[]
    for i in range(1,5):
        p='W'+str(i); active=[r for r in rows if r[p+'Active']]
        k=sum(r[p+'Completed'] for r in rows)
        wp.append(dict(Waypoint=i,Activated=len(active),Entered=sum(r[p+'Reached'] for r in rows),Completed=k,Pct=k/10,
            ConditionalPct=100*k/len(active) if active else '',Breaks=sum(r[p+'Breaks'] for r in rows)))
        for low,high in [(.06,.095),(.095,.13),(.13,.16500001)]:
            sub=[r for r in active if low<=r[p+'LegM']<high]
            legs.append(dict(Waypoint=i,LowCM=low*100,HighCM=round(high*100,2),Active=len(sub),Completed=sum(r[p+'Completed'] for r in sub)))
    write('waypoints.csv',wp);write('legs.csv',legs)
    info=summarize(rows)
    info.update(Steps=int(sum(values(rows,'Steps'))),GapPP=100-info['SuccessPct'],TrainingSteps=0,Remaining=4500,
        Retain=bool(info['Successes']>=990 and not info['Collisions']+info['JointLimits']))
    (root/'summary.json').write_text(json.dumps(info,indent=2))
    print(info)
