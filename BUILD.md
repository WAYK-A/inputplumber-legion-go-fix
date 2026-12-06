# Reproducible Build

The prebuilt binary (attached to GitHub Releases as
`inputplumber-0.79.3-steamos-x86_64`) was produced as follows. Anyone can
verify or rebuild it byte-for-byte from the same sources.

## Sources

* Upstream: [ShadowBlip/InputPlumber](https://github.com/ShadowBlip/InputPlumber),
  commit `7b69754` (`fix(Hardware Support): Tune HIDRAW source driver poll rates`,
  right after the 0.85.0 release chore). This is the only upstream revision the
  patch applies to cleanly — release tags 0.78.x-0.85.0 and current `main`
  (where `src/drivers/lego/` was restructured) both fail `git apply --check`.
* Patch: `inputplumber-legiongo.patch` from this repository (originally by
  [QQCry](https://github.com/QQCry/inputplumber-legion-go-fix), MIT).

## Steps

```bash
git clone https://github.com/ShadowBlip/InputPlumber.git
cd InputPlumber
git checkout 7b69754
git apply /path/to/inputplumber-legiongo.patch
cargo build --release --bin inputplumber
# -> target/release/inputplumber
```

## Toolchain used for the published binary

* Rust 1.100.1 (stable, 20ddd0171 2026-11-25), `cargo build --release`
* Resulting binary: `inputplumber 0.79.3` (version string from Cargo.toml at
  that commit)

## Verifying the published binary

```bash
sha256sum inputplumber-0.79.3-steamos-x86_64
# must equal the value in SHA256SUMS
strings inputplumber-0.79.3-steamos-x86_64 | grep "Enabling internal gyroscope"
# must print: Enabling internal gyroscope and accelerometer.
```

## Publishing a new binary

`publish-release.sh` uploads the binary as a Release asset:

```bash
export GITHUB_TOKEN=<token with repo scope>
bash publish-release.sh v0.79.3-steamos path/to/inputplumber
```

## Runtime dependencies on SteamOS 3.9.x

`libudev.so.1`, `libiio.so.0` (with `libserialport.so.0`), glibc — all already
present on SteamOS 3.9.5 since the stock `inputplumber 0.78.0-1` links the
same libraries. No extra packages are required.
