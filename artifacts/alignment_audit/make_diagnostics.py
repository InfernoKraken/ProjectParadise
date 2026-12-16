from pathlib import Path
from PIL import Image,ImageDraw,ImageFilter
import numpy as np,json
r=Path('artifacts/alignment_audit');cache=np.load(r/'diagnostic_frames.npz');records=json.loads((r/'per_frame_offsets.json').read_text());lookup={(x['gender'],x['layout'],x['preset'],x['direction'],x['frame']):x for x in records};rows={'cardinal':['down','up','left','right'],'diagonal':['down_right','down_left','up_right','up_left']};presets=['Medium_Brown','Light_Blonde','Light_Red','Dark_Black']
def outline(mask):
 inner=np.array(Image.fromarray((mask*255).astype('uint8')).filter(ImageFilter.MinFilter(3)))>0;return mask&~inner

def shift(a,dx,dy):
 out=np.zeros_like(a);h,w=a.shape[:2];x0=max(0,dx);x1=min(w,w+dx);y0=max(0,dy);y1=min(h,h+dy)
 if x1>x0 and y1>y0:out[y0:y1,x0:x1]=a[y0-dy:y1-dy,x0-dx:x1-dx]
 return out

def key(g,l,p,row,col):return '|'.join(map(str,(g,l,p,row,col)))
colors=[(255,255,255),(50,230,255),(255,90,200),(255,220,60)]
for g in ['Female','Male']:
 for layout in rows:
  overlay=Image.new('RGB',(1040,1456),(28,28,32));draw=ImageDraw.Draw(overlay);draw.text((5,5),f'{g} {layout}: WHITE medium / CYAN blonde / MAGENTA red / YELLOW dark. Native pixels; no resampling.',fill='white')
  diff=Image.new('RGB',(2080,1456),(20,20,24));dd=ImageDraw.Draw(diff);dd.text((5,5),'Silhouette XOR (palette independent): BEFORE | OPTIONAL PRESET estimates. White grid = extraction boundary.',fill='white')
  for row,direction in enumerate(rows[layout]):
   for col in range(5):
    reference=cache[key(g,layout,presets[0],row,col)];masks=[cache[key(g,layout,p,row,col)][:,:,3]>128 for p in presets]
    tile=np.zeros((336,208,3),np.uint8)+24;alpha=reference[:,:,3:4].astype(float)/255
    tile=(tile*(1-alpha*.35)+reference[:,:,:3]*(alpha*.35)).astype('uint8')
    for mask,color in zip(masks,colors):tile[outline(mask)]=color
    ox=col*208;oy=40+row*354;overlay.paste(Image.fromarray(tile),(ox,oy+18));draw.text((ox+3,oy),f'{direction} frame {col+1}',fill='white')
    metrics=lookup[(g,layout,presets[0],direction,col+1)];px,py=metrics['padding'];w,h=metrics['extract_rect'][2:]
    draw.rectangle((ox+px,oy+18+py,ox+px+w-1,oy+18+py+h-1),outline=(85,85,85));draw.line((ox+104,oy+18,ox+104,oy+353),fill=(65,65,65));draw.line((ox+97,oy+353,ox+111,oy+353),fill=(255,255,255))
    for side in range(2):
     heat=np.zeros((336,208,3),np.uint8)+16
     for p,mask,color in zip(presets[1:],masks[1:],colors[1:]):
      delta=lookup[(g,layout,p,direction,col+1)]['preset_registration_candidate_px'] if side else [0,0]
      disagreement=masks[0]^shift(mask,*delta);heat[disagreement]=np.maximum(heat[disagreement],color)
     dx=col*416+side*208;diff.paste(Image.fromarray(heat),(dx,oy+18));dd.text((dx+3,oy),f'{direction} {col+1} '+('preset estimate' if side else 'before'),fill='white')
  overlay.save(r/(g+'_'+layout+'_overlay.png'));diff.save(r/(g+'_'+layout+'_difference.png'))
# Actual current female base + overlay, with the proposed coupled move separately indicated in JSON.
for layout in rows:
 board=Image.new('RGB',(1040,1456),(35,35,38));d=ImageDraw.Draw(board);d.text((4,5),'CURRENT female medium + clothing. Native frame extraction; original files unchanged.',fill='white')
 for row,direction in enumerate(rows[layout]):
  for col in range(5):
   base=Image.fromarray(cache[key('Female',layout,'Medium_Brown',row,col)]);cloth=Image.fromarray(cache[key('Outfit',layout,'default_female',row,col)]);composite=Image.alpha_composite(base,cloth);board.paste(composite,(col*208,58+row*354),composite);d.text((col*208+4,40+row*354),f'{direction} {col+1}',fill='white')
 board.save(r/('Female_'+layout+'_clothing_registration.png'))
print('Created 4 registration overlays, 4 difference boards and 2 clothing boards.')
