# R-universe registry entry (prepared, not applied)

`packages.json.entry` is the single entry to **append** to the `packages.json` of the repository
`menshikovs/menshikovs.r-universe.dev`. That file currently contains the `termr` entry
(`https://github.com/menshikovs/termr`); it must be preserved. A merged file would look like:

```json
[
  {"package": "termr", "url": "https://github.com/menshikovs/termr"},
  {"package": "factorizednoise", "url": "https://github.com/menshikovs/factorizednoise-r", "branch": "*release"}
]
```

(Check the live file first: keep `termr` exactly as it is there; do not copy the line above blindly.)

`"branch": "*release"` makes R-universe build the latest GitHub release tag, so a release `v0.1.0` of
`factorizednoise-r` must exist before the build starts. Nothing in this repository modifies the registry.
