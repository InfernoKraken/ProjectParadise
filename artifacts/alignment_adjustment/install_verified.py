from pathlib import Path
import hashlib,json,shutil
root=Path.cwd();out=root/'artifacts/alignment_adjustment';manifest=json.loads((out/'correction_manifest.json').read_text());backup=root/manifest['backup'];staged=out/'corrected'
for entry in manifest['files']:
 rel=Path(entry['path']);assert hashlib.sha256((root/rel).read_bytes()).hexdigest()==entry['original_sha256'];assert hashlib.sha256((backup/rel).read_bytes()).hexdigest()==entry['original_sha256'];assert hashlib.sha256((staged/rel).read_bytes()).hexdigest()==entry['corrected_sha256']
for entry in manifest['files']:
 rel=Path(entry['path']);shutil.copy2(staged/rel,root/rel);assert hashlib.sha256((root/rel).read_bytes()).hexdigest()==entry['corrected_sha256']
manifest['production_installed']=True;(out/'correction_manifest.json').write_text(json.dumps(manifest,indent=2))
changed={entry['path'] for entry in manifest['files']}
for entry in json.loads((out/'current_backup.json').read_text())['files']:
 if entry['path'] not in changed:assert hashlib.sha256((root/entry['path']).read_bytes()).hexdigest()==entry['sha256'],entry['path']
print('INSTALLED: 4 diagonal female bases + matching diagonal clothing. All other source PNGs and controller/resource files unchanged.')
