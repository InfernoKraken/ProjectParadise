from pathlib import Path
import json
r=Path('artifacts/alignment_audit');shared=json.loads((r/'shared_crop_recovery_proposals.json').read_text());fringe={x['id']:x for x in json.loads((r/'alpha_fringe_validation.json').read_text())};full={x['id']:x for x in json.loads((r/'full_alpha_connectivity_validation.json').read_text())}
for g in shared:
 g['opaque_only_offset_px']=g['proposed_offset_px'];g['proposed_offset_px']=fringe[g['id']]['shared_fringe_safe_offset_px'];g['all_members_fit']=g['proposed_offset_px'] is not None
 g['status']='conditional_shared_hair_recovery_candidate' if g['all_members_fit'] else 'blocked_no_fringe_safe_shared_translation_with_current_extraction'
 g['confidence']='High confidence in visible crop loss; translation remedy remains conditional on low-alpha pixel ownership review.'
 g['antialias_range_validation']=fringe[g['id']];g['full_alpha_connectivity_validation']=full[g['id']]
 g['note']='All production assets remain unchanged. All four female base presets and the matching outfit must receive the same integer delta. Two-pixel antialias neighbourhoods fit for the horizontal candidates. Full nonzero-alpha connectivity also joins neighbouring/label regions, so foreground ownership must be reviewed before any pixel transfer. The cardinal vertical repairs cannot fit their combined base/outfit fringes in the current crops.'
(r/'shared_crop_recovery_proposals.json').write_text(json.dumps(shared,indent=2))
records=json.loads((r/'per_frame_offsets.json').read_text());optional=[]
for x in records:
 g=next((g for g in shared if all(g[k]==x[k] for k in ['gender','layout','direction','frame'])),None)
 x['proposed_offset_px']=g['proposed_offset_px'] if g and g['proposed_offset_px'] is not None else [0,0];x['proposal_status']=g['status'] if g else ('optional_preset_candidate_only' if x['preset_registration_candidate_px']!=[0,0] else 'preserve')
 x['associated_clothing_offset_px']=x['proposed_offset_px'] if x['gender']=='Female' else None
 if g:x['shared_clothing_constraint']='Apply the same shared delta to all four female presets and the outfit. No appearance-specific overlay variant is needed for this shared move.' if g['all_members_fit'] else 'No shared vertical move preserves all base/outfit fringes within the existing crop. Hold for an extraction/layout decision.'
 if 'substantive_clipping_check' in x:x['preset_candidate_and_column_clipping_check']=x.pop('substantive_clipping_check')
 if 'combined_review_offset_px' in x:x['optional_combined_column_and_preset_estimate_px']=x.pop('combined_review_offset_px')
 if x['preset_registration_candidate_px']!=[0,0]:optional.append(x)
(r/'per_frame_offsets.json').write_text(json.dumps(records,indent=2));(r/'preset_registration_candidates.json').write_text(json.dumps(optional,indent=2));(r/'proposed_corrections.json').write_text(json.dumps(dict(shared_frame_candidates=shared,optional_preset_candidates=optional,note='Diagnostic proposals only; nothing has been applied. Prefer the conditional shared hair recovery candidates for an approval checkpoint. Do not apply common column normalization or preset-specific offsets automatically.'),indent=2))
clothing=json.loads((r/'clothing_offsets.json').read_text())
for x in clothing:
 g=next((g for g in shared if all(g[k]==x[k] for k in ['gender','layout','direction','frame'])),None);x['proposed_offset_px']=g['proposed_offset_px'] if g and g['proposed_offset_px'] is not None else [0,0];x['status']=g['status'] if g else 'preserve'
(r/'clothing_offsets.json').write_text(json.dumps(clothing,indent=2))
# Keep visual differences explicitly tied to optional preset registrations, not the shared crop proposals.
p=r/'make_diagnostics.py';s=p.read_text().replace("['proposed_offset_px'] if side", "['preset_registration_candidate_px'] if side").replace('BEFORE | PROPOSED integer shifts','BEFORE | OPTIONAL PRESET estimates').replace("('proposed' if side else 'before')", "('preset estimate' if side else 'before')");p.write_text(s)
# Refresh the shared silhouette preview using only the two feasible horizontal candidates.
s=(r/'propose_shared_recovery.py').read_text();s=s.replace("groups=[('diagonal','down_right',0,0,[4,0]),('diagonal','up_right',2,0,[5,0]),('cardinal','up',1,1,[0,-3]),('cardinal','up',1,2,[0,-1])]","groups=[('diagonal','down_right',0,0,[6,0]),('diagonal','up_right',2,0,[7,0])]")
s=s.replace('(1248,1456)','(1248,748)').replace("shared_crop_recovery_proposals.json", "recovery_preview_metadata.json")
(r/'refresh_recovery_preview.py').write_text(s)
print('Final classification: 2 conditional shared horizontal candidates; 2 blocked cardinal cases;',len(optional),'optional preset candidates.')
