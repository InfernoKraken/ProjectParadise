from pathlib import Path
import json,numpy as np
from PIL import Image,ImageDraw
r=Path('artifacts/alignment_audit');src=(r/'inspect_crop_continuation.py').read_text();exec(src[:src.index('for check in checks:')]);groups=[('diagonal','down_right',0,0,[4,0]),('diagonal','up_right',2,0,[5,0]),('cardinal','up',1,1,[0,-3]),('cardinal','up',1,2,[0,-1])]
proposals=[];diag=Image.new('RGB',(1248,1456),(30,30,34));draw=ImageDraw.Draw(diag);draw.text((5,4),'SHARED CROP-RECOVERY PROPOSALS ONLY. White=current source silhouette; MAGENTA=outside crop; GREEN=after integer shift.',fill='white')
for gi,(layout,direction,row,col,delta) in enumerate(groups):
 members=[]
 for preset in ['Medium_Brown','Light_Blonde','Light_Red','Dark_Black','default_female']:
  is_cloth=preset=='default_female';p=Path('assets/trainers/player/data/outfits')/('Clothing_Default_Female'+('_Diagonal' if layout=='diagonal' else '')+'.png') if is_cloth else Path('assets/trainers/player/female')/(('Diagonal_' if layout=='diagonal' else '')+'FemalePlayer_'+preset+'_Base.png')
  image=np.array(Image.open(p).convert('RGBA'));ox=X[col]-24;oy=Y[row]-24;mask=image[oy:Y[row+1]+24,ox:X[col+1]+24,3]>128;inside=np.zeros(mask.shape,bool);inside[24:24+Y[row+1]-Y[row],24:24+X[col+1]-X[col]]=True
  owned=np.zeros(mask.shape,bool);foreign=np.zeros(mask.shape,bool)
  if not is_cloth:
   yy,xx=np.nonzero(mask);ty=24+190-(336-(Y[row+1]-Y[row]));tx=24+(X[col+1]-X[col])/2;i=int(np.argmin((xx-tx)**2+(yy-ty)**2));owned=flood(mask,(yy[i],xx[i]))
  else:
   remaining=mask.copy()
   while remaining.any():
    sy,sx=np.argwhere(remaining)[0];piece=flood(remaining,(sy,sx));remaining[piece]=False
    if piece.sum()<32:continue
    if np.count_nonzero(piece&inside)/piece.sum()>=.5:owned|=piece
    else:foreign|=piece
  bb=bbox(owned);minx,miny,maxx,maxy=[bb[0]+ox,bb[1]+oy,bb[2]+ox,bb[3]+oy]
  safe=minx+delta[0]>=X[col] and maxx+delta[0]<=X[col+1] and miny+delta[1]>=Y[row] and maxy+delta[1]<=Y[row+1]
  members.append(dict(preset=preset,source_path=p.as_posix(),original_component_bbox=[minx,miny,maxx,maxy],all_owned_opaque_pixels_fit_after_translation=bool(safe),pixels_currently_outside_crop=int(np.count_nonzero(owned&~inside)),foreign_pixels_currently_inside_crop=int(np.count_nonzero(foreign&inside))))
  if preset in ['Medium_Brown','Dark_Black','default_female']:
   panel=['Medium_Brown','Dark_Black','default_female'].index(preset);w=X[col+1]-X[col];h=Y[row+1]-Y[row];px=(208-w)//2;py=336-h
   before=np.zeros((336,208,3),np.uint8)+23;after=before.copy()
   # Draw the entire owned contour into canonical coordinates, including recoverable padding.
   for sy,sx in zip(*np.nonzero(owned)):
    cx=int(sx-24+px);cy=int(sy-24+py)
    if 0<=cx<208 and 0<=cy<336:before[cy,cx]=(230,230,230) if inside[sy,sx] else (255,60,180)
    nx=cx+delta[0];ny=cy+delta[1]
    if 0<=nx<208 and 0<=ny<336:after[ny,nx]=(80,235,145)
   bx=panel*416;by=40+gi*354;diag.paste(Image.fromarray(before),(bx,by+18));diag.paste(Image.fromarray(after),(bx+208,by+18));draw.text((bx+4,by),f'{layout} {direction} {col+1} {preset} {delta}',fill='white')
   for sx in [bx,bx+208]:draw.rectangle((sx+px,by+18+py,sx+px+w-1,by+18+py+h-1),outline=(0,180,220))
 group=dict(id=f'female_{layout}_{direction}_{col+1}',gender='Female',layout=layout,direction=direction,frame=col+1,proposed_offset_px=delta,applies_to='All four female base presets plus matching cardinal/diagonal outfit frame',confidence='high for observed crop loss; moderate for chosen whole-frame remedy',requires_approval=True,requires_full_source_pixels_outside_old_crop=True,all_members_fit=all(x['all_owned_opaque_pixels_fit_after_translation'] for x in members),members=members,note='Recovery must copy the full source sprite, including its already-clipped pixels, and keep original alpha/RGB bytes. Translate the associated outfit identically. Keep labels and neighbouring frame fragments separate. No production or corrected assets have been written.')
 proposals.append(group);print(group['id'],delta,'all fit',group['all_members_fit'],[(m['preset'],m['all_owned_opaque_pixels_fit_after_translation']) for m in members],flush=True)
(r/'shared_crop_recovery_proposals.json').write_text(json.dumps(proposals,indent=2));diag.save(r/'shared_crop_recovery_overlay.png')
records=json.loads((r/'per_frame_offsets.json').read_text())
for item in records:
 item['preset_registration_candidate_px']=item['proposed_offset_px'];item['preset_registration_candidate_status']=item['proposal_status'];matching=next((g for g in proposals if all(g[k]==item[k] for k in ['gender','layout','direction','frame'])),None)
 item['proposed_offset_px']=matching['proposed_offset_px'] if matching else [0,0];item['proposal_status']='shared_crop_recovery_review' if matching else ('optional_preset_candidate_only' if item['preset_registration_candidate_px']!=[0,0] else 'preserve')
 item['associated_clothing_offset_px']=item['proposed_offset_px'] if item['gender']=='Female' else None
(r/'per_frame_offsets.json').write_text(json.dumps(records,indent=2))
clothing=json.loads((r/'clothing_offsets.json').read_text())
for item in clothing:
 matching=next((g for g in proposals if all(g[k]==item[k] for k in ['gender','layout','direction','frame'])),None)
 item['proposed_offset_px']=matching['proposed_offset_px'] if matching else [0,0];item['status']='shared_crop_recovery_review' if matching else 'preserve'
(r/'clothing_offsets.json').write_text(json.dumps(clothing,indent=2))
