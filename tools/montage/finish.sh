#!/bin/sh
# Assemble : vidéo détourée sous-titrée (vp.mp4) + écran récap (recap.png, 9 s, fondu 0,6 s) + voix seule (voice.wav), sans musique -> final.mp4
set -e
D=$(python3 -c "import json;print(json.load(open('cfg.json'))['dur'])")
ffmpeg -v error -y -loop 1 -framerate 30 -i recap.png -t 9 -vf format=yuv420p -c:v libx264 -preset veryfast -crf 18 recap.mp4
O=$(python3 -c "print($D-0.3)")
ffmpeg -v error -y -i vp.mp4 -i recap.mp4 -filter_complex "[0:v]trim=0:$(python3 -c "print($D+0.3)"),setpts=PTS-STARTPTS[a];[1:v]setpts=PTS-STARTPTS[b];[a][b]xfade=transition=fade:duration=0.6:offset=$O,format=yuv420p[v]" -map "[v]" -c:v libx264 -preset veryfast -crf 20 vfin.mp4
T=$(ffprobe -v error -show_entries format=duration -of csv=p=0 vfin.mp4)
ffmpeg -v error -y -i vfin.mp4 -i voice.wav -filter_complex "[1:a]apad,atrim=0:$T[a]" -map 0:v -map "[a]" -c:v copy -c:a aac -b:a 160k -movflags +faststart final.mp4
