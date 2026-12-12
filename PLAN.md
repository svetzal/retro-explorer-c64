# Active plan

Keep this file limited to open work. Remove each item when its acceptance
criteria are met. Keep its evidence in the relevant guide or example. Nobody
is working on these items now unless the item says so.

## Continue from here

Read [AGENTS.md](AGENTS.md), then choose one open item below. Use the
[guidance map](guidance/README.md) for the current guides. Preserve the
ignored `local/` and `build/` folders and the prepared `.venv`.

## Open work

- **The emulator choice.** VICE (`x64sc`) is the emulator for now. The choice
  stays open until experience with this starter confirms it or shows a
  better one. Record the controls and measurements that VICE gives in
  [the evidence the tools collect](guidance/starter/toolchain.md#evidence-the-tools-collect),
  each with a check that has a failure control.
- **The C64 Ultimate as a physical target.** The machine has an API that can run
  a program, read and write memory and press keys. It can also send its picture
  and sound.
  [The C64 Ultimate guide](guidance/starter/c64-ultimate.md) describes its use
  with `curl`, and says which calls are tested. No tool in `scripts/` uses it
  yet, so no check repeats a result on the machine. An integration belongs under
  `scripts/`, as [the rules for scripts](scripts/AGENTS.md) describe. Each result
  must name the device. A result from it does not establish behaviour on every
  C64.
- **Technique guides.** There are none yet. The first guides come from labs
  and BUILD work, as the [technique index](guidance/techniques/README.md)
  describes. Do not write guides ahead of a concrete need.
- **Examples beyond a first screen.** A first example sets up a screen. Each
  later example comes from a lab or a project that needs it. Obey
  [the rules for examples](examples/AGENTS.md).
- **Reference collection.** Choose the first sources in `resources.json`.
  Check the conversion quality of the difficult pages, such as register
  tables and assembly listings.
- **Host onboarding.** No check establishes the first run on a clean host.
  Linux host onboarding is not checked. Record the result for each host in
  [supported hosts](guidance/starter/toolchain.md#supported-hosts).
- **The `c64-pal` target.** Its timing needs its own checks. A result on
  `c64-ntsc`, the default, does not establish `c64-pal` behaviour.
