from pathlib import Path
import json,numpy as np
r=Path('artifacts/alignment_audit');source=(r/'audit_alignment.py').read_text();exec(source[:source.index('inventory=[]')]);cache=np.load(r/'diagnostic_frames.npz');motion=[];summaries=[]
for gender in ['Female','Male']:
 for layout in ROWS:
  group=[]
  for row,direction in enumerate(ROWS[layout]):
   ref=feature(cache['|'.join(map(str,(gender,layout,'Medium_Brown',row,0)))])
   for col in range(5):
    a=cache['|'.join(map(str,(gender,layout,'Medium_Brown',row,col)))];votes={name:register(ref,feature(a),roi,radius=20) for name,roi in ROIS.items()}
    item=dict(gender=gender,layout=layout,direction=direction,frame=col+1,landmarks_relative_to_frame1=votes,proposed_common_offset_px=[0,0],status='preserve_authored_motion_pending_manual_review',reason='A rigid shift across different walking poses can be intentional body sway or bob; registration alone cannot establish intent.')
    motion.append(item);group.append(item)
  columns=[]
  for col in range(5):
   estimates=[item['landmarks_relative_to_frame1'][name]['offset'][0] for item in group if item['frame']==col+1 for name in ['head','torso']]
   dx=int(np.median(estimates));columns.append(dict(frame=col+1,optional_common_translation_px=[dx,0],horizontal_votes=estimates,vote_range=[min(estimates),max(estimates)],status='review_only_column_origin_hypothesis',note='Applies equally to all directions and appearance presets in this gender/layout, and to female clothing. Vertical motion is preserved. Not an automatic correction.'))
  summaries.append(dict(gender=gender,layout=layout,columns=columns))
  print(gender,layout,[x['optional_common_translation_px'] for x in columns],flush=True)
(r/'animation_motion.json').write_text(json.dumps(motion,indent=2));(r/'column_origin_hypotheses.json').write_text(json.dumps(summaries,indent=2))
