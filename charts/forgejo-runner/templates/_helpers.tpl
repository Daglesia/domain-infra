{{- define "forgejo-runner.name" -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "forgejo-runner.labels" -}}
app.kubernetes.io/name: {{ include "forgejo-runner.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Name of one runner pool's resources. Call with (dict "root" $ "runner" $runner).
A pool with an empty `name` keeps the release name, so the original runner's
Deployment selector, PVC (and its .runner registration) are unchanged.
*/}}
{{- define "forgejo-runner.poolName" -}}
{{- $base := include "forgejo-runner.name" .root -}}
{{- if .runner.name -}}
{{- printf "%s-%s" $base .runner.name | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- $base -}}
{{- end -}}
{{- end }}

{{/*
Token of a pool with `connection` (a runner created in Forgejo's UI: UUID + token).
Call with (dict "root" $ "runner" $runner).
*/}}
{{- define "forgejo-runner.connectionToken" -}}
{{- $tokens := .root.Values.runner.connectionTokens | default dict -}}
{{- required (printf "runner.connectionTokens.%s must be set in secrets.yaml: the token shown by Settings > Actions > Runners > Create new runner" .runner.name) (index $tokens .runner.name) -}}
{{- end }}

{{- define "forgejo-runner.poolLabels" -}}
app.kubernetes.io/name: {{ include "forgejo-runner.poolName" . }}
app.kubernetes.io/instance: {{ .root.Release.Name }}
app.kubernetes.io/managed-by: {{ .root.Release.Service }}
{{- end }}
