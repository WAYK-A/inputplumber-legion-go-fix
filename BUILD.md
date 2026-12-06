# Reproducible Build

The release zip attached to GitHub Releases
(`legion-go-gyro-fix-steamos-v0.79.3.zip`) contains the patched binary
produced as follows. Anyone can verify or rebuild it byte-for-byte from the
same sources.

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
sha256sum inputplumber
# must equal the value in SHA256SUMS
strings inputplumber | grep "Enabling internal gyroscope"
# must print: Enabling internal gyroscope and accelerometer.
```

## Publishing a new release zip

`publish-release.sh` creates a Release and uploads the zip as its asset:

```bash
export GITHUB_TOKEN=<token with repo scope>
bash publish-release.sh v0.79.3-steamos legion-go-gyro-fix-steamos-v0.79.3.zip
```

## Runtime dependencies on SteamOS 3.9.x

`libudev.so.1`, `libiio.so.0` (with `libserialport.so.0`), glibc — all already
present on SteamOS 3.9.5 since the stock `inputplumber 0.78.0-1` links the
same libraries. No extra packages are required.
