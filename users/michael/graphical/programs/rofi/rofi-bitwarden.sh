#!/bin/env sh

output=$(rofi-rbw 2>&1)
status=$?

if [ $status -eq 0 ]; then

	echo "$output" | wl-copy
else

	notify-send "t1" -a "rofi-rbw Error" "$output" -r 91190 -t 2200
fi
