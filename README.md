# Brittle

Brittle deterministically injects errno responses and synthetic return values into syscalls made
by Ruby programs. It uses Linux seccomp user notifications through
[`seccomp-notify`](https://github.com/ydah/seccomp-notify).

> [!WARNING]
> Brittle deliberately breaks its target process. Use it only in isolated development and test
> environments, never in production.

## Requirements

- Linux 5.5 or newer
- x86_64 or aarch64
- Ruby 3.2 or newer
- A container or host that permits seccomp user notifications

Linux 5.0 can return synthetic errno values, but Brittle also needs `continue!` to pass unmatched
syscalls through, which requires Linux 5.5.

## Installation

Install the gem after its first release:

```bash
gem install brittle
```

For development, build the included container once and run commands through `bin/dev`:

```bash
docker build -f Dockerfile.dev -t brittle-dev .
bin/dev bundle exec exe/brittle doctor
```

## Usage

Harnesses call `Brittle.arm!` immediately before the operation under test and always call
`Brittle.disarm!` afterward. Startup, requires, and result output therefore pass through without
fault injection.

```ruby
require "brittle/marker"

result = nil
Brittle.arm!
begin
  File.write(ENV.fetch("BRITTLE_SANDBOX") + "/out.txt", "hello")
  result = "OK:out.txt:5"
rescue => error
  result = "ERR:#{error.class}:#{error.message}"
ensure
  Brittle.disarm!
end
puts result
```

Inject `ENOSPC` into the first armed `write`:

```bash
brittle run harness/file_write.rb --inject write --errno ENOSPC --at 1
```

Search every occurrence in a deterministic range:

```bash
brittle sweep harness/logger.rb \
  --syscall write --errno ENOSPC --fd-path /brittle- --at 1..20
```

Other selectors and scopes are available:

```bash
# Multiple exact occurrences
brittle run harness/file_write.rb --inject write --errno EDQUOT --at 3,7,11

# Every fifth matching call
brittle run harness/file_write.rb --inject write --errno ENOSPC --every 5

# Seeded probability
brittle run harness/file_write.rb \
  --inject write --errno ENOSPC --probability 0.1 --seed 42

# Path and destination scopes
brittle run harness/file_write.rb --inject openat --errno EMFILE --path /brittle-
brittle run harness/net_http.rb --inject connect --errno ECONNREFUSED --port 8080

# Synthetic successful return without executing the syscall
brittle run harness/syswrite_loop.rb --inject write --return-value 10 --at 1
```

Every run writes a JSON journal under `results/`. Journals include the scenario, environment,
injection events, stdout/stderr, artifact sizes and SHA-256 hashes, fd counts, and verdict. They can
be summarized or converted back into a command:

```bash
brittle report results/
brittle reproduce results/file_write-write-ENOSPC-1-....json
```

Verdicts are `expected`, `crash`, `swallowed`, `corrupt`, `leak`, or `hang`. A harness may print
`EXPECTED:`, `CORRUPT:`, or `SWALLOWED:` when it has a target-specific oracle that cannot be
inferred from the injected errno alone.

## Scenario DSL

The same matching rules are available to Ruby callers:

```ruby
scenario = Brittle.scenario do
  inject :write, errno: Errno::ENOSPC, at: 3, when_fd_path: /brittle-/
  inject :connect, errno: Errno::ECONNREFUSED, port: 8080, every: 1
end
```

## Reality checks

Fault injection identifies candidates; it does not prove that a result is an upstream bug. Re-run
every finding under the real failure condition before reporting it. The checks under `verify/`
demonstrate this workflow.

- `allow!(n)` reports success without performing the syscall. For `write`, the reported prefix is
  not written, so this is not a faithful partial-write emulator. Such journals say
  `realistic: false`.
- An injected `EINTR` has no accompanying signal. Brittle marks that combination as unrealistic.
- Pointer-based path and port scopes are for test targeting, not security decisions; target memory
  may change before a continued syscall executes.

See [NOTES.md](NOTES.md) for measurements and the first real-condition finding.

## Development

```bash
bundle install
bundle exec rake

# Linux integration tests
docker build -f Dockerfile.dev -t brittle-dev .
bin/dev bundle exec rake

# Short catalog check; omit AT_RANGE for the full 1..20 sweep
AT_RANGE=1..2 bin/dev script/sweep_catalog
```

## License

Brittle is available under the [MIT License](LICENSE.txt).
