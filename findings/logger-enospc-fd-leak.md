# `Logger.new` leaks a file descriptor when writing the log header fails

## Environment

- logger 1.7.0
- Ruby 4.0.6
- Linux 6.8.0-117-generic, aarch64

## Reproduction

This repository includes a check that fills a small tmpfs, calls `Logger.new` five times, and
counts `/proc/self/fd` before and after. It does not use seccomp or fault injection.

```bash
docker run --rm --tmpfs /full:rw,size=64k \
  -v "$PWD:/app" -w /app brittle-dev \
  bundle exec ruby verify/logger_enospc.rb /full
```

Actual output:

```text
logger=1.7.0 failures=5 fd_before=6 fd_after=11 delta=5
```

Expected: each descriptor opened by a failed initialization is closed.

Actual: each failed initialization leaves one descriptor open until garbage collection.

## Cause

`Logger::LogDevice#create_logfile` stores the newly opened file only in its local `logdev`. If
`add_log_header(logdev)` raises `Errno::ENOSPC`, initialization exits before the file reaches
`@dev`, so callers cannot close it.

## Proposed fix

Close the local file for every exception other than the existing `EEXIST` retry:

```diff
       rescue Errno::EEXIST
         # file is created by another process
         open_logfile(filename)
+      rescue Exception
+        logdev&.close
+        raise
       end
```

The corresponding regression test should make `add_log_header` raise, assert that the exception
is preserved, and assert that the opened file is closed.
