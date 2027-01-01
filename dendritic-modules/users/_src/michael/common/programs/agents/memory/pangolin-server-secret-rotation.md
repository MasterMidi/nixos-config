# Pangolin server-secret rotation gotchas

Pangolin's server.secret (config.yml) is the encryption key for sensitive
database values: OIDC IdP configs (client secrets), license keys, certificates,
2FA secrets/passkeys. Learned during a live rotation incident (2027-01-01):

- Dashboard rotation CLEARS the OIDC client ID + secret from the IdP config.
  Until re-entered via the dashboard, SSO login fails with the IdP reporting
  "The requested OAuth 2.0 Client does not exist" and pangolin logging
  "Redirecting to login at undefined". Normal admin login is unaffected.
  Re-enter client ID + secret after any dashboard rotation; keep the client
  secret in a password manager (it is not in config files).
- Editing config.yml and restarting WITHOUT re-encrypting the DB leaves values
  undecryptable ("Malformed UTF-8 data" errors, broken IdP). Correct path:
  pangctl rotate-server-secret --old-secret <old> --new-secret <new>
  (docs.pangolin.net/self-host/advanced/container-cli-tool); back up the
  sqlite DB with .backup first.
- After a pangolin restart, WireGuard/newt tunnels need ~60s to re-converge;
  transient 502s on tunneled resources are expected.
