import json,numpy as np
from pathlib import Path
r=Path('artifacts/alignment_audit');m=json.loads((r/'per_frame_offsets.json').read_text());cache=np.load(r/'diagnostic_frames.npz')
def shift(a,dx,dy):
 out=np.zeros_like(a);h,w=a.shape[:2];x0=max(0,dx);x1=min(w,w+dx);y0=max(0,dy);y1=min(h,h+dy)
 if x1>x0 and y1>y0:out[y0:y1,x0:x1]=a[y0-dy:y1-dy,x0-dx:x1-dx]
 return out
for x in m:
 x['silhouette_dice_before']=x.pop('reference_iou_dice_before');x['silhouette_dice_after_torso_estimate']=x.pop('reference_iou_dice_after_torso_estimate')
 votes=x['landmarks'];delta=[int(np.median([v['offset'][i] for v in votes.values()])) for i in [0,1]]
 key='|'.join(map(str,(x['gender'],x['layout'],x['preset'],list({'cardinal':['down','up','left','right'],'diagonal':['down_right','down_left','up_right','up_left']}[x['layout']]).index(x['direction']),x['frame']-1)))
 a=cache[key][:,:,3]>128;ref=cache[key.replace(x['preset'],'Medium_Brown')][:,:,3]>128;b=shift(a,*delta);den=np.count_nonzero(b)+np.count_nonzero(ref);after=2*np.count_nonzero(b&ref)/den
 x['consensus_estimate_px']=delta;x['silhouette_dice_after_consensus']=round(after,6)
 conditional=(x['preset']!='Medium_Brown' and delta!=[0,0] and x['landmark_vectors_agree_within_1px'] and after-x['silhouette_dice_before']>=.006 and all(v['gain']>=.008 and v['edge_cosine']>=.60 and not v['at_search_boundary'] for v in votes.values()))
 x['proposed_offset_px']=delta if conditional else [0,0]
 x['proposal_status']='review_only_moderate_confidence' if conditional else 'preserve_no_reliable_whole_body_translation'
 x['confidence']='moderate' if conditional else ('reference' if x['preset']=='Medium_Brown' else 'insufficient_evidence_for_translation')
 x['associated_clothing_offset_px']=x['proposed_offset_px'] if x['gender']=='Female' else None
 x['shared_clothing_constraint']='Shared female atlas: this preset-specific move would require the same delta in a separate derived overlay variant to preserve existing registration. Do not move the shared atlas globally.' if conditional and x['gender']=='Female' else 'No overlay move proposed.'
 w,h=x['extract_rect'][2:];px,py=x['padding'];crop=np.zeros(a.shape,bool);crop[py:py+h,px:px+w]=True;x['proposed_clip_pixel_count']=int(np.count_nonzero(shift(a,*x['proposed_offset_px'])&~crop))
(r/'per_frame_offsets.json').write_text(json.dumps(m,indent=2))
proposals=[x for x in m if x['proposed_offset_px']!=[0,0]];(r/'proposed_corrections.json').write_text(json.dumps(proposals,indent=2))
for x in proposals:print(x['gender'],x['layout'],x['preset'],x['direction'],x['frame'],x['proposed_offset_px'],'dice',x['silhouette_dice_before'],x['silhouette_dice_after_consensus'],'clipped',x['proposed_clip_pixel_count'])
print('Moderate confidence review candidates',len(proposals))
