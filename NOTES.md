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

## Finding: Logger leaks a descriptor when its header write fails

`brittle sweep harness/logger.rb --syscall write --errno ENOSPC --at 1..8` found a one-fd
increase at `at=1`. The generated journal recorded `fd_before=7`, `fd_after=8`, and `verdict=leak`.

The behavior reproduces without seccomp on a full 64 KiB tmpfs. Five failed `Logger.new` calls
increase the descriptor count from 6 to 11. `Logger::LogDevice#create_logfile` opens and locks the
new file, then lets a header-write exception escape without closing the local `logdev`.

See [`findings/logger-enospc-fd-leak.md`](findings/logger-enospc-fd-leak.md) for the upstream report
draft and [`verify/logger_enospc.rb`](verify/logger_enospc.rb) for the real-condition check.

## Catalog sweep

The full `script/sweep_catalog` run completed all 500 deterministic cases (`at=1..20`):

- Logger header writes leaked one fd for both `ENOSPC` and `EDQUOT` at occurrence 1.
- Logger swallowed the same errors for the log-message write at occurrence 2, leaving the expected
  message absent; the harness classified this as `corrupt`.
- `Net::HTTP` translated `connect` `ETIMEDOUT` into `Net::OpenTimeout`, which its harness accepts.
- Synthetic short `write` corrupted output and signal-less `EINTR` led to `ENOTCONN`; both scenarios
  are marked unrealistic and were excluded from upstream findings.
- All remaining scoped cases were classified as expected.
