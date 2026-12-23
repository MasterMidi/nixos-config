# adb screencap black frames + reading real device state

- `adb exec-out screencap -p` captures **pure black** (~15-17KB PNG on a
  1080x2400 panel) when the device is locked — the keyguard window is
  FLAG_SECURE — or when the panel is off / mid-wake. `wm dismiss-keyguard`
  only dismisses non-secure (swipe) locks; a PIN/pattern lock needs a manual
  unlock. adb itself keeps working while locked (install, launch, logcat,
  shell are all fine).
- Notification/Quick Settings shade open? `adb shell cmd statusbar collapse`
  closes it with no side effects (unlike `input keyevent KEYCODE_BACK`,
  which can navigate back inside the app). Caveat: on Samsung One UI,
  `cmd statusbar expandSettings` opens the full **Settings activity**, not
  just the shade.
- Screen-off timeout experiments: `settings put system screen_off_timeout`
  may not take effect immediately on One UI, and an open shade keeps the
  screen awake — verify with `dumpsys power | grep mWakefulness` before
  concluding anything about wake behavior.
- When the user is actively using the phone, adb state changes race with
  their manual usage (theme, shade, foreground app change mid-test). Ask
  them to leave the device untouched during verification runs.
