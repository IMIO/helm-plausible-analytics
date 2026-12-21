{{/*
Expand the name of the chart.
*/}}
{{- define "plausible-analytics.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "plausible-analytics.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "plausible-analytics.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels, then the user's labels
*/}}
{{- define "plausible-analytics.labels" -}}
helm.sh/chart: {{ include "plausible-analytics.chart" . }}
{{ include "plausible-analytics.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- with .Values.labels }}
{{ toYaml . }}
{{- end }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "plausible-analytics.selectorLabels" -}}
app.kubernetes.io/name: {{ include "plausible-analytics.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "plausible-analytics.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "plausible-analytics.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}


{{/*
Define the name of the secret to use
*/}}
{{- define "plausible-analytics.secretName" -}}
{{- if .Values.secret.existingSecret -}}
{{- .Values.secret.existingSecret -}}
{{- else if .Values.secret.create -}}
{{- template "plausible-analytics.fullname" . -}}
{{- else -}}
{{- fail "secret.existingSecret is required when secret.create is false" -}}
{{- end -}}
{{- end -}}

{{/*
Bundled ClickHouse: name kept as <release>-clickhouse for the default clickhouseDatabaseURL.
Its own app.kubernetes.io/name so Plausible's selectors never match its pods.
*/}}
{{- define "plausible-analytics.clickhouse.fullname" -}}
{{- printf "%s-clickhouse" .Release.Name | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "plausible-analytics.clickhouse.selectorLabels" -}}
app.kubernetes.io/name: clickhouse
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "plausible-analytics.clickhouse.labels" -}}
helm.sh/chart: {{ include "plausible-analytics.chart" . }}
{{ include "plausible-analytics.clickhouse.selectorLabels" . }}
app.kubernetes.io/part-of: {{ include "plausible-analytics.name" . }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- with .Values.labels }}
{{ toYaml . }}
{{- end }}
{{- end }}

{{/*
DATABASE_URL: databaseURL when set, else built from the bundled PostgreSQL.
The host comes from the subchart's own naming helper, called with its context, so it
follows postgresql.fullnameOverride and release names that contain "postgresql".
*/}}
{{- define "plausible-analytics.databaseURL" -}}
{{- if .Values.databaseURL -}}
{{- .Values.databaseURL -}}
{{- else if .Values.postgresql.enabled -}}
{{- $auth := .Values.postgresql.auth -}}
{{- if $auth.existingSecret -}}
{{- fail "databaseURL is required when postgresql.auth.existingSecret is set (or use secret.existingSecret)" -}}
{{- end -}}
{{- if not $auth.password -}}
{{- fail "postgresql.auth.password is required to build databaseURL (or set databaseURL, or use secret.existingSecret)" -}}
{{- end -}}
{{- $host := include "postgres.fullname" (dict "Values" .Values.postgresql "Chart" (dict "Name" "postgresql") "Release" .Release) -}}
{{- printf "postgres://%s:%s@%s:%v/%s" (include "plausible-analytics.urlUserinfo" $auth.username) (include "plausible-analytics.urlUserinfo" $auth.password) $host .Values.postgresql.service.port $auth.database -}}
{{- else -}}
{{- fail "databaseURL is required when postgresql.enabled is false" -}}
{{- end -}}
{{- end -}}

{{/*
CLICKHOUSE_DATABASE_URL: clickhouseDatabaseURL when set, else built from the bundled ClickHouse.
*/}}
{{- define "plausible-analytics.clickhouseDatabaseURL" -}}
{{- if .Values.clickhouseDatabaseURL -}}
{{- .Values.clickhouseDatabaseURL -}}
{{- else if .Values.clickhouse.enabled -}}
{{- $auth := .Values.clickhouse.auth -}}
{{- printf "http://%s:%s@%s:8123/%s" (include "plausible-analytics.urlUserinfo" $auth.username) (include "plausible-analytics.urlUserinfo" $auth.password) (include "plausible-analytics.clickhouse.fullname" .) $auth.database -}}
{{- else -}}
{{- fail "clickhouseDatabaseURL is required when clickhouse.enabled is false" -}}
{{- end -}}
{{- end -}}

{{/*
Percent-encode a URL user or password: a space becomes %20, not "+".
*/}}
{{- define "plausible-analytics.urlUserinfo" -}}
{{- . | toString | urlquery | replace "+" "%20" -}}
{{- end -}}

{{/*
Plausible image, defaults to the chart appVersion
*/}}
{{- define "plausible-analytics.image" -}}
{{ .Values.image.repository }}:{{ .Values.image.tag | default .Chart.AppVersion }}
{{- end -}}
