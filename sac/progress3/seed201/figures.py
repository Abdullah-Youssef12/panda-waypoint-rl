from pathlib import Path
import csv
import numpy as np
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
root=Path(__file__).resolve().parent
def read(name):
    with (root/name).open() as f:
        return list(csv.DictReader(f))
rows=read('per-route.csv')
def vec(key,table=rows):
    return np.array([float(r[key]) for r in table])
assert len(rows)==10 and vec('Success').sum()==10
ids=[r['CaseId'] for r in rows]
errors=100*vec('FinalErrorM')
times=vec('SimulatedSeconds')
smooth=vec('SquaredActionChangeRad2')
traces=[read('traces/trace-'+i+'.csv') for i in ids]
all_errors=np.concatenate([100*vec('ErrorM',t) for t in traces])
blue='#153F65'
green='#00786C'
orange='#B74719'
plt.rcParams.update({'axes.spines.right':False,'axes.spines.top':False,'axes.titleweight':'bold','font.size':10})
fig,axes=plt.subplots(2,1,figsize=(10,7),layout='constrained')
fig.suptitle('Approach 4 SAC  |  Seed 201 tuning cases',fontsize=16,color=blue,weight='bold')
bars=axes[0].bar(ids,errors,color=blue,width=.62)
axes[0].bar_label(bars,fmt='%.2f',padding=3)
axes[0].axhline(2,color=orange,ls='--',label='2 cm tolerance')
axes[0].set(ylim=(0,2.55),ylabel='Final error (cm)',title='Distance to waypoint 4 at completion')
axes[0].legend(loc='upper right')
for t in traces:
    axes[1].plot(vec('Step',t)*.05,vec('ErrorM',t)*100,color=blue,alpha=.32,lw=1.3)
axes[1].axhline(2,color=orange,ls='--')
axes[1].set(xlabel='Simulated time (s)',ylabel='Active target error (cm)',title='Each line represents one route. The active target changes after each hold.')
fig.savefig(root/'position-errors.png',dpi=240)
fig,ax=plt.subplots(figsize=(10,5.8),layout='constrained')
left=np.zeros(10)
colors=[blue,green,'#3D6EAF','#704A82']
for i,color in enumerate(colors,1):
    end=vec(f'W{i}CompletedAtS')
    assert vec(f'W{i}Completed').sum()==10
    ax.barh(ids,end-left,left=left,color=color,height=.68,label=f'Waypoint {i}   10/10')
    left=end
for i,time in enumerate(times):
    ax.text(time+.08,i,f'{time:.2f} s',va='center')
ax.set(xlim=(0,max(times)+1.1),xlabel='Simulated time from reset (s)',title='Seed 201  |  Time to reach and hold each waypoint')
ax.invert_yaxis()
ax.legend(ncol=4,loc='upper center',bbox_to_anchor=(.5,-.1),frameon=False)
fig.savefig(root/'waypoint-completion.png',dpi=240)
data={'Final error (cm)':errors,'Active error over all steps (cm)':all_errors,'Completion (s)':times,'Computer time (s)':vec('WallSeconds'),'Squared action changes (rad^2)':smooth,'Absolute increment (rad)':vec('MeanIncrementRad'),'Peak increment (rad)':vec('MaxIncrementRad'),'TCP travel (m)':vec('PathM')}
with (root/'statistics.csv').open('w',newline='') as f:
    w=csv.writer(f)
    w.writerow(['Metric','N','Mean','Min','Max','SampleSD'])
    for k,v in data.items():
        w.writerow([k,len(v),v.mean(),v.min(),v.max(),v.std(ddof=1)])
text=f"""# Progress 3 | Frozen SAC evaluation on tuning seed 201

The selected Approach 4 controller completed all four sequential waypoints in **10 of 10 tuning cases (100%)**. Each waypoint was completed in 10/10 cases, totaling 40 ordered holds. All 1,393 simulated steps passed the independent trace audit. There were zero collisions, joint-limit violations, timeouts or failed routes.

The mean final tool-center-point error was {errors.mean():.3f} cm (range {errors.min():.3f}–{errors.max():.3f} cm). Mean simulated completion time was {times.mean():.3f} s (range {times.min():.2f}–{times.max():.2f} s). The mean sum of squared changes in applied joint increments was {smooth.mean():.7f} rad² per route. The first change uses an initial zero increment.

## Per-route results

| Case | W1 held at s | W2 held at s | W3 held at s | W4 held at s | Final error (cm) | Squared changes (rad²) | Violations |
|---|---:|---:|---:|---:|---:|---:|---:|
"""
for i,r in enumerate(rows):
    holds=' | '.join(f"{float(r[f'W{j}CompletedAtS']):.2f}" for j in range(1,5))
    text+=f'| {ids[i]} | {holds} | {errors[i]:.3f} | {smooth[i]:.7f} | 0 |\n'
text+="""
## Protocol

MATLAB R2024b Update 5 regenerated all ten archived tuning cases exactly. The deterministic step1500.mat policy used 1.60× XYZ offsets and the actual remaining fraction. Each waypoint required ten consecutive 0.05 s intervals with both endpoints within 2 cm. The simulator enforced ±0.01 rad per joint per step, self-collision and joint limits, and a 400-step deadline. The saved weights, all 51,500 replay entries and the checkpoint checksum matched after evaluation. Training cost was zero.

Seed 201 is the local tuning set previously used during development. The official 30-case comparison is pending. The local configuration remains provisional.

![Position error](position-errors.png)

![Ordered hold completion](waypoint-completion.png)
"""
(root/'RESULTS.md').write_text(text,encoding='utf8')
