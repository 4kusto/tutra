# tutra (WIP)

A compositor implementation built on the `Wlroots` library.

## Run

```bash
nix develop
lake build
./.lake/build/bin/tutra
```

To run in headless mode:

```bash
WLR_BACKENDS=headless ./.lake/build/bin/tutra
```

## Pointer focus mode

Mouse cursor focus mode can be selected with `TUTRA_POINTER_FOCUS`.

```bash
# default
TUTRA_POINTER_FOCUS=click ./.lake/build/bin/tutra

# focus follows pointer hover
TUTRA_POINTER_FOCUS=hover ./.lake/build/bin/tutra
```

## App launch notes

`tutra` spawn commands now apply fallback session environment values for DBus/Wayland:

- `DBUS_SESSION_BUS_ADDRESS` (fallback to `unix:path=${XDG_RUNTIME_DIR}/bus`)
- `XDG_SESSION_TYPE=wayland`
- `XDG_CURRENT_DESKTOP=tutra`

ss