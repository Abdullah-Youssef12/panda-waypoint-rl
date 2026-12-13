"""Run with Python 3, numpy and matplotlib. Does not load an agent."""
from pathlib import Path
import csv,numpy as np,matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.ticker import MaxNLocator
P=Path(__file__).resolve().parent
data=list(csv.DictReader((P/'episodes.csv').open()))
(P/'figures').mkdir(exist_ok=True)
plt.rcParams.update({'font.family':'Times New Roman','font.size':15,'axes.spines.top':False,'axes.spines.right':False,'axes.edgecolor':'#a6b4c2','text.color':'#123655'})
for st,cap in enumerate([30000,10000,45000,5000,1500],1):
 fig,ax=plt.subplots(2,1,figsize=(10,6),sharex=True)
 fig.subplots_adjust(left=.11,right=.97,top=.89,bottom=.15,hspace=.24)
 for start,col,mark in [(1,'#125787','o'),(4,'#ad470f','D')]:
  a=[r for r in data if int(r['Stage'])==st and int(r['Start'])==start and int(r['Complete'])]
  if not a:continue
  x=[int(r['EndStep']) for r in a]
  w=20 if st<=3 else 1
  for j,y in enumerate([[float(r['Return']) for r in a],[int(r['Steps']) for r in a]]):
   b=ax[j]
   b.scatter(x,y,s=21 if w>1 else 55,marker=mark,c=col,alpha=.32 if w>1 else 1,label='Start at W'+str(start) if st==4 else 'Completed episode')
   if w>1:b.plot(x[w-1:],np.convolve(y,np.ones(w)/w,'valid'),color='#b44613',lw=2.3,label='Last 20 episodes · mean')
   else:b.plot(x,y,color=col,lw=1.4)
 for b,label in zip(ax,['Return','Episode steps']):
  b.set_ylabel(label);b.set_axisbelow(True);b.grid(axis='y',color='#d5e1eb');b.set_xlim(0,cap*1.01);b.yaxis.set_major_locator(MaxNLocator(5))
 ax[0].legend(loc='lower left',bbox_to_anchor=(0,1.0),frameon=False,ncol=2,fontsize=14,borderaxespad=0)
 ax[1].set_xlabel('Training steps within stage '+str(st))
 fig.savefig(P/'figures'/f'stage{st}.png',dpi=240)
 plt.close(fig)
