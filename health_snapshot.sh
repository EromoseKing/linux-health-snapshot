#!/bin/bash
# Read-only Linux snapshot. Execute this file; do not source it.

# This validates that the script is running in Bash. 
# It also ensures that the script is not sourced, which would pollute the caller's environment.
if [ -z "${BASH_VERSION:-}" ]; then
    printf '%s\n' 'Error: run this script with Bash.' >&2
    exit 1
fi

# Use trusted system directories and predictable command output.
export PATH='/usr/bin:/bin:/usr/sbin:/sbin'
export LC_ALL=C
set -u
set -o pipefail
# Handle failures explicitly so one unavailable check does not stop the report.
report_status=0

# These utilities support safe display and bounded command execution.
for dependency in timeout cat; do
    if ! command -v "$dependency" >/dev/null 2>&1; then
        printf 'Error: required utility missing: %s\n' "$dependency" >&2
        exit 1
    fi
done

# Add colour only to interactive output, unless NO_COLOR is set.
CLEAR='' BOLD='' BLUE=''
if [[ -t 1 && ${TERM:-dumb} != dumb && -z ${NO_COLOR+x} ]]; then
    CLEAR=$'\033[0m'
    BOLD=$'\033[1m'
    BLUE=$'\033[1;34m'
fi
readonly CLEAR BOLD BLUE

print_header() {
    printf '\n%s==================================================%s\n' "$BLUE" "$CLEAR"
    printf '%s%s%s\n' "$BOLD" "$1" "$CLEAR"
}

# Arguments: label, message for empty output, command and its arguments.
run_check() {
    local label=$1 empty_message=$2 output code
    shift 2
    printf '\n%s%s%s\n' "$BOLD" "$label" "$CLEAR"

    # Keep arguments separate; never evaluate command strings with eval.
    if output=$(command timeout --kill-after=2s 5s "$@" 2>&1); then
        if [[ -n $output ]]; then
            # Render control bytes visibly instead of executing terminal escapes.
            if ! printf '%s\n' "$output" | command cat -v; then
                report_status=1
            fi
        elif [[ -n $empty_message ]]; then
            printf '%s\n' "$empty_message"
        else
            printf '%s\n' 'UNAVAILABLE: command returned no data.'
            report_status=1
        fi
    else
        code=$?
        printf 'UNAVAILABLE: check failed (exit %s).\n' "$code"
        printf 'Check failed: %s (exit %s).\n' "$label" "$code" >&2
        printf '%s\n' "$output" | command cat -v >&2
        report_status=1
    fi
}

print_header '1. SYSTEM OVERVIEW'
run_check 'Hostname:' '' hostname

# Read OS metadata as text, never as executable shell code.
os_file=/etc/os-release
[[ -r $os_file ]] || os_file=/usr/lib/os-release
# AWK expands $0 itself; Bash must pass this program literally.
# shellcheck disable=SC2016
run_check 'OS distribution (PRETTY_NAME):' '' awk '
    /^PRETTY_NAME=/ {
        value = substr($0, 13)
        quote = substr(value, 1, 1)
        if ((quote == "\"" || quote == sprintf("%c", 39)) &&
            substr(value, length(value), 1) == quote) {
            value = substr(value, 2, length(value) - 2)
        }
        if (length(value)) { print value; found = 1 }
        exit
    }
    END { if (!found) exit 1 }
' "$os_file"
run_check 'Kernel version:' '' uname -r
run_check 'Uptime:' '' uptime -p

print_header '2. HARDWARE RESOURCE USAGE'
# Read kernel counters instead of parsing a translated uptime sentence.
# AWK field references must not be expanded by Bash.
# shellcheck disable=SC2016
run_check 'Load averages (1, 5, 15 minutes):' '' awk '{print $1, $2, $3}' /proc/loadavg
run_check 'Online processing units:' '' getconf _NPROCESSORS_ONLN
# Keep all columns, including available memory, and the swap row.
run_check 'Memory and swap usage:' '' free -h
run_check 'Filesystem containing /:' '' df -hP -- /

print_header '3. FAILED SYSTEM SERVICES'
# Empty successful output means no failed services; errors mean unavailable.
run_check 'Failed service units:' 'No failed service units reported.' \
    systemctl --system --no-pager --no-legend --plain \
    list-units --type=service --state=failed

# Exit status describes collection success, not whether the host is healthy.
printf '\nCollection status: %s (0=complete, 1=incomplete).\n' "$report_status"
exit "$report_status"
