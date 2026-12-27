# Transcription mot à mot (faster-whisper small, français) : a16.wav -> words.json
import json,wave,numpy as np
from faster_whisper import WhisperModel
m=WhisperModel('small',device='cpu',compute_type='int8',cpu_threads=2)
wf=wave.open('a16.wav');a=np.frombuffer(wf.readframes(wf.getnframes()),np.int16).astype(np.float32)/32768
seg,_=m.transcribe(a,language='fr',word_timestamps=True,vad_filter=True)
W=[[w.start,w.end,w.word] for s in seg for w in s.words]
json.dump(W,open('words.json','w'),ensure_ascii=False)
for w in W:print(f'{w[0]:7.2f} {w[1]:7.2f} {w[2]}')
