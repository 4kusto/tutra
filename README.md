# tutra (WIP)

A compositor implementation built on the `Wlroots` library.

## Run

```bash
nix develop
cd tutra
lake build
./.lake/build/bin/tutra
```

To run in headless mode:

```bash
WLR_BACKENDS=headless ./.lake/build/bin/tutra
```
