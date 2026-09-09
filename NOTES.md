# Brittle experiment notes

Measurements below were taken on 2026-09-09 in the development container: Ruby 4.0.6,
Linux 6.8.0-117-generic, and aarch64.

| Check | Result |
| --- | --- |
| `error!` argument | `Errno::ENOSPC` is accepted and Ruby receives `Errno::ENOSPC`. |
| `allow!(10)` | Ruby reports the full 100-byte `File.write` as successful, but the file contains 90 bytes. The emulated first 10 bytes are not written. |
| marker syscall | `File.exist?` emits `newfstatat(AT_FDCWD, path, ...)` for both marker paths. |
| target output | Output while armed is also a `write`; every harness disarms before printing its result. |
| notify overhead | 10,000 `/dev/null` writes took 2.32 ms normally and 316.89 ms when continued through notifications: about 31.46 us per write. |
| kernel requirement | Pass-through notifications require `continue!`, so Brittle requires Linux 5.5 or newer despite errno responses being available since 5.0. |

`allow!(n)` is useful for observing callers' response to a short return, but it is not a
faithful partial-write emulator because the reported prefix is dropped. Such scenarios are marked
`realistic: false` and must not be reported as an upstream data-corruption bug without reproduction
under a real short write.
