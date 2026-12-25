# Working on this Horizon native mod

> **Build/test is hosted only:** use `ports/tools/gh-slice.sh` (`test/github-actions-<mod>`);
> the workflow runs fmt/clippy/test, package x2 + check/fits + e2e and uploads `hmod-package-<runid>`;
> `mirror` deploys the `.hmod`. Do not run local cargo/build/test/e2e; see `../_shared/github-actions-pipeline.md`.

This is a **flat SDK package** (mod API 0.2): `horizon-mod.toml` + `Cargo.toml` + `src/lib.rs`
(`impl mod_api::Hooks`) + `src/runtime.rs` (the carried camo rules and their tests) +
`src/camo_state.rs` (the pure parser of a stored camo state and its tests) + `assets/` + `data/`.
Horizon retired the `.hnmod` container in the mod-API merge (#16941), so there is no
`compatibility.json`, `mixins/<id>/`, `horizon-mixin.toml`, plan/injection schema or
`rust-toolchain.toml` here, and none of them should be recreated. The retired tree is at
`../_shared/evidence/framedblocks/retired-hnmod-0.1.0/`.

- **`src/runtime.rs` carries the retired bundle's rules** (it was byte-identical, sha256
  `26616be4…d525f`, until 0.2.2 renamed one variant: `Held::Block` → `Held::BlockItem`, sha256
  `d034d5da…8abd`, because `fits --build <other>` reads a bare `Block` as the SDK's
  non-constructible `type:Block` draft struct). The behaviour rules live there, `src/lib.rs` only
  converts SDK types to theirs. New rule → a test in `runtime.rs` (or in `camo_state.rs` when it is
  about a stored state); new glue → a private fn and a test in `lib.rs`.

- **A local type or variant named `Block`, `Item`, `Recipe`, `Config` or `Attached` fails `fits
  --build <other>`** with "can no longer be built with a literal" — the checker reads it as an SDK
  type. Rename it (`Held::BlockItem` is this port's).

- The block entity is a `BlockEntityPart` on `framedblocks:framed_cube`; its type is declared in
  `register` with `block_entity_type`, and the Part must also implement `BlockPart` (supertrait).
  The camo write is `BlockEntityRef::merge_data`; a removal writes empty strings, not absent keys.

- Only the API the SDK publishes: `cargo horizon-mod hooks <text>` finds the exact method; never
  guess a name, and record an API gap in `notes.md` instead of faking one.

- The delivered package is `framedblocks.hmod` **in the port root**, never in `target/`;
  `LICENSE` and `LICENSE-NOTICE.md` travel inside it.

- Keep the port separate from Horizon and horizon-mixins; never modify the pin checkouts, never
  commit binaries, exported sources or Minecraft assets, and never put Mojang files in the tree.

- `python3 ports/tools/check-skills.py --notes ports/framedblocks` must stay green, and
  `notes.md` records every claim with its command and output.
