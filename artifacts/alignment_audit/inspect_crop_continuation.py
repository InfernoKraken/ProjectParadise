from pathlib import Path
from PIL import Image
import numpy as np,json
r=Path('artifacts/alignment_audit');src=(r/'check_clipping.py').read_text();exec(src[src.index('def flood'):src.index('checks=[]')]);checks=json.loads((r/'clipping_and_overlap.json').read_text());X=[144,320,518,716,918,1106];Y=[48,362,678,1008,1336];rows={'cardinal':['down','up','left','right'],'diagonal':['down_right','down_left','up_right','up_left']};imagecache={};results=[]
for check in checks:
 if not any(check['existing_substantive_edge_contacts'].values()):continue
 g=check['gender'];layout=check['layout'];preset=check['preset'];row=rows[layout].index(check['direction']);col=check['frame']-1
 p=Path('assets/trainers/player/data/outfits')/('Clothing_Default_Female'+('_Diagonal' if layout=='diagonal' else '')+'.png') if check['kind']=='clothing' else Path('assets/trainers/player')/g.lower()/(('Diagonal_' if layout=='diagonal' else '')+g+'Player_'+preset+'_Base.png')
 if str(p) not in imagecache:imagecache[str(p)]=np.array(Image.open(p).convert('RGBA'))
 image=imagecache[str(p)];ox=max(0,X[col]-24);oy=max(0,Y[row]-24);right=min(image.shape[1],X[col+1]+24);bottom=min(image.shape[0],Y[row+1]+24);mask=image[oy:bottom,ox:right,3]>128
 inside=np.zeros(mask.shape,bool);inside[Y[row]-oy:Y[row+1]-oy,X[col]-ox:X[col+1]-ox]=True
 owned=np.zeros(mask.shape,bool);foreign=np.zeros(mask.shape,bool)
 if check['kind']=='base':
  yy,xx=np.nonzero(mask);tx=X[col]+(X[col+1]-X[col])/2-ox;ty=Y[row]+190-(336-(Y[row+1]-Y[row]))-oy;i=int(np.argmin((xx-tx)**2+(yy-ty)**2));owned=flood(mask,(yy[i],xx[i]))
 else:
  remaining=mask.copy()
  while remaining.any():
   sy,sx=np.argwhere(remaining)[0];piece=flood(remaining,(sy,sx));remaining[piece]=False
   if piece.sum()<32:continue
   if np.count_nonzero(piece&inside)/piece.sum()>=.5:owned|=piece
   else:foreign|=piece
 bb=bbox(owned);globalbb=[bb[0]+ox,bb[1]+oy,bb[2]+ox,bb[3]+oy]
 touches=bool(owned[0].any() or owned[-1].any() or owned[:,0].any() or owned[:,-1].any())
 dxrange=[X[col]-globalbb[0],X[col+1]-globalbb[2]];dyrange=[Y[row]-globalbb[1],Y[row+1]-globalbb[3]]
 candidate=[max(dxrange[0],min(0,dxrange[1])),max(dyrange[0],min(0,dyrange[1]))] if dxrange[0]<=dxrange[1] and dyrange[0]<=dyrange[1] and not touches else None
 result=dict(kind=check['kind'],gender=g,layout=layout,preset=preset,direction=check['direction'],frame=col+1,source_component_bbox=globalbb,source_extract=[X[col],Y[row],X[col+1],Y[row+1]],owned_opaque_pixels_outside_extract=int(np.count_nonzero(owned&~inside)),foreign_component_pixels_inside_extract=int(np.count_nonzero(foreign&inside)),component_touches_context_boundary=touches,whole_frame_fit_dx_range=dxrange,whole_frame_fit_dy_range=dyrange,minimal_individual_fit_translation_px=candidate)
 results.append(result)
 print(g,layout,preset,check['direction'],col+1,'outside',result['owned_opaque_pixels_outside_extract'],'foreign',result['foreign_component_pixels_inside_extract'],'bounds',globalbb,'fit',candidate,'patch_boundary',touches,flush=True)
(r/'extended_crop_findings.json').write_text(json.dumps(results,indent=2))
