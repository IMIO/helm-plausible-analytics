# Helm Chart for Plausible Analytics
 
[![License](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](https://opensource.org/licenses/Apache-2.0) ![version](https://img.shields.io/github/tag/IMIO/helm-plausible-analytics.svg?label=release) ![test](https://github.com/IMIO/helm-plausible-analytics/actions/workflows/test.yaml/badge.svg) ![release](https://github.com/IMIO/helm-plausible-analytics/actions/workflows/release.yaml/badge.svg) [![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/imio)](https://artifacthub.io/packages/search?repo=imio)

## Introduction

This [Helm](https://helm.sh/) chart installs `Plausible Analytics` in a [Kubernetes](https://kubernetes.io/) cluster. 

## Prerequisites

> [!NOTE]
> The bundled PostgreSQL and ClickHouse are meant for development and testing. For production environments, it is recommended to use [CloudNativePG](https://github.com/cloudnative-pg/cloudnative-pg) for PostgreSQL and the [Altinity Kubernetes Operator for ClickHouse](https://github.com/Altinity/clickhouse-operator) for ClickHouse, and to point the chart to them (see [External databases](#external-databases)).

- Kubernetes cluster 1.25+
- Helm 3.8.0+
- PV provisioner support in the underlying infrastructure (Optional)
- PostgreSQL (Optional, installed by this chart with the [CloudPirates `postgres`](https://github.com/CloudPirates-io/helm-charts/tree/main/charts/postgres) chart and the official PostgreSQL 17 image)
- ClickHouse (Optional, installed by this chart from the official `clickhouse/clickhouse-server` image, with the [Plausible CE configuration](https://github.com/plausible/community-edition/tree/main/clickhouse))

## Installation

### Add Helm repository

```bash
helm repo add imio https://imio.github.io/helm-charts
helm repo update
```

### Verify the chart signature

Releases are signed since `1.0.0-alpha`: a provenance file (`.prov`) is published next to each chart. See [IMIO/helm-charts — Verify chart signatures](https://github.com/IMIO/helm-charts#verify-chart-signatures) for the key and the commands.

### Configure the chart

The following items can be set via `--set` flag during installation or configured by editing the `values.yaml` directly (need to download the chart first).

Feel free to modify the options in the [values.yaml file](values.yaml) before installation.

Give values made only of digits (an image tag such as `17`, a numeric password) with `--set-string`: `--set` turns them into numbers, which the schema refuses where it expects a string.

Before going to production, go through the [Production checklist](#production-checklist).

### Install the chart

```bash
helm install [RELEASE_NAME] imio/plausible-analytics
```

Pre-release versions (e.g. `1.0.0-beta`) are only installed when asked for explicitly, with `--version 1.0.0-beta` or `--devel`.

or by cloning this repository:

```bash
git clone https://github.com/imio/helm-plausible-analytics.git
cd helm-plausible-analytics
helm dep up
helm install plausible-analytics . -f values.yaml --namespace plausible-analytics --create-namespace
```

## Configuration

The following table lists the main configurable parameters of the plausible-analytics chart and their default values.
See the [values.yaml](values.yaml) file for all of them, and the [Plausible CE configuration](https://github.com/plausible/community-edition/wiki/configuration) for the meaning of each environment variable.

| Parameter | Description | Default |
|-----------|-------------|---------|
| `baseURL` | Public URL of the instance (`BASE_URL`) | `http://plausible-analytics.local` |
| `listenIP` | IP address Plausible listens on (`LISTEN_IP`) | `0.0.0.0` |
| `httpPort` | Port Plausible listens on (`HTTP_PORT`), also used as the container port | `8000` |
| `secretKeyBase` | `SECRET_KEY_BASE`. When empty, generated on install and kept on upgrade (see below) | `""` |
| `totpVaultKey` | `TOTP_VAULT_KEY`, Base64 encoded 32 bytes (`openssl rand -base64 32`). When empty, the key already in the secret is kept, otherwise Plausible derives it from `SECRET_KEY_BASE` | `""` |
| `disableRegistration` | `DISABLE_REGISTRATION` (`true`, `false` or `invite_only`) | `invite_only` |
| `logFailedLoginAttempts` | `LOG_FAILED_LOGIN_ATTEMPTS` | `false` |
| `databaseURL` | PostgreSQL connection string (`DATABASE_URL`). Empty: built from the bundled PostgreSQL | `""` |
| `databaseCA` | CA certificate (PEM) for the PostgreSQL connection (`DATABASE_CACERTFILE`) | `null` |
| `clickhouseDatabaseURL` | ClickHouse connection string (`CLICKHOUSE_DATABASE_URL`). Empty: built from the bundled ClickHouse | `""` |
| `clickhouseFlushIntervalMS` | `CLICKHOUSE_FLUSH_INTERVAL_MS`, Plausible default when empty | `""` |
| `clickhouseMaxBufferSizeBytes` | `CLICKHOUSE_MAX_BUFFER_SIZE_BYTES`, Plausible default when empty | `""` |
| `waitForDatabases.enabled` | Wait for PostgreSQL (`pg_isready`) and ClickHouse (`curl` on `/ping`) before starting | `true` |
| `waitForDatabases.postgresql.image` / `waitForDatabases.clickhouse.image` | Images of the two wait containers (`repository`, `tag`, `pullPolicy`); the curl image also runs `helm test` | `postgres:17.12-alpine` / `curlimages/curl:8.15.0` |
| `waitForDatabases.resources` | Resources of the two wait containers | `{}` |
| `postgresql.enabled` | Install the bundled PostgreSQL (development and testing) | `true` |
| `postgresql.auth.username` / `.password` / `.database` | Bundled PostgreSQL superuser and database | `postgres` / `postgres` / `plausible_db` |
| `postgresql.persistence.enabled` | Keep the bundled PostgreSQL data in a PVC | `false` |
| `clickhouse.enabled` | Install the bundled ClickHouse (development and testing) | `true` |
| `clickhouse.auth.username` / `.password` / `.database` | Bundled ClickHouse user and database | `clickhouse` / `password` / `plausible_events_db` |
| `clickhouse.image.tag` | Bundled ClickHouse version | `24.12.6.70-alpine` |
| `clickhouse.persistence.enabled` | Keep the bundled ClickHouse data in a PVC (`clickhouse.persistence.size`, `clickhouse.persistence.storageClass`) | `false` |
| `secret.create` | Create the secret from the values above | `true` |
| `secret.existingSecret` | Name of an existing secret to use instead (see below) | `""` |
| `mailer.enabled` | Send transactional emails | `false` |
| `mailer.adapter` | `Bamboo.Mua`, `Bamboo.SMTPAdapter`, `Bamboo.PostmarkAdapter`, `Bamboo.MailgunAdapter`, `Bamboo.MandrillAdapter` or `Bamboo.SendGridAdapter` | `""` |
| `mailer.smtp.*` | SMTP settings (`SMTP_*`), used by `Bamboo.Mua` and `Bamboo.SMTPAdapter` | |
| `replicaCount` | Number of Plausible pods. Keep `1`: Plausible CE does not cluster | `1` |
| `image.repository` | Plausible image | `ghcr.io/plausible/community-edition` |
| `image.tag` | Image tag, defaults to the chart `appVersion` | `""` |
| `ingress.enabled` | Create an Ingress | `false` |
| `ingress.className` / `ingress.annotations` | Ingress class and annotations | `""` / `{}` |
| `ingress.hosts` | Hosts and their paths: `- host: …` with `paths: [{path: /, pathType: Prefix}]` (helm-odoo format) | `plausible-analytics.local`, `/` |
| `ingress.tls` | TLS secrets and their hosts | `[]` |
| `labels` | Extra labels on every resource and pod of the chart. For the bundled PostgreSQL, use `postgresql.commonLabels` | `{}` |
| `livenessProbe` / `readinessProbe` | Probes on Plausible's `/api/system/health/live` and `/api/system/health/ready` (PostgreSQL, ClickHouse and caches) | see `values.yaml` |
| `podSecurityContext` / `securityContext` | Pod and container security contexts of the Plausible pod: UID 999, non-root, seccomp `RuntimeDefault`, no privilege escalation, every capability dropped | see `values.yaml` |
| `serviceAccount.automountServiceAccountToken` | Mount the service account token in the Plausible pod | `false` |
| `extraEnv` | Extra environment variables | `[]` |
| `extraVolumes` / `extraVolumeMounts` | Extra volumes and their mounts | `[]` |
| `provisioning.enabled` | Create the listed sites and their shared links after each install and upgrade (see [Site provisioning](#site-provisioning)) | `false` |
| `provisioning.dryRun` | Log what the Job would create, change nothing | `false` |
| `provisioning.owner` | E-mail of an existing Plausible user, required when enabled. New sites go into the team it owns | `""` |
| `provisioning.timezone` | Timezone of a created site, unless the site sets its own | `Europe/Brussels` |
| `provisioning.sharedLinkName` | Name of each site's shared link, `{domain}` is replaced by the site's domain | `Statistics {domain}` |
| `provisioning.secretName` | Secret the Job writes the tokens to, one key per site | `<fullname>-shared-links` |
| `provisioning.sites` | Sites to provision: `- domain: example.org`, optional `timezone` | `[]` |
| `provisioning.image` | kubectl image that applies the Secret | `registry.k8s.io/kubectl:v1.37.4` |
| `provisioning.resources` | Resources of both containers of the Job | `{}` |

### Generated keys

With `secret.create: true`, the chart reads its own secret back (Helm `lookup`) to keep `SECRET_KEY_BASE` and `TOTP_VAULT_KEY` from one release to the next.
Changing `SECRET_KEY_BASE` logs every user out and, when `TOTP_VAULT_KEY` is derived from it, makes the stored two-factor secrets unreadable.
`lookup` needs access to the cluster: with `helm template`, `--dry-run` or Argo CD, a new `SECRET_KEY_BASE` is generated on every render, so set `secretKeyBase` (and optionally `totpVaultKey`) or use an existing secret.

### Existing secret

With `secret.create: false`, the secret named by `secret.existingSecret` must contain `SECRET_KEY_BASE`, `DATABASE_URL` and `CLICKHOUSE_DATABASE_URL`.
`TOTP_VAULT_KEY` is optional. Depending on the features enabled, it must also contain `DATABASE_CA`, `SMTP_USER_PWD`, `POSTMARK_API_KEY`, `MAILGUN_API_KEY`, `MANDRILL_API_KEY`, `SENDGRID_API_KEY`, `MAXMIND_LICENSE_KEY`, `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET`.

### Database migrations

Database creation and migrations (`db createdb` then `db migrate`) run in the `migrate` init container, with the same environment as Plausible and without probes, so a long ClickHouse migration is not interrupted.
The Plausible container only starts once they are done.
During an upgrade, the new pod runs the migrations while the old pod keeps serving; the new pod receives traffic once `/api/system/health/ready` passes.

### Bundled databases

The bundled PostgreSQL and ClickHouse keep no data by default (`postgresql.persistence.enabled` and `clickhouse.persistence.enabled` are `false`): their data is lost when their pods are recreated.

When `databaseURL` and `clickhouseDatabaseURL` are empty, they are built from the bundled databases: hosts `<release>-postgresql:5432` and `<release>-clickhouse:8123`, user, password and database from `postgresql.auth.*` and `clickhouse.auth.*`. If the PostgreSQL password comes from `postgresql.auth.existingSecret`, set `databaseURL` or use an existing secret.

### External databases

Set `postgresql.enabled: false` and `clickhouse.enabled: false`, then point `databaseURL` and `clickhouseDatabaseURL` (or the existing secret) to your databases. They are used as is and are required when the matching bundled database is disabled.

For TLS to PostgreSQL, set `databaseCA`: the connection is encrypted and the server certificate is verified. `?sslmode=require` (or `?ssl=true`) in `databaseURL` encrypts the connection without verifying the certificate.

### Site provisioning

With `provisioning.enabled: true`, the chart creates sites and shared links from the values, using Plausible CE's own functions:

```yaml
provisioning:
  enabled: true
  owner: stats@example.org
  sites:
    - domain: example.org
    - domain: example.org/blog
      timezone: Europe/Paris
```

After each install and upgrade (a Helm `post-install,post-upgrade` hook, run as PostSync by Argo CD), the `<release>-plausible-analytics-provisioning` Job:

1. creates each listed site that Plausible does not have, with `provisioning.timezone` unless the site sets its own;
2. makes sure each site has a shared link named `provisioning.sharedLinkName` (`Statistics <domain>` by default): an existing link with that name is reused, a missing one is created;
3. writes the links' tokens (the `auth` of the share URL) to the Secret `provisioning.secretName`, one key per site: the domain with `.` replaced by `-` and `/` by `_` (`example.org/blog` → `example-org_blog`).

Nothing is ever deleted or updated: an existing site keeps its settings. Sites that Plausible has and the list lacks are only reported in the logs.

- **Owner**: `provisioning.owner` must be an existing Plausible user, or the Job fails. On a new instance, install with provisioning off, create the owner in Plausible, then enable provisioning. New sites go into the team it owns (created on its first site if it has none); the Job fails if it owns several teams. Listed sites that already exist in another team are used as they are.
- **Domains**: write them as Plausible stores them: lowercase, no `https://`, no leading `www.`, no trailing `/`. Otherwise, and for duplicates or two domains with the same key, rendering fails.
- **The Secret** is written by the Job only (server-side apply, field manager `plausible-provisioning`), not by Helm or Argo CD: it is kept by `helm uninstall`, and it carries no `app.kubernetes.io/instance` label so that Argo CD never prunes it. Each run rewrites it from the list: a site removed from the list loses its key, its site and link stay in Plausible.
- **Failures**: if a site cannot be created (Plausible refuses its domain or timezone, or the domain was renamed in Plausible), the Job fails before changing anything. A failing run never writes the Secret, which keeps its previous tokens. While Plausible has pending migrations, the Job fails and Kubernetes retries it: with Helm, use `--wait` with a `--timeout` long enough for the migrations, so that the Job starts once Plausible is ready (Argo CD runs PostSync hooks once the application is healthy). Any other error fails the Job at once, without retries (Kubernetes 1.26 and later). The Job stops after 15 minutes, for example when its image cannot be pulled.
- **Dry run**: with `provisioning.dryRun: true`, the Job only logs what it would create, and applies the Secret as a server-side dry run.
- **Logs**: `kubectl logs job/<release>-plausible-analytics-provisioning -c provision` (and `-c apply` for the Secret). The Job and its logs stay until the next install or upgrade.

The Job runs the script in the Plausible image, then `kubectl` (`provisioning.image`) with its own service account, which may only create and patch that one Secret.

## Production checklist

The defaults are safe (non-root, no service account token), but production needs these settings:

- [ ] **External databases**: set `postgresql.enabled: false` and `clickhouse.enabled: false`, and point `databaseURL` and `clickhouseDatabaseURL` to your databases (see [External databases](#external-databases)). The bundled ones are for development and testing.
- [ ] **`baseURL`**: the URL users reach Plausible at. Plausible uses it in links, emails and the tracking script.
- [ ] **`secretKeyBase` and `totpVaultKey`**: set them and keep a backup. Without them, `helm template` and Argo CD generate a new `SECRET_KEY_BASE` on every render: it logs everyone out, and makes the 2FA secrets unreadable when `TOTP_VAULT_KEY` is derived from it. On a running install, copy the current values from the chart's Secret: a different `TOTP_VAULT_KEY` also makes the stored 2FA secrets unreadable. If the Secret has no `TOTP_VAULT_KEY`, leave `totpVaultKey` empty: Plausible derives it from `SECRET_KEY_BASE`.
- [ ] **Ingress with TLS**: `ingress.enabled`, `ingress.className`, `ingress.hosts` and `ingress.tls` (for example with cert-manager).
- [ ] **Mailer**: `mailer.*`, for invitations, password resets and email reports.
- [ ] **Resources**: requests and limits in `resources`.
- [ ] **Registration**: keep `disableRegistration` at `invite_only` or `true`.
- [ ] **Backups**: back up PostgreSQL and ClickHouse, for example with your database operator.
- [ ] **`helm test`**: run `helm test <release>` after each install or upgrade. It checks `/api/system/health/ready`.

## Upgrading

### To 1.0.0

- Values are checked against `values.schema.json`: an unknown key fails the install with its name. Remove the keys renamed or removed below. Keys under `postgresql` are checked by the subchart, which accepts unknown keys: remove `postgresql.primary` and the other Bitnami keys yourself.
- Do not upgrade with `--reuse-values`: Helm then keeps the previous chart's defaults, and the schema refuses their removed keys (`autoscaling`, `extra_geolocation`, …) even if you never set them. Pass your values file instead, or use `--reset-then-reuse-values` (Helm 3.14 and later).
- The default image is `ghcr.io/plausible/community-edition` (the `plausible/analytics` image on Docker Hub stops at v2.0.0) and `image.tag` is empty: the deployed version follows the chart `appVersion` (v3.2.2). Remove any `image.tag` or `image.repository` override, and read the [Plausible release notes](https://github.com/plausible/analytics/releases) for the versions you skip.
- Migrations moved from the Plausible container command to the `migrate` init container.
- `totpVaultKey` no longer has a default value. With `helm upgrade`, the `TOTP_VAULT_KEY` already stored in the chart's secret is kept. When rendering without cluster access (`helm template`, Argo CD), set `totpVaultKey` to the key used so far if users enabled two-factor authentication, otherwise their 2FA secrets can no longer be decrypted.
- `clickhouseMaxBufferSize` is renamed `clickhouseMaxBufferSizeBytes` (`CLICKHOUSE_MAX_BUFFER_SIZE` is deprecated by Plausible). It was not applied before, nor was `clickhouseFlushIntervalMS`.
- `listenIP` is now applied, it was read from a misspelled key.
- `mailer.smtp.*` is now applied with `Bamboo.SMTPAdapter`, not only with `Bamboo.Mua`.
- `extra_geolocation` is renamed `geolocation`. `geolocation.geonamesSourceFile` is now applied on its own, it used to depend on `geolocation.geolite2CountryDB`.
- The bundled databases no longer come from Bitnami, whose images stopped receiving updates ([#33](https://github.com/IMIO/helm-plausible-analytics/issues/33)). PostgreSQL comes from the CloudPirates `postgres` chart (official image, PostgreSQL 17) and ClickHouse runs from the official image in this chart. The resource names (`<release>-postgresql`, `<release>-clickhouse`) and the `postgresql.auth.*` / `clickhouse.auth.*` keys are unchanged.
- With the bundled databases, the upgrade needs manual steps, see below.
- The Bitnami-only keys under `postgresql` and `clickhouse` are removed (`global`, `image.repository`, `port`, `replication`, `metrics`, `primary`, `volumePermissions`, `initdbScripts`, `initContainers`, `shards`, `replicaCount`, `zookeeper`). PostgreSQL persistence is now `postgresql.persistence.enabled` (was `postgresql.primary.persistence.enabled`).
- `secret.create: false` without `secret.existingSecret` now fails at render time. When `secret.existingSecret` is set, the chart no longer renders its own Secret, whatever `secret.create`.
- `databaseURL` and `clickhouseDatabaseURL` are empty by default and built from the bundled databases, whatever the release name. Remove them from your values unless they point to an external database.
- `disableRegistration` defaults to `invite_only` and is always sent. `false` used to be ignored (Plausible then applied `invite_only`): if you set `disableRegistration: false`, registration is now open to anyone.
- The HPA and `autoscaling` are removed: Plausible CE runs as a single replica.
- The Ingress uses the helm-odoo format: `ingress.hosts` is a list of `host` with their `paths` (`path`, `pathType`). `ingress.path` and `ingress.pathType` are removed:

  ```yaml
  # Before
  ingress:
    hosts: [plausible.example.com]
    path: /
    pathType: Prefix
  # After
  ingress:
    hosts:
      - host: plausible.example.com
        paths:
          - path: /
            pathType: Prefix
  ```

- The Plausible pod runs as the image's user (UID 999), non-root, with every capability dropped and seccomp `RuntimeDefault`, and no longer mounts the service account token (`serviceAccount.automountServiceAccountToken`).
- Probes use Plausible's health endpoints: `/api/system/health/live` and `/api/system/health/ready` (PostgreSQL, ClickHouse and caches).
- `labels` now applies to every resource and pod of the chart, it used to reach the Ingress only. For the bundled PostgreSQL, use `postgresql.commonLabels`.
- `plausibleInitContainers` is renamed `waitForDatabases`, and its `curl` key `clickhouse`. `plausibleInitContainers.clickhouse` and `plausibleInitContainers.curl.enabled` are removed: ClickHouse readiness is checked with `curl` on `/ping`, at the host and port of `clickhouseDatabaseURL`.

#### Upgrading the bundled databases

The bundled databases are for testing and development: their data is not migrated.

Kubernetes cannot update the PostgreSQL StatefulSet in place (its selector and service name change), so `helm upgrade` fails on it. Delete the old StatefulSets before upgrading, also if an upgrade already failed. The databases start empty, as after any restart of their pods without persistence.

If you enabled persistence, also delete the old volumes: their data is lost. To keep it, export it yourself before upgrading.

The ClickHouse Service is now headless, and Kubernetes cannot change that in place either: delete it too.

```bash
kubectl -n <namespace> delete statefulset --ignore-not-found <release>-postgresql <release>-clickhouse-shard0
kubectl -n <namespace> delete service --ignore-not-found <release>-clickhouse
# Only if persistence was enabled:
kubectl -n <namespace> delete pvc --ignore-not-found data-<release>-postgresql-0 data-<release>-clickhouse-shard0-0
helm upgrade <release> imio/plausible-analytics --version 1.0.0 -n <namespace> -f values.yaml
```

If the release name contains `postgresql`, the old PostgreSQL StatefulSet and volume are named `<release>` and `data-<release>-0`.

## Credits

Initially inspired by 
* [https://github.com/8gears/plausible-analytics-helm-chart](https://github.com/8gears/plausible-analytics-helm-chart).
* [Plausible Analytics Repository](https://github.com/plausible/analytics).

## Local testing

On a local cluster (kind, k3d, minikube), from a clone of this repository:

```bash
helm dep up
helm upgrade --install plausible . -f test/local.yaml -n plausible --create-namespace --wait
helm test plausible -n plausible
kubectl -n plausible port-forward svc/plausible-plausible-analytics 8000:80
```

Then open http://localhost:8000.

## Contributing

Feel free to contribute by making a [pull request](https://github.com/imio/helm-plausible-analytics/pull/new/master).

Please read the official [Helm Contribution Guide](https://github.com/helm/charts/blob/master/CONTRIBUTING.md) from Helm for more information on how you can contribute to this Chart.

## License

[Apache License 2.0](/LICENSE)

`files/provisioning/provision.exs` is licensed under the [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.html), like Plausible CE: it runs inside Plausible and calls its functions.
