"""Reproduce diagnostic-only audit outputs; never writes production assets."""
from pathlib import Path
import subprocess,sys
root=Path(__file__).resolve().parents[2]
folder=Path(__file__).resolve().parent
stages=['audit_alignment.py','classify_proposals.py','refine_motion.py','check_clipping.py','inspect_crop_continuation.py','propose_shared_recovery.py','check_alpha_fringe.py','check_full_alpha.py','finalize_results.py','refresh_recovery_preview.py','make_diagnostics.py','write_report.py']
for stage in stages:
    subprocess.run([sys.executable,str(folder/stage)],cwd=root,check=True)
cache=folder/'diagnostic_frames.npz'
if cache.exists(): cache.unlink()
print('Audit complete. No corrected atlas or production change was written.')
