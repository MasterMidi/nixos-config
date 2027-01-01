# Redacting secrets in shell one-liners: expansion happens before sed

When masking a secret in a command's output, never rely on piping the command
through sed/grep afterwards if the secret is expanded by the shell inside the
command string itself: the shell expands $VAR before the pipeline runs, so the
secret appears in echoed text, error messages, or process listings before any
redaction filter sees it. A redaction that looks correct in the script source
can still leak the value into transcripts and logs.

Safe patterns:
- Never echo or print the expanded value at all; print only derived facts
  (length, hash comparison, HTTP status).
- Do comparisons inside the shell (e.g. test equality, print only true/false)
  instead of printing values for later comparison.
- If a secret does leak into a transcript or log, treat it as compromised:
  rotate it and record the incident.
