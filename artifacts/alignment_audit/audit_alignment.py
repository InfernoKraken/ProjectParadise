"""Read-only atlas alignment audit. All shifts below are diagnostic integer copies."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFilter
import numpy as np,json,hashlib,re,time
ROOT=Path(__file__).resolve().parents[2];OUT=Path(__file__).resolve().parent
text=(ROOT/'world/player_sprite_frames.gd').read_text()
X=list(map(int,re.search(r'const X_EDGES := \[([^]]+)\]',text)[1].split(',')))
Y=list(map(int,re.search(r'const Y_EDGES := \[([^]]+)\]',text)[1].split(',')))
SIZE=(208,336)
PRESETS=['Medium_Brown','Light_Blonde','Light_Red','Dark_Black']
ROWS={'cardinal':['down','up','left','right'],'diagonal':['down_right','down_left','up_right','up_left']}
ROIS={'head':(30,20,178,155),'torso':(68,145,140,220),'pelvis':(72,215,140,260)}

def shift(a,dx,dy):
 out=np.zeros_like(a);h,w=a.shape[:2];x0=max(0,dx);x1=min(w,w+dx);y0=max(0,dy);y1=min(h,h+dy)
 if x1>x0 and y1>y0:out[y0:y1,x0:x1]=a[y0-dy:y1-dy,x0-dx:x1-dx]
 return out

def contour(mask):
 im=Image.fromarray((mask*255).astype('uint8'));inner=np.array(im.filter(ImageFilter.MinFilter(3)))>0
 return mask&~inner

def dice(a,b):
 n=np.count_nonzero(a)+np.count_nonzero(b)
 return 2*np.count_nonzero(a&b)/n if n else 1.

def feature(a):
 alpha=a[:,:,3].astype(float)/255;opaque=a[:,:,3]>128
 gray=(a[:,:,:3].astype('float32')@np.array([.299,.587,.114],dtype='float32'))*opaque
 gx=np.abs(np.diff(gray,axis=1,append=gray[:,-1:]));gy=np.abs(np.diff(gray,axis=0,append=gray[-1:,:]));grad=np.maximum(gx,gy)
 # Include alpha contour and internal anatomical/outline edges; ignore colour values.
 grad=np.maximum(grad/80,contour(opaque).astype('float32'))
 return np.minimum(grad,1).astype('float32'),opaque

def register(ref,mov,roi,radius=10):
 x0,y0,x1,y1=roi
 rf,rm=ref;mf,mm=mov
 ar=rf[y0:y1,x0:x1];am=rm[y0:y1,x0:x1];norm=float(np.sum(ar*ar));results=[]
 for dy in range(-radius,radius+1):
  for dx in range(-radius,radius+1):
   # ROIs are internal, so shifted sampling remains within the canvas.
   br=mf[y0-dy:y1-dy,x0-dx:x1-dx];bm=mm[y0-dy:y1-dy,x0-dx:x1-dx]
   cosine=float(np.sum(ar*br)/max(np.sqrt(norm*float(np.sum(br*br))),1e-8))
   score=.8*cosine+.2*dice(am,bm)
   results.append((score,dx,dy,cosine))
 results.sort(key=lambda z:(-z[0],abs(z[1])+abs(z[2]),abs(z[2]),abs(z[1])))
 best=results[0];zero=next(v for v in results if v[1:3]==(0,0))
 return dict(offset=[best[1],best[2]],score=round(best[0],6),edge_cosine=round(best[3],6),zero_score=round(zero[0],6),gain=round(best[0]-zero[0],6),runner_up_gap=round(best[0]-results[1][0],6),at_search_boundary=abs(best[1])==radius or abs(best[2])==radius)

def extract(im,row,col):
 w=X[col+1]-X[col];h=Y[row+1]-Y[row];pad=((SIZE[0]-w)//2,SIZE[1]-h)
 a=np.zeros((SIZE[1],SIZE[0],4),np.uint8);a[pad[1]:pad[1]+h,pad[0]:pad[0]+w]=im[Y[row]:Y[row+1],X[col]:X[col+1]]
 return a,pad,(w,h)

def bbox(mask):
 yy,xx=np.nonzero(mask)
 return [int(xx.min()),int(yy.min()),int(xx.max()+1),int(yy.max()+1)] if len(xx) else None

inventory=[];frames={};features={};metrics=[];motion=[]
for gender in ['Female','Male']:
 for layout in ROWS:
  for preset in PRESETS:
   p=ROOT/'assets/trainers/player'/gender.lower()/((('Diagonal_' if layout=='diagonal' else '')+gender+'Player_'+preset+'_Base.png'))
   im=np.array(Image.open(p).convert('RGBA'));inventory.append(dict(path=p.relative_to(ROOT).as_posix(),size=[im.shape[1],im.shape[0]],sha256=hashlib.sha256(p.read_bytes()).hexdigest()))
   assert im.shape[:2]==(1422,1106)
   for row,direction in enumerate(ROWS[layout]):
    for col in range(5):
     key=(gender,layout,preset,row,col);a,pad,wh=extract(im,row,col);frames[key]=a;features[key]=feature(a)
for gender in ['Female','Male']:
 for layout in ROWS:
  for row,direction in enumerate(ROWS[layout]):
   for col in range(5):
    refkey=(gender,layout,PRESETS[0],row,col);ref=features[refkey]
    # Same pose across appearance presets: articulation is held constant.
    for preset in PRESETS:
     key=(gender,layout,preset,row,col);mov=features[key]
     votes={name:register(ref,mov,roi) for name,roi in ROIS.items()} if preset!=PRESETS[0] else {name:dict(offset=[0,0],score=1,edge_cosine=1,zero_score=1,gain=0,runner_up_gap=1,at_search_boundary=False) for name in ROIS}
     delta=votes['torso']['offset'];agreement=all(max(abs(votes[n]['offset'][i]-delta[i]) for i in [0,1])<=1 for n in ROIS)
     exact_agreement=all(votes[n]['offset']==delta for n in ROIS)
     translated=shift(mov[1],*delta)
     common=dice(ref[1],translated);baseline=dice(ref[1],mov[1])
     high=(exact_agreement and all(v['edge_cosine']>=.90 and not v['at_search_boundary'] for v in votes.values()) and common>=.95 and common-baseline>=.008 and delta!=[0,0])
     proposal=delta if high else [0,0]
     a=frames[key];mask=mov[1];bb=bbox(mask);w=X[col+1]-X[col];h=Y[row+1]-Y[row];px=(208-w)//2;py=336-h
     margins=dict(left=bb[0]-px,top=bb[1]-py,right=px+w-bb[2],bottom=py+h-bb[3]) if bb else {}
     cropmask=np.zeros(mask.shape,bool);cropmask[py:py+h,px:px+w]=True
     loss=int(np.count_nonzero(shift(mask,*proposal)&~cropmask))
     record=dict(gender=gender,layout=layout,preset=preset,direction=direction,frame=col+1,reference_preset=PRESETS[0],landmarks=votes,landmark_vectors_agree_within_1px=agreement,landmark_vectors_exactly_agree=exact_agreement,reference_iou_dice_before=round(baseline,6),reference_iou_dice_after_torso_estimate=round(common,6),registration_estimate_px=delta,proposed_offset_px=proposal,proposal_status='review_preset_specific_translation' if high else 'preserve_no_reliable_whole_body_translation',opaque_bbox=bb,extract_rect=[X[col],Y[row],w,h],padding=[px,py],clearance_px=margins,proposed_clip_pixel_count=loss)
     metrics.append(record)
    # Across animation poses, agreement is evidence of rigid motion, not intent.
    idlekey=(gender,layout,PRESETS[0],row,0)
    votes={name:register(features[idlekey],ref,roi) for name,roi in ROIS.items()}
    motion.append(dict(gender=gender,layout=layout,direction=direction,frame=col+1,landmarks_relative_to_frame1=votes,proposed_common_offset_px=[0,0],status='preserve_authored_motion_pending_manual_review',reason='Across different poses, body bob, lean and articulation cannot be classified as accidental drift from registration alone.'))
   print('Analysed',gender,layout,direction,flush=True)
# Clothing extraction geometry matches the same canonical frame for both sheets.
clothing=[]
for layout in ROWS:
 p=ROOT/'assets/trainers/player/data/outfits'/('Clothing_Default_Female'+('_Diagonal' if layout=='diagonal' else '')+'.png');im=np.array(Image.open(p).convert('RGBA'));inventory.append(dict(path=p.relative_to(ROOT).as_posix(),size=[im.shape[1],im.shape[0]],sha256=hashlib.sha256(p.read_bytes()).hexdigest()))
 for row,direction in enumerate(ROWS[layout]):
  for col in range(5):
   a,pad,wh=extract(im,row,col);key=('Outfit',layout,'default_female',row,col);frames[key]=a
   mask=a[:,:,3]>128;bb=bbox(mask);px,py=pad;w,h=wh
   clothing.append(dict(outfit='default_female',gender='Female',layout=layout,direction=direction,frame=col+1,proposed_offset_px=[0,0],opaque_bbox=bb,clearance_px=dict(left=bb[0]-px,top=bb[1]-py,right=px+w-bb[2],bottom=py+h-bb[3]) if bb else {},status='shared_by_all_four_female_presets_keep_registration_coupled'))
(OUT/'inventory.json').write_text(json.dumps(inventory,indent=2));(OUT/'per_frame_offsets.json').write_text(json.dumps(metrics,indent=2));(OUT/'animation_motion.json').write_text(json.dumps(motion,indent=2));(OUT/'clothing_offsets.json').write_text(json.dumps(clothing,indent=2))
# Cache numerical results without duplicating source images or writing corrected assets.
np.savez_compressed(OUT/'diagnostic_frames.npz',**{'|'.join(map(str,k)):v for k,v in frames.items()})
print('STRICT CANDIDATES',[(m['gender'],m['layout'],m['preset'],m['direction'],m['frame'],m['proposed_offset_px']) for m in metrics if m['proposed_offset_px']!=[0,0]],flush=True)
print('Registration complete',len(metrics),'base frames;',len(clothing),'clothing frames',flush=True)
