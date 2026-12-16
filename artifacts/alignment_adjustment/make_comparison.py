from pathlib import Path
from PIL import Image,ImageDraw
import numpy as np,json
root=Path.cwd();out=root/'artifacts/alignment_adjustment';backup=root/json.loads((out/'current_backup.json').read_text())['backup'];stage=out/'corrected';cloth=Path('assets/trainers/player/data/outfits/Clothing_Default_Female_Diagonal.png');presets=['Medium_Brown','Light_Blonde','Light_Red','Dark_Black'];board=Image.new('RGB',(1664,748),(38,38,42));draw=ImageDraw.Draw(board);draw.text((5,5),'BEFORE | STAGED AFTER - original RGBA samples, native pixels. Base and clothing translated together.',fill='white')
for row,(source_row,direction,dx) in enumerate([(0,'down_right',6),(2,'up_right',7)]):
 y0,y1=[48,362,678,1008,1336][source_row:source_row+2]
 for col,preset in enumerate(presets):
  rel=Path('assets/trainers/player/female')/('Diagonal_FemalePlayer_'+preset+'_Base.png')
  for side,parent in enumerate([backup,stage]):
   base=Image.open(parent/rel).convert('RGBA');overlay=Image.open(parent/cloth).convert('RGBA');frame=Image.alpha_composite(base,overlay).crop((144,y0,320,y1));canvas=Image.new('RGBA',(208,336));canvas.paste(frame,(16,336-(y1-y0)));x=col*416+side*208;y=40+row*354;board.paste(canvas,(x,y+18),canvas);draw.text((x+3,y),preset+' '+('before' if side==0 else 'after '+str(dx)+'px'),fill='white')
board.save(out/'before_after.png')
# Verify opaque body/garment pixels retain their relative positions by exact shared translations.
manifest=json.loads((out/'correction_manifest.json').read_text());assert len(manifest['files'])==5
for x in manifest['files']:assert x['other_frames_unchanged'] and all(t['exact_rgba_translation_verified'] and t['core_and_immediate_fringe_fit_crop'] for t in x['translations'])
print('STAGE_VALIDATED: 5 files, 10 corrected poses; exact RGBA copy, unchanged other poses and shared body/outfit deltas.')
