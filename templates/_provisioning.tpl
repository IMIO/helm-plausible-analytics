{{/*
Site provisioning (see "Site provisioning" in the README).
Names cut the fullname to 50 characters, so the 13-character suffix always stays and never yields
the name of the chart's own Secret or ServiceAccount.
*/}}
{{- define "plausible-analytics.provisioning.fullname" -}}
{{- printf "%s-provisioning" (include "plausible-analytics.fullname" . | trunc 50 | trimSuffix "-") -}}
{{- end -}}

{{- define "plausible-analytics.provisioning.secretName" -}}
{{- .Values.provisioning.secretName | default (printf "%s-shared-links" (include "plausible-analytics.fullname" . | trunc 50 | trimSuffix "-")) -}}
{{- end -}}

{{/*
Its own app.kubernetes.io/name: the Plausible Service must never select the Job's pod.
*/}}
{{- define "plausible-analytics.provisioning.name" -}}
{{- printf "%s-provisioning" (include "plausible-analytics.name" .) | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "plausible-analytics.provisioning.labels" -}}
{{- merge (dict "app.kubernetes.io/name" (include "plausible-analytics.provisioning.name" .)) (include "plausible-analytics.labels" . | fromYaml) | toYaml -}}
{{- end -}}

{{/*
Pod template labels: no helm.sh/chart.
*/}}
{{- define "plausible-analytics.provisioning.podLabels" -}}
app.kubernetes.io/name: {{ include "plausible-analytics.provisioning.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- with .Values.labels }}
{{ toYaml . }}
{{- end }}
{{- end -}}

{{/*
config.json read by provision.exs. Every check that needs no cluster runs here, so a bad list
fails the render (helm template, Argo CD) instead of the Job.
Each site gets its timezone and its Secret key: the domain, "." -> "-" and "/" -> "_".
The tokens Secret never carries app.kubernetes.io/instance: under Argo CD's label tracking it would
become part of the Application, and an auto-sync with prune would delete it.
*/}}
{{- define "plausible-analytics.provisioning.config" -}}
{{- $p := .Values.provisioning -}}
{{- if not $p.owner -}}
{{- fail "provisioning.owner is required when provisioning.enabled is true" -}}
{{- end -}}
{{- if not $p.sites -}}
{{- fail "provisioning.sites is empty: list the sites, or leave provisioning.enabled false" -}}
{{- end -}}
{{- $sites := list -}}
{{- $seen := dict -}}
{{- $domainOfKey := dict -}}
{{- range $p.sites -}}
{{- $domain := .domain -}}
{{- if or (not (regexMatch "^[a-z0-9]([-a-z0-9./]*[a-z0-9])?$" $domain)) (hasPrefix "www." $domain) -}}
{{- fail (printf "provisioning.sites: domain %q is not in the form Plausible stores: lowercase ASCII letters, digits, \"-\", \".\" and \"/\", without scheme, leading \"www.\" or a leading or trailing \"/\" or \".\"" $domain) -}}
{{- end -}}
{{- if hasKey $seen $domain -}}
{{- fail (printf "provisioning.sites: domain %q is listed twice" $domain) -}}
{{- end -}}
{{- $_ := set $seen $domain true -}}
{{- $key := $domain | replace "." "-" | replace "/" "_" -}}
{{- if hasKey $domainOfKey $key -}}
{{- fail (printf "provisioning.sites: domains %q and %q both map to the Secret key %q" (get $domainOfKey $key) $domain $key) -}}
{{- end -}}
{{- $_ := set $domainOfKey $key $domain -}}
{{- $sites = append $sites (dict "domain" $domain "timezone" (.timezone | default $p.timezone) "key" $key) -}}
{{- end -}}
{{- $secretLabels := dict
  "app.kubernetes.io/name" (include "plausible-analytics.provisioning.name" .)
  "app.kubernetes.io/part-of" (include "plausible-analytics.name" .)
  "app.kubernetes.io/component" "shared-links"
  "app.kubernetes.io/managed-by" "plausible-provisioning" -}}
{{- $secretLabels = merge $secretLabels (.Values.labels | default dict) -}}
{{- dict
  "owner" $p.owner
  "sharedLinkName" $p.sharedLinkName
  "dryRun" $p.dryRun
  "secretName" (include "plausible-analytics.provisioning.secretName" .)
  "secretLabels" $secretLabels
  "sites" $sites | toPrettyJson -}}
{{- end -}}
