#!/bin/bash
set -e
cd /private/tmp/claude-501/-Users-scottpope/d1abb372-baed-4716-9900-e80b60c793ed/scratchpad

seg() { # take start end name
  ffmpeg -y -loglevel error -loop 1 -i "bg_$4.png" -ss "$2" -to "$3" -i "$1" -filter_complex \
    "[1:v]crop=1100:480:1465:0,scale=1040:454[pane];[0:v][pane]overlay=20:733:shortest=1,fps=30,format=yuv420p" \
    -an -c:v libx264 -crf 20 -preset medium "$4.mp4"
}

seg takeA.mov 1.5 7.0  s1
seg takeA.mov 7.3 12.5 s2
seg takeB.mov 1.5 8.0  s3
seg takeC.mov 1.5 7.0  s4
seg takeD.mov 1.5 6.5  s5
seg takeE.mov 1.5 7.5  s6

printf "file 's1.mp4'\nfile 's2.mp4'\nfile 's3.mp4'\nfile 's4.mp4'\nfile 's5.mp4'\nfile 's6.mp4'\n" > list.txt
ffmpeg -y -loglevel error -f concat -safe 0 -i list.txt -c copy /Users/scottpope/Desktop/claude-buddy-reel.mp4
echo BUILT
