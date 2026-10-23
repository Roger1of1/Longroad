import json, subprocess
from pathlib import Path
import numpy as np
from PIL import Image

root = Path(__file__).resolve().parents[1]
video = root / 'Evidence/native-app-2d.mp4'
probe = json.loads(subprocess.check_output(['ffprobe','-v','error','-select_streams','v:0','-show_frames','-show_entries','frame=best_effort_timestamp_time','-of','json',str(video)]))
times = [float(f['best_effort_timestamp_time']) for f in probe['frames']]
raw = subprocess.check_output(['ffmpeg','-v','error','-i',str(video),'-vf','crop=900:900:153:534,scale=84:84','-fps_mode','passthrough','-f','rawvideo','-pix_fmt','rgb24','pipe:1'])
frames = np.frombuffer(raw, dtype=np.uint8).reshape((-1,84,84,3)).astype(np.float32)
templates = np.stack([np.asarray(Image.open(root / f'Evidence/font-renders/font-{i}.png').convert('RGB').resize((84,84),Image.Resampling.LANCZOS),dtype=np.float32) for i in range(30)])
templates = templates[:,8:73,17:67,:]
observations = []
for timestamp, frame in zip(times, frames):
    if not 1.0 <= timestamp <= 6.5: continue
    errors = ((templates-frame[8:73,17:67,:])**2).mean(axis=(1,2,3))
    observations.append({'t':timestamp,'pose':int(errors.argmin()),'rmse':round(float(errors.min()**.5),2)})
changes = [observations[0]] + [b for a,b in zip(observations,observations[1:]) if a['pose'] != b['pose']]
intervals = np.diff([x['t'] for x in changes])
result = {'scope':'iOS 26.2 simulator IN-APP timer-font engine, not Home Screen or physical iPhone',
          'observedDistinctPoses':len(set(o['pose'] for o in observations)),
          'windowSeconds':round(observations[-1]['t']-observations[0]['t'],4),
          'poseTransitions':len(changes)-1,
          'observedTransitionsPerSecond':round((len(changes)-1)/(observations[-1]['t']-observations[0]['t']),2),
          'medianPoseIntervalSeconds':round(float(np.median(intervals)),4),
          'maxPoseIntervalSeconds':round(float(intervals.max()),4),
          'medianTemplateRMSE':round(float(np.median([o['rmse'] for o in observations])),2),
          'changes':changes}
(root / 'Evidence/native-app-measurement.json').write_text(json.dumps(result,indent=2))
print(json.dumps({k:v for k,v in result.items() if k!='changes'},indent=2))
