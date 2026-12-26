# Locale settings

Set a reMarkable Paper Pro or Paper Pro Move's time zone and keyboard
layout, from the tablet. An [AppLoad](https://github.com/asivery/rm-appload)
app, for [reNix](https://github.com/cyprienruffino/reNix).

The tablet's system runs on UTC, so the time it shows outside xochitl's own
screens, such as a clock in the quick settings, is in UTC. So is the time in
an SSH session.

## Installing

With reNix, in your tablet's configuration:

```nix
remarkable.localeSettings.enable = true;
```

Settings can also come from the configuration. The app then shows them,
and can't change them:

```nix
remarkable.localeSettings = {
  enable = true;
  timezone = "Europe/Paris";   # a zone below /usr/share/zoneinfo
  keyboardLayout = "fr_FR";    # or "auto"; see below for the names
};
```

A switch sets the keyboard layout, as it's in `/home`. It never writes the
root filesystem, so it only warns when the tablet's time zone isn't the
configuration's: tap **Set** in the app to apply it.

## Using it

Open **Locale settings** in AppLoad.

- **Time zone:** tap **Change**, then a region and a city. It applies at
  once, to xochitl and to every program started afterwards. The time zone is
  `/etc/localtime` on the root filesystem, which the app writes when you
  tap.

  An OS update replaces the root filesystem, and resets the time zone to
  UTC. The app then offers to set yours again.
- **Keyboard layout:** the layout xochitl uses for keyboards plugged in or
  paired over Bluetooth, and for the Type Folio. These are the nine layouts
  xochitl has: English (US), English (UK), French, German, Italian, Spanish,
  Danish, Norwegian, and Swedish and Finnish. **Automatic** is the Type
  Folio's language, or English (US) for other keyboards. A layout applies
  the next time a keyboard connects. It's xochitl's `InputLocale` setting,
  in `~/.config/remarkable/xochitl.conf`, so an OS update keeps it.

Over SSH, as root, the app's backend does the same:

```
~/xovi/exthome/appload/locale-settings/backend/locale-settings status|zones|timezone ZONE|keyboard LOCALE|auto
```

`keyboard` takes xochitl's names for its layouts: `en_US`, `en_UK`,
`fr_FR`, `de_DE`, `it_IT`, `es_ES`, `no_DK` (Danish), `no_NO`
(Norwegian), `no_SV` (Swedish and Finnish).

## Notes

- `timedatectl set-timezone` alone doesn't last: `/etc` is an overlay on a
  tmpfs, reset at every reboot. The app writes the real root filesystem
  through a bind mount of `/`, and sets the overlay's copy with
  `timedatectl`, which applies at once. It never unmounts anything.
- The keyboard layouts are those of xochitl's display plugin (`libepaper`),
  which reads `InputLocale`, then the Type Folio's language, before falling
  back to English (US).

## Licence

MIT.
