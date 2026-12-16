from pathlib import Path
from collections import deque
from PIL import Image,ImageDraw
import numpy as np,json
r=Path('artifacts/alignment_audit');cache=np.load(r/'diagnostic_frames.npz');records=json.loads((r/'per_frame_offsets.json').read_text());cloth=json.loads((r/'clothing_offsets.json').read_text());hyp=json.loads((r/'column_origin_hypotheses.json').read_text());columns={(x['gender'],x['layout'],c['frame']):c['optional_common_translation_px'] for x in hyp for c in x['columns']};rows={'cardinal':['down','up','left','right'],'diagonal':['down_right','down_left','up_right','up_left']}
def shift(a,dx,dy):
 out=np.zeros_like(a);h,w=a.shape[:2];x0=max(0,dx);x1=min(w,w+dx);y0=max(0,dy);y1=min(h,h+dy)
 if x1>x0 and y1>y0:out[y0:y1,x0:x1]=a[y0-dy:y1-dy,x0-dx:x1-dx]
 return out

def flood(mask,seed):
 seen=np.zeros(mask.shape,bool);sy,sx=seed;todo=[(int(sy),int(sx))];seen[sy,sx]=True;h,w=mask.shape
 while todo:
  y,x=todo.pop()
  for yy,xx in ((y-1,x-1),(y-1,x),(y-1,x+1),(y,x-1),(y,x+1),(y+1,x-1),(y+1,x),(y+1,x+1)):
   if 0<=yy<h and 0<=xx<w and mask[yy,xx] and not seen[yy,xx]:seen[yy,xx]=True;todo.append((yy,xx))
 return seen

def primary_body(mask):
 yy,xx=np.nonzero(mask);scores=(xx-104)**2+(yy-190)**2;i=int(np.argmin(scores));return flood(mask,(yy[i],xx[i]))

def garment_components(mask):
 remaining=mask.copy();keep=np.zeros(mask.shape,bool)
 while remaining.any():
  y,x=np.argwhere(remaining)[0];piece=flood(remaining,(y,x));remaining[piece]=False
  if piece.sum()>=32:keep|=piece
 return keep

def bbox(mask):
 yy,xx=np.nonzero(mask);return [int(xx.min()),int(yy.min()),int(xx.max()+1),int(yy.max()+1)] if len(xx) else None

checks=[]
for i,item in enumerate(records+cloth):
 is_cloth='outfit' in item;gender=item['gender'];layout=item['layout'];row=rows[layout].index(item['direction']);col=item['frame']-1;key='|'.join(map(str,('Outfit' if is_cloth else gender,layout,'default_female' if is_cloth else item['preset'],row,col)));a=cache[key];opaque=a[:,:,3]>128
 w=[176,198,198,202,188][col];h=[314,316,330,328][row];px=(208-w)//2;py=336-h
 region=np.zeros(opaque.shape,bool);region[py:py+h,px:px+w]=True;border=region.copy();border[py+1:py+h-1,px+1:px+w-1]=False
 common=columns[(gender,layout,col+1)];individual=item['proposed_offset_px'];total=[common[k]+individual[k] for k in [0,1]]
 # Only flood-fill when there is an existing border contact or a potential loss.
 risk=any(np.any(shift(opaque,*delta)&~region) for delta in [common,individual,total]) or np.any(opaque&border)
 substantive=garment_components(opaque) if is_cloth and risk else primary_body(opaque) if risk else opaque
 bb=bbox(substantive)
 clipping=lambda delta: int(np.count_nonzero(shift(substantive,*delta)&~region))
 edges={side:int(np.count_nonzero(substantive&b)) for side,b in [('left',border&(np.indices(border.shape)[1]==px)),('right',border&(np.indices(border.shape)[1]==px+w-1)),('top',border&(np.indices(border.shape)[0]==py)),('bottom',border&(np.indices(border.shape)[0]==py+h-1))]}
 check=dict(kind='clothing' if is_cloth else 'base',gender=gender,layout=layout,preset='default_female' if is_cloth else item['preset'],direction=item['direction'],frame=col+1,substantive_bbox=bb,existing_substantive_edge_contacts=edges,individual_translation=individual,individual_clipped_pixels=clipping(individual),optional_column_translation=common,column_clipped_pixels=clipping(common),combined_translation=total,combined_clipped_pixels=clipping(total),any_translation_crosses_adjacent_frame=bool(clipping(common) or clipping(individual) or clipping(total)),method='Body: torso-connected opaque component. Clothing: opaque components >=32 pixels. Small disconnected source residue is excluded only from this diagnostic, never removed from artwork.')
 checks.append(check)
 if i%80==0:print('Clipping checks',i,flush=True)
(r/'clipping_and_overlap.json').write_text(json.dumps(checks,indent=2))
for x in records:
 matching=next(z for z in checks if z['kind']=='base' and all(z[k]==x[k] for k in ['gender','layout','preset','direction','frame']))
 x['optional_column_origin_offset_px']=matching['optional_column_translation'];x['combined_review_offset_px']=matching['combined_translation'];x['substantive_clipping_check']=dict(individual=matching['individual_clipped_pixels'],optional_column=matching['column_clipped_pixels'],combined=matching['combined_clipped_pixels'])
for x in cloth:
 matching=next(z for z in checks if z['kind']=='clothing' and all(z[k]==x[k] for k in ['layout','direction','frame']))
 x['optional_coupled_column_origin_offset_px']=matching['optional_column_translation'];x['optional_column_clipped_pixels']=matching['column_clipped_pixels']
(r/'per_frame_offsets.json').write_text(json.dumps(records,indent=2));(r/'clothing_offsets.json').write_text(json.dumps(cloth,indent=2));(r/'proposed_corrections.json').write_text(json.dumps([x for x in records if x['proposed_offset_px']!=[0,0]],indent=2))
print('Existing substantive border contacts',[(x['gender'],x['layout'],x['preset'],x['direction'],x['frame'],x['existing_substantive_edge_contacts']) for x in checks if any(x['existing_substantive_edge_contacts'].values())],flush=True)
print('Unsafe common/combined moves',[(x['kind'],x['gender'],x['layout'],x['preset'],x['direction'],x['frame'],x['column_clipped_pixels'],x['combined_clipped_pixels']) for x in checks if x['column_clipped_pixels'] or x['combined_clipped_pixels']],flush=True)
