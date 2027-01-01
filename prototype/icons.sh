#!/bin/sh
# The small pictures beside the captions, taken of the finished heads: content/portraits. After tools/newhead.py, as often as you like.
cd "$(dirname "$0")"; T=$(mktemp -d)
SG1_MAP=${SG1_MAP:-M02D} SG1_PEOPLE=oneill,carter,jackson,tealc,grey,doctor,hammond,walter,thor,selmak SG1_ICONS=1 ./guard.sh ./run-test.sh "$T" "" 1024x1024
rm -r "$T"; ls ../content/portraits
