# Linux health snapshot

A read-only Bash utility that reports uptime, memory, root-filesystem usage,
and failed system services. It also displays OS information and load averages.
It demonstrates host inspection, explicit failure handling, and evidence-based
reporting. It does not repair the host, install packages, or change settings.

## Prerequisites

- Linux with Bash at `/bin/bash` and a mounted `/proc` filesystem.
- GNU coreutils (`timeout`, `cat`, `uname`, `df`), `hostname`, `awk`,
  procps (`uptime`, `free`), and `getconf`.
- `systemctl` and a reachable systemd system manager for the service check.
  Containers and WSL configurations without systemd report this check unavailable.
- ShellCheck for linting; Python 3 only for the optional regression tests.

On Ubuntu, the relevant package names include `bash`, `coreutils`, `hostname`,
`mawk`, `procps`, `libc-bin`, and `systemd`. Install missing prerequisites through
your normal package-management process. It is not advisable to run this snapshot with sudo.

## Run

```bash
bash health_snapshot.sh
# Alternatively, the packaged executable can be run directly:
./health_snapshot.sh
```

Exit `0` means all collection commands succeeded; exit `1` means at least one
check failed or returned unexpected empty output. These are collection statuses,
not healthy/unhealthy verdicts. A successful query listing failed services still
returns collection status `0`; interpret the findings in the report.

Colours are used only for terminal output. Set `NO_COLOR=1` to disable them.
The script must be executed, not sourced.

## Actual observation from the included run

The sanitized sample was captured on my Linux execution environment. The root
filesystem reported 47% usage and memory reported 5.9 GiB available. See `evidence/snapshot-output.txt` and `evidence/snapshot-errors.txt`. Hostname,
kernel release and filesystem source were redacted; metric values and failure
messages were retained.

## To capture your own evidence

```bash
bash health_snapshot.sh > raw-output.txt 2> raw-errors.txt
printf 'Collection exit status: %s\n' "$?"
```


## Verify Lint Errors

```bash
bash -n health_snapshot.sh
shellcheck --shell=bash --severity=style health_snapshot.sh
python3 -m unittest discover -s tests -v
```

See `evidence/validation.txt` for executed checks and the ShellCheck review.
Repeat linting after changing the script. Review the staged diff and ensure no
raw captures are included before committing from your existing repository.

## Security choices and limits

- Uses a fixed PATH containing standard system directories and requires no sudo.
- Keeps command arguments separate; no `eval` and no sourcing OS metadata.
- Uses constant printf formats and renders external control bytes with `cat -v`.
- Gives each collection command five seconds before TERM, then two seconds
  before a kill attempt; a kernel task stuck in uninterruptible sleep may persist.
- Handles errors explicitly and continues other checks; stderr carries diagnostics.
- Reads the OS display name as text; internal escape notation is preserved.
- Reads only the filesystem containing `/`, not every mounted filesystem.

Trusted system binaries and the shell launch environment are prerequisites. This
is not a sandbox, a formal compliance certification, or a full health assessment.
Load averages are not CPU percentages; low free memory alone is not a fault.