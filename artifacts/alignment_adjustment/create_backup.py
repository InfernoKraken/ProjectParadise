from pathlib import Path
import hashlib,json,shutil,uuid,struct
from PIL import Image
root=Path.cwd();out=root/'artifacts/alignment_adjustment';out.mkdir(exist_ok=True)
backup=out/('backup_2026-11-30_'+uuid.uuid4().hex[:8]);backup.mkdir()
inventory=json.loads((root/'artifacts/alignment_audit/inventory.json').read_text());entries=[]
paths=[Path(x['path']) for x in inventory]+[Path(p) for p in ['world/player_sprite_frames.gd','world/outfit_data.gd','world/main.gd','data/outfits/default_female.tres']]
for rel in list(paths):
 sidecar=Path(str(rel)+'.import')
 if sidecar.exists():paths.append(sidecar)
for rel in paths:
 src=root/rel;dest=backup/rel;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(src,dest);digest=hashlib.sha256(src.read_bytes()).hexdigest();assert hashlib.sha256(dest.read_bytes()).hexdigest()==digest
 old=next((x['sha256'] for x in inventory if x['path']==rel.as_posix()),None)
 entries.append(dict(path=rel.as_posix(),sha256=digest,bytes=src.stat().st_size,matches_audit=old==digest if old else None))
manifest=dict(backup=backup.relative_to(root).as_posix(),files=entries)
(backup/'BACKUP_MANIFEST.json').write_text(json.dumps(manifest,indent=2));(out/'current_backup.json').write_text(json.dumps(manifest,indent=2))
print('VERIFIED BACKUP',backup,'files',len(entries),'changed since audit',[x['path'] for x in entries if x['matches_audit'] is False])
for p in (root/'assets/trainers/player/female').glob('Diagonal_*.png'):
 im=Image.open(p);print(p.name,im.mode,im.size,{k:str(v)[:100] for k,v in im.info.items()})
