# NeighborHub notification retention

- An inbox item expires 48 hours after creation (UTC), whether read or unread. It disappears from the list, unread badge, detail and read endpoints at the cutoff, without waiting for the delete job.
- The cleanup job removes expired inbox rows and per-device delivery records. Campaign definitions and schedule-execution history remain. Per-device delivery details and retry history are not a permanent campaign archive.
- A device stops being eligible for announcements after 30 days without registration activity. Cleanup removes its registration and the registration's preferred block. A returning app can register again. The 48-hour rule for inbox/delivery rows is independent of device registration.
- Water schedules, local water reminders, and admin accounts are outside this job.

## Before enabling database deletion

1. Use a non-production database first. Seed test rows on both sides of the cutoffs; run the API checks and validate the worker on that host. No schema migration is required.
2. Cleanup is off unless `NotificationRetention__EnableDatabaseCleanup=true` is explicitly set on the backend. Confirm the target database, existing eligible-row counts, restore point, and approval to delete eligible production records before enabling it live.
3. The job checks every 15 minutes while the API process is running. Verify the host stays awake or configure a supported scheduled worker before making any hard promise about physical deletion time. The expiry rules in the API do not depend on the worker staying awake.
4. Confirm successful cleanup without logging device identifiers. Confirm backup and infrastructure log retention separately; the job does not delete copies held in backups or access logs.
5. Align the published privacy policy and Play Data safety with verified behavior, including device IDs, selected block, and inbox read activity. Do not claim that the job is running in production before verifying it.
