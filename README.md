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
