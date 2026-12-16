from pathlib import Path
from PIL import Image,ImageFilter
import numpy as np,json
root=Path.cwd();out=root/'artifacts/alignment_adjustment';b=json.loads((out/'current_backup.json').read_text());backup=root/b['backup'];src=(root/'artifacts/alignment_audit/check_clipping.py').read_text();exec(src[src.index('def flood'):src.index('checks=[]')])
# The definitions above do not mutate images; inspect character/label ownership at the two left borders.
for row in [0,2]:
 p=backup/'assets/trainers/player/female/Diagonal_FemalePlayer_Dark_Black_Base.png';a=np.array(Image.open(p).convert('RGBA'));y=[48,362,678,1008][row];h=[314,316,330,328][row];patch=a[y:y+h,120:320];mask=patch[:,:,3]>128;yy,xx=np.nonzero(mask);idx=np.argmin((xx-104)**2+(yy-160)**2);body=flood(mask,(yy[idx],xx[idx]));other=mask&~body
 def distance(m):
  d=np.full(m.shape,50,dtype=int)
  for n in reversed(range(10)):d[np.array(Image.fromarray((m*255).astype('uint8')).filter(ImageFilter.MaxFilter(n*2+1)))>0]=n
  return d
 db=distance(body);do=distance(other)
 for radius in [2,3,4,6,8]:
  owned=(db<=radius)&(db<do)&(patch[:,:,3]>0);oy,ox=np.nonzero(owned)
  print('row',row,'radius',radius,'bbox',[int(ox.min()+120),int(oy.min()+y),int(ox.max()+121),int(oy.max()+y+1)],'fringe alpha beyond2',np.unique(patch[:,:,3][owned&(db>2)],return_counts=True))
p=backup/'assets/trainers/player/data/outfits/Clothing_Default_Female_Diagonal.png';print('clothing png info',Image.open(p).info)
