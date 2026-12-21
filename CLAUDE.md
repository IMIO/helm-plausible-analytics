# CLAUDE.md

Helm chart for Plausible Analytics Community Edition. The README is the user documentation; this
file is for working on the chart.

## Commands

```bash
helm dep up                                  # fetch the postgres subchart into charts/
helm lint . && helm lint . -f test/local.yaml
helm template foo . > /dev/null              # Helm 4, as the CI and the release
helm install foo . --dry-run=client          # also prints NOTES.txt, no cluster needed (Helm 4)
```

Also render with a Helm 3 binary (Helm 3.12, `helm template` only): the README supports
Helm 3.8.0+ and the CI only runs Helm 4.

On a local cluster, follow "Local testing" in the README (`test/local.yaml`, then `helm test`).

## Rules

- `values.schema.json` is strict (`additionalProperties: false`). Every new value needs a schema
  entry, a default in `values.yaml` and a row in the README parameter table.
- Templates must render with Helm 4 and Helm 3.12.
- A chart version bump alone must not restart pods: pod templates never carry `helm.sh/chart`,
  and checksums hash the rendered `.data` of a ConfigMap or Secret, never its labels.
- Generated keys (`SECRET_KEY_BASE`, `TOTP_VAULT_KEY`) are kept through `lookup` and left out of
  the checksums, so `helm template` and Argo CD do not restart Plausible.
- Plausible runs as UID 999 with every capability dropped. New containers (init, test) take
  `podSecurityContext` and `securityContext` too.
- The bundled PostgreSQL and ClickHouse are for development and testing only; production uses
  external databases. Do not grow production features on them.
- Breaking changes get an upgrade note in the README "Upgrading" section (none between
  pre-releases of the same version).
- Commits follow Conventional Commits and are signed. `Chart.yaml`'s version is bumped only when
  the maintainers ask.
