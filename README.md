# Stop overlapping cron jobs: skip, log and notice the skips

Your backup runs every 15 minutes. One night it takes 23. At 02:15 cron starts a second copy that writes to the same destination while the first is still running. Both can report success.

**The short answer:** wrap the job in `flock -n` so a second copy exits instead of starting, give the skip its own exit code, and log it. Then check separately when the job last *succeeded*, because a stream of skips looks quiet but means no fresh backup.

## Try it in 10 seconds

Save [guard.sh](guard.sh) in the current directory and read it first. It is 18 lines of Bash around util-linux `flock`. Then paste this into Bash on Linux. It creates one temporary directory and removes it afterwards:

```bash
(
  lab=$(mktemp -d) || exit 1
  trap 'rm -rf -- "$lab"' EXIT
  bash ./guard.sh "$lab/backup.lock" sleep 3 &
  sleep 1
  bash ./guard.sh "$lab/backup.lock" echo 'second copy ran'; echo "exit: $?"
  wait
  bash ./guard.sh "$lab/backup.lock" echo 'third copy ran'; echo "exit: $?"
)
```

Expected output (your timestamp and path will differ):

```text
2027-01-01T10:00:01Z skipped: /tmp/tmp.XXXX/backup.lock is busy
exit: 75
third copy ran
exit: 0
```

The second copy never started. The third ran normally once the first had released the lock. Run `bash tests/run-tests.sh` to check the same behaviour plus argument errors and exit-status passthrough.

| Exit | Meaning |
| --- | --- |
| command's own status | The lock was free and the command ran. |
| 75 | Skipped: another copy holds the lock. |
| 2 | Bad arguments. |
| other non-zero, with a `flock:` message | A setup problem from `flock` itself, e.g. 66 if the lock directory is missing or 69 if the command isn't found. |

If your own command can exit with 75, change the `-E 75` value in the script to a code it never uses. Otherwise a real exit 75 from your job is logged as a false "skipped" line and looks like a skip.

## Use it in crontab

Use one fixed lock path per job, in a private directory owned by the job account:

```cron
*/15 * * * * /bin/bash "$HOME/bin/guard.sh" "$HOME/job-state/backup.lock" /opt/jobs/backup >>"$HOME/job-state/backup.log" 2>&1
```

Copy `guard.sh` to that path first. Keep the job in the foreground. Background children inherit the lock and keep it held until they exit, which can cause skips you did not expect. A daemon that closes its inherited file descriptors and then detaches releases the lock while its work is still running, so don't wrap one with this. `flock` only coordinates processes on one machine that use the same lock file.

## A skip is not a success

The lock prevents two guarded copies from running at once. It does not give you a fresh backup. If the job always takes 23 minutes, every other run is skipped and your real interval is 30 minutes. If it hangs, every run after it is skipped forever, quietly.

So watch two things separately:

1. **Skips.** `grep -c "^$(date -u +%F).*skipped:" backup.log` counts today's skips. One is a slow night. Many means you need to change the schedule or the workload.
2. **Last success.** Touch a marker only after the job *and* a check of its output succeed, then alert when the marker gets too old. [cron-last-success](https://github.com/NlDev-hub/cron-last-success) shows this with a read-only Bash checker, including how `tee` can hide a failed backup.

## If you want the rest of the setup

**Disclosure:** we sell the [Agent Ops Starter Kit (EUR 19)](https://itexpertio.gumroad.com/l/faymha?utm_source=github&utm_medium=readme&utm_campaign=cron_overlap_guard). It includes a staleness watchdog, a locked and verified config backup script, a new-cron-job checklist and three other ops checklists. We earn from sales. You don't need it for anything above. This note was prepared with AI assistance.

MIT licensed. See [LICENSE](LICENSE).
