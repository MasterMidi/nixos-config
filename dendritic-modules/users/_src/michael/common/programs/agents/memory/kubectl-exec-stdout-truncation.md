# kubectl exec stdout streaming can truncate silently

Streaming a large command's stdout through `kubectl exec` (e.g. `kubectl exec pod -- pg_dump db > backup.sql`) can truncate silently: the exec websocket may close abnormally (unexpected EOF) mid-stream while the shell pipeline still exits 0, leaving a truncated output file with no error surfaced to the caller.

Robust pattern for large outputs (tested with a ~170MB pg_dump):
1. Run the command INSIDE the pod, writing to a file: `kubectl exec pod -- sh -c 'pg_dump ... > /tmp/dump.sql'`.
2. Verify completeness INSIDE the pod (e.g. grep -c for the tool's footer/completion marker, check exit code) before copying anything out.
3. Copy out with `kubectl cp pod:/tmp/dump.sql ./dump.sql` and re-verify the marker locally.
4. Clean up the pod-side file and shred local temp copies.

Never verify a dump/backup by printing its tail to a transcript (may dump raw row data); use count-only greps for completion markers.
