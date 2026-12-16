from pathlib import Path
from PIL import Image,ImageFilter
import numpy as np,json
r=Path('artifacts/alignment_audit');src=(r/'inspect_crop_continuation.py').read_text();exec(src[:src.index('for check in checks:')]);groups=json.loads((r/'shared_crop_recovery_proposals.json').read_text());report=[]
for g in groups:
 row=rows[g['layout']].index(g['direction']);col=g['frame']-1;members=[]
 for member in g['members']:
  a=np.array(Image.open(member['source_path']).convert('RGBA'));ox=X[col]-24;oy=Y[row]-24;a=a[oy:Y[row+1]+24,ox:X[col+1]+24];mask=a[:,:,3]>128;inside=np.zeros(mask.shape,bool);inside[24:24+Y[row+1]-Y[row],24:24+X[col+1]-X[col]]=True;owned=np.zeros(mask.shape,bool)
  if member['preset']!='default_female':
   yy,xx=np.nonzero(mask);ty=24+190-(336-(Y[row+1]-Y[row]));tx=24+(X[col+1]-X[col])/2;i=int(np.argmin((xx-tx)**2+(yy-ty)**2));owned=flood(mask,(yy[i],xx[i]))
  else:
   remaining=mask.copy()
   while remaining.any():
    sy,sx=np.argwhere(remaining)[0];piece=flood(remaining,(sy,sx));remaining[piece]=False
    if piece.sum()>=32 and np.count_nonzero(piece&inside)/piece.sum()>=.5:owned|=piece
  fringe=np.zeros(owned.shape,bool);pending=owned.copy()
  while pending.any():
   sy,sx=np.argwhere(pending)[0];piece=flood(a[:,:,3]>0,(sy,sx));fringe|=piece;pending[piece]=False
  bb=bbox(fringe);globalbb=[bb[0]+ox,bb[1]+oy,bb[2]+ox,bb[3]+oy];ranges=dict(dx=[X[col]-globalbb[0],X[col+1]-globalbb[2]],dy=[Y[row]-globalbb[1],Y[row+1]-globalbb[3]])
  members.append(dict(preset=member['preset'],fringe_bbox=globalbb,allowed_integer_ranges=ranges))
 rx=[max(m['allowed_integer_ranges']['dx'][0] for m in members),min(m['allowed_integer_ranges']['dx'][1] for m in members)];ry=[max(m['allowed_integer_ranges']['dy'][0] for m in members),min(m['allowed_integer_ranges']['dy'][1] for m in members)]
 safe=rx[0]<=rx[1] and ry[0]<=ry[1];delta=[max(rx[0],min(0,rx[1])),max(ry[0],min(0,ry[1]))] if safe else None
 report.append(dict(id=g['id'],shared_fringe_safe_offset_px=delta,shared_allowed_dx_range=rx,shared_allowed_dy_range=ry,members=members,method='Trace all nonzero-alpha pixels connected to each owned opaque component, including the full connected antialias fringe. No source pixels are thresholded, resampled or modified.'))
 print(g['id'],'fringe safe',delta,'ranges',rx,ry,[(m['preset'],m['fringe_bbox']) for m in members],flush=True)
(r/'full_alpha_connectivity_validation.json').write_text(json.dumps(report,indent=2))
