# adb: Android phone not visible in `adb devices` (NixOS)

- Check the USB bus first: look for the vendor ID in
  `/sys/bus/usb/devices/*/idVendor` (Samsung = 04e8). If present, inspect the
  interfaces (`bInterfaceClass`/`bInterfaceSubClass`/`bInterfaceProtocol` under
  the device dir). ADB = class ff, subclass 42 (0x42), protocol 01; MTP =
  class 06.
- No ff/42/01 interface → the phone is not offering ADB at all: enable
  Developer options → USB debugging, then UNPLUG/REPLUG the cable
  (re-enumeration is what makes the ADB interface appear), and accept the
  "Allow USB debugging" dialog on the phone.
- Device-node permissions: check `getfacl /dev/bus/usb/<bus>/<dev>` first; a
  user ACL (`user:<name>:rw-`) means permissions are fine — don't chase udev
  rules before ruling this out.
- `unauthorized` in `adb devices` = the authorization dialog is still pending
  on the phone.
