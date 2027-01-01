# How Locale settings works

- `timedatectl set-timezone` alone doesn't last: `/etc` is an overlay on a
  tmpfs, reset at every reboot. The app writes the real root filesystem
  through a bind mount of `/`, and sets the overlay's copy with
  `timedatectl`, which applies at once. It never unmounts anything.
- The keyboard layouts are those of xochitl's display plugin (`libepaper`),
  which reads `InputLocale`, then the Type Folio's language, before falling
  back to English (US).

