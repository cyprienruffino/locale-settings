# Locale settings

Set the time zone and keyboard layout of a reMarkable Paper Pro or Paper
Pro Move, from the tablet.

## Features

- **Time zone**: the tablet's system runs on UTC, so the clock in the quick
  settings, or an SSH session, shows UTC. Pick a region and a city, and it
  applies at once.
- **Keyboard layout** for the Type Folio and keyboards plugged in or paired
  over Bluetooth: any of the nine layouts xochitl has.
- **After an OS update**, which resets the time zone to UTC, the app offers
  to set yours again.

**It writes the system partition** (`/etc/localtime`) when you set a time
zone. Nothing else on the system is changed.

## Install

You need a tablet in developer mode, with
[xovi](https://github.com/asivery/xovi) and
[AppLoad](https://github.com/asivery/rm-appload). The easiest way to get
them is [Vellum](https://github.com/vellum-dev/vellum-cli):
`vellum add appload`.

Then, from a PC, with the tablet connected over USB (or use its Wi-Fi
address instead of `10.11.99.1`):

```sh
curl -L https://github.com/cyprienruffino/locale-settings/releases/latest/download/locale-settings-aarch64.tar.gz | ssh root@10.11.99.1 'tar -xzf - -C /home/root/xovi/exthome/appload/'
```

and tap **Reload** in AppLoad's menu. SSH asks for the tablet's password,
shown in Settings, on the *Copyrights and licenses* page.

- **Update**: run the same command, with the app closed.
- **Uninstall**: `ssh root@10.11.99.1 rm -r /home/root/xovi/exthome/appload/locale-settings`.

### With reNix

If you use [reNix](https://github.com/cyprienruffino/reNix), it's built
in:

```nix
remarkable.localeSettings.enable = true;
```

Settings can also come from the configuration. The app then shows them,
and can't change them:

```nix
remarkable.localeSettings = {
  enable = true;
  timezone = "Europe/Paris";   # a zone below /usr/share/zoneinfo
  keyboardLayout = "fr_FR";    # or "auto"; names below
};
```

A switch sets the keyboard layout, but never writes the system partition:
it only warns when the time zone isn't the configuration's. Tap **Set** in
the app to apply it.

## Use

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

## More

[docs/how-it-works.md](docs/how-it-works.md): how the time zone is set,
and where the keyboard layouts come from.

## Licence

MIT.
