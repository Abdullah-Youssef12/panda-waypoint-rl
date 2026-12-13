"""Run with Python, NumPy and SciPy in the original checkout."""
import sys
import json
from pathlib import Path
import scipy.io
import numpy as np
root = Path(__file__).resolve().parent
sys.path.insert(0,str(root))
sys.argv=[__file__,str(root)]
import metrics as audit
audit.failures=[]
info=json.loads((root/'verification.json').read_text())
cases=scipy.io.loadmat(root/'cases.mat',simplify_cells=True,variable_names=['cases'])['cases']
rows=audit.read('traces/episodes.csv')
assert len(rows)==len(cases)==info['archiveMatches']==10
routes=[]
results=[]
for i,(row,case) in enumerate(zip(rows,cases),1):
    cid=row['CaseId']
    assert cid==f'201-{i:03d}'
    route=dict(CaseId=cid)
    route.update({f'q{k+1}':v for k,v in enumerate(case['q0'])})
    for j,target in enumerate(case['targets'].T,1):
        route.update({f'W{j}{a}':v for a,v in zip('XYZ',target)})
    routes.append(route)
    trace=Path('traces')/f'trace-{cid}.csv'
    first=audit.read(trace)[0]
    for a in 'XYZ':
        row['Start'+a]=route['W1'+a]-float(first['InputOffset'+a])/1.6
    results.append(audit.audit(row,route,trace))
assert sum(int(r['Steps']) for r in results)==info['evaluationSteps']
audit.write('routes.csv',routes)
audit.write('per-route.csv',results)
if audit.failures:
    audit.write('failures.csv',audit.failures)
print(audit.summarize(results))
