"""Apply approved integer translations to original RGBA samples only."""
from pathlib import Path
from PIL import Image,ImageFilter,ImageDraw,PngImagePlugin
import numpy as np,json,hashlib,struct
ROOT=Path(__file__).resolve().parents[2];OUT=Path(__file__).resolve().parent
backup_info=json.loads((OUT/'current_backup.json').read_text());BACKUP=ROOT/backup_info['backup'];STAGE=OUT/'corrected'
JOBS=[(0,6,'down_right'),(2,7,'up_right')];Y=[48,362,678,1008,1336];X0,X1=144,320

def flood(mask,seed):
 seen=np.zeros(mask.shape,bool);stack=[seed];seen[seed]=True;h,w=mask.shape
 while stack:
  y,x=stack.pop()
  for yy,xx in ((y-1,x-1),(y-1,x),(y-1,x+1),(y,x-1),(y,x+1),(y+1,x-1),(y+1,x),(y+1,x+1)):
   if 0<=yy<h and 0<=xx<w and mask[yy,xx] and not seen[yy,xx]:seen[yy,xx]=True;stack.append((yy,xx))
 return seen

def dilate(mask,radius):return np.array(Image.fromarray((mask*255).astype('uint8')).filter(ImageFilter.MaxFilter(radius*2+1)))>0

def distance(mask,radius=8):
 out=np.full(mask.shape,radius+1,dtype=np.int16)
 for n in reversed(range(radius+1)):out[dilate(mask,n)]=n
 return out

def body_ownership(patch,row):
 opaque=patch[:,:,3]>128;yy,xx=np.nonzero(opaque);tx=112;ty=190-(336-(Y[row+1]-Y[row]));i=int(np.argmin((xx-tx)**2+(yy-ty)**2));body=flood(opaque,(int(yy[i]),int(xx[i])))
 # Keep detached tiny outline fragments with the figure, but never take label components.
 remaining=opaque&~body;near=dilate(body,8)
 while remaining.any():
  sy,sx=np.argwhere(remaining)[0];piece=flood(remaining,(int(sy),int(sx)));remaining[piece]=False
  touches=piece[:,0].any() or piece[:,-1].any() or piece[0].any() or piece[-1].any()
  if piece.sum()<64 and not touches and np.any(piece&near):body|=piece
 foreign=opaque&~body;db=distance(body);df=distance(foreign)
 # This boolean mask selects source pixels to MOVE; it never changes their alpha or colour.
 owned=(patch[:,:,3]>0)&(db<=8)&(db<df)
 mandatory=dilate(body,2)&(patch[:,:,3]>0)&(db<df)
 assert not np.any(mandatory&~owned)
 return owned,foreign,body,mandatory

def original_metadata(path):
 data=path.read_bytes();pos=8;pnginfo=PngImagePlugin.PngInfo();after=False;types=[]
 while pos<len(data):
  size=struct.unpack('>I',data[pos:pos+4])[0];kind=data[pos+4:pos+8];payload=data[pos+8:pos+8+size];types.append(kind.decode())
  if kind==b'IDAT':after=True
  if kind not in [b'IHDR',b'PLTE',b'IDAT',b'IEND',b'tRNS'] and kind[0]&32:pnginfo.add(kind,payload,after_idat=after)
  pos+=size+12
 return pnginfo,types

