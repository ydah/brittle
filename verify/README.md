# Real-condition verification

Fault injection finds candidates; these checks reproduce them without seccomp before they are
reported upstream.

```bash
docker run --rm --tmpfs /full:rw,size=64k \
  -v "$PWD:/app" -w /app brittle-dev \
  bundle exec ruby verify/logger_enospc.rb /full
```