paths=[Path('assets/trainers/player/female')/('Diagonal_FemalePlayer_'+p+'_Base.png') for p in ['Medium_Brown','Light_Blonde','Light_Red','Dark_Black']]+[Path('assets/trainers/player/data/outfits/Clothing_Default_Female_Diagonal.png')]
manifest=[]
for rel in paths:
 original=np.array(Image.open(BACKUP/rel).convert('RGBA'));result=original.copy();allowed=np.zeros(original.shape[:2],bool);is_cloth='outfits' in rel.parts;details=[]
 for row,dx,direction in JOBS:
  y0,y1=Y[row:row+2]
  if is_cloth:
   patch=original[y0:y1,X0:X1];local=patch[:,:,3]>0;owned=np.zeros(original.shape[:2],bool);owned[y0:y1,X0:X1]=local;foreign=np.zeros(local.shape,bool);core=patch[:,:,3]>128;mandatory=local
  else:
   patch=original[y0:y1,120:X1];local,foreign,core,mandatory=body_ownership(patch,row);owned=np.zeros(original.shape[:2],bool);owned[y0:y1,120:X1]=local
  sy,sx=np.nonzero(owned);ty=sy;tx=sx+dx
  assert len(sx)>0 and tx.min()>=0 and tx.max()<original.shape[1]
  assert ty.min()>=y0 and ty.max()<y1
  assert tx.max()<X1,'Shoe/character enters the next atlas column'
  newmask=np.zeros(owned.shape,bool);newmask[ty,tx]=True
  collision=newmask&~owned&(original[:,:,3]>128)
  assert not collision.any(),f'Would overwrite unrelated opaque art in {rel}: {collision.sum()}'
  values=original[sy,sx].copy();result[owned]=0;result[ty,tx]=values;allowed|=owned|newmask
  assert np.array_equal(result[ty,tx],values),'Translation changed RGBA samples'
  if not is_cloth:
   assert np.array_equal(result[y0:y1,120:X1][foreign],original[y0:y1,120:X1][foreign]),'Label pixels changed'
  # Every visible anatomical pixel and its immediate fringe is copied, even when outside the old crop.
  py,px=np.nonzero(core);offset_x=X0 if is_cloth else 120;core_x=px+offset_x+dx
  assert core_x.min()>=X0 and core_x.max()<X1
  my,mx=np.nonzero(mandatory);mandatory_x=mx+offset_x+dx
  assert mandatory_x.min()>=X0 and mandatory_x.max()<X1,'Immediate antialias fringe does not fit'
  outside=(tx<X0)|(tx>=X1);outside_alpha=values[outside,3]
  details.append(dict(direction=direction,frame=1,translation_px=[dx,0],moved_nonzero_alpha_pixels=len(sx),exact_rgba_translation_verified=True,foreign_opaque_label_pixels_unchanged=True,core_and_immediate_fringe_fit_crop=True,remaining_faint_halo_pixels_outside_crop=int(outside.sum()),remaining_faint_halo_max_alpha=int(outside_alpha.max()) if len(outside_alpha) else 0,opaque_source_bbox=[int((px+offset_x).min()),int((py+y0).min()),int((px+offset_x).max()+1),int((py+y0).max()+1)]))
 assert not np.any(np.any(result!=original,axis=2)&~allowed)
 pnginfo,types=original_metadata(BACKUP/rel);dest=STAGE/rel;dest.parent.mkdir(parents=True,exist_ok=True);Image.fromarray(result).save(dest,pnginfo=pnginfo)
 reloaded=np.array(Image.open(dest).convert('RGBA'));assert np.array_equal(result,reloaded)
 # Every other extracted pose remains byte-for-byte unchanged, including cardinal atlases (not written).
 for row in range(4):
  for col,(left,right) in enumerate(zip([144,320,518,716,918],[320,518,716,918,1106])):
   if col==0 and row in [0,2]:continue
   assert np.array_equal(original[Y[row]:Y[row+1],left:right],reloaded[Y[row]:Y[row+1],left:right])
 manifest.append(dict(path=rel.as_posix(),original_sha256=hashlib.sha256((BACKUP/rel).read_bytes()).hexdigest(),corrected_sha256=hashlib.sha256(dest.read_bytes()).hexdigest(),atlas_size=[1106,1422],original_png_chunks=types,changed_pixels=int(np.count_nonzero(np.any(result!=original,axis=2))),other_frames_unchanged=True,translations=details))
 print('STAGED',rel,[(x['direction'],x['moved_nonzero_alpha_pixels'],x['remaining_faint_halo_max_alpha']) for x in details],flush=True)
(OUT/'correction_manifest.json').write_text(json.dumps(dict(backup=backup_info['backup'],files=manifest,production_installed=False),indent=2))
print('All five corrected atlases staged; production untouched until installation verification.')
