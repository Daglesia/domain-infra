ARG ARGOCD_IMAGE=quay.io/argoproj/argocd:v3.6.6@sha256:f9e5538c04b2939ba54b4b880af4eeefd5cd8a87b4c64c8eb7bafb2e7fa057dc

FROM --platform=$BUILDPLATFORM docker.io/library/alpine:3.25@sha256:69447917796609cfd4bc55d0e4989e311549510ca3c5ee4eb768e25dce5f78bc AS fetch
ARG TARGETARCH

ARG YQ_VERSION="v4.52.4"
ARG YQ_SHA256_amd64="0c4d965ea944b64b8fddaf7f27779ee3034e5693263786506ccd1c120f184e8c"
ARG YQ_SHA256_arm64="4c2cc022a129be5cc1187959bb4b09bebc7fb543c5837b93001c68f97ce39a5d"

ARG KUBECTL_VERSION="1.35.1"
ARG KUBECTL_SHA256_amd64="36e2f4ac66259232341dd7866952d64a958846470f6a9a6a813b9117bd965207"
ARG KUBECTL_SHA256_arm64="706256e21a4e9192ee62d1a007ac0bfcff2b0b26e92cc7baad487a6a5d08ff82"

ARG SOPS_VERSION="3.12.1"
ARG SOPS_SHA256_amd64="cf3136d20a6004405c986a48e179c3c7a731f777fbf105a37bd5dac5c9047100"
ARG SOPS_SHA256_arm64="c7904d07bf1fb3ffdc329b0103ce70ff6a884aa7af7931427402bea0c09cc522"

ARG VALS_VERSION="0.43.5"
ARG VALS_SHA256_amd64="95308951cbde9cdd163b5a66f1a767e9504304643a20fed98ec900628349cb08"
ARG VALS_SHA256_arm64="68a458594338ffd0765c63c1a1cfcee42388b52c4ab747e6e144c9bee29906e3"

# Plugins are shell scripts: one archive for every architecture.
# ArgoCD >= 3.5 bundles Helm 4, where helm-secrets is split into one plugin per type:
# `secrets` (CLI, also holds the helm wrapper) and `secrets-getter` (the secrets:// protocol).
ARG HELM_SECRETS_VERSION="4.7.11"
ARG HELM_SECRETS_CLI_SHA256="3fabc00a556bff5f2a8a52e77540391dde7c0cb4f2e6a9551d30c59b25a9002f"
ARG HELM_SECRETS_GETTER_SHA256="1216307df8dd4af0cc916bda09bf9ddac748b3962ea3d894f9661a1a554a13fc"
# helm-git 1.5.2 has no release assets: the tag's commit, as a GitHub source archive.
ARG HELM_GIT_COMMIT="8f910e377bf743cc07ce963a696b1e7929aebb80"
ARG HELM_GIT_SHA256="3e45869f7e75e35b4a628ae2886b76a19ebf034eb7fa2df8dfdbd3da8777be00"

SHELL ["/bin/ash", "-euo", "pipefail", "-c"]
WORKDIR /dl

# fetch <url> <sha256> <file>: download, and fail the build unless the checksum matches.
RUN cat > /usr/local/bin/fetch <<'EOF'
#!/bin/sh
set -eu
wget -q -O "$3" "$1"
echo "$2  $3" | sha256sum -c -
EOF
RUN chmod +x /usr/local/bin/fetch

RUN case "$TARGETARCH" in amd64|arm64) ;; *) echo "unsupported arch: $TARGETARCH" >&2; exit 1 ;; esac; \
    mkdir -p /out/usr/local/bin /out/usr/local/sbin /out/plugins; \
    eval "sha=\$YQ_SHA256_$TARGETARCH"; \
    fetch "https://github.com/mikefarah/yq/releases/download/${YQ_VERSION}/yq_linux_${TARGETARCH}" "$sha" yq; \
    install -m 0755 yq /out/usr/local/bin/yq; \
    eval "sha=\$KUBECTL_SHA256_$TARGETARCH"; \
    fetch "https://dl.k8s.io/release/v${KUBECTL_VERSION}/bin/linux/${TARGETARCH}/kubectl" "$sha" kubectl; \
    install -m 0755 kubectl /out/usr/local/bin/kubectl; \
    eval "sha=\$SOPS_SHA256_$TARGETARCH"; \
    fetch "https://github.com/getsops/sops/releases/download/v${SOPS_VERSION}/sops-v${SOPS_VERSION}.linux.${TARGETARCH}" "$sha" sops; \
    install -m 0755 sops /out/usr/local/bin/sops; \
    eval "sha=\$VALS_SHA256_$TARGETARCH"; \
    fetch "https://github.com/helmfile/vals/releases/download/v${VALS_VERSION}/vals_${VALS_VERSION}_linux_${TARGETARCH}.tar.gz" "$sha" vals.tar.gz; \
    tar xzf vals.tar.gz vals; \
    install -m 0755 vals /out/usr/local/bin/vals

# The helm wrapper below calls into plugins/secrets.
RUN fetch "https://github.com/jkroepke/helm-secrets/releases/download/v${HELM_SECRETS_VERSION}/secrets-${HELM_SECRETS_VERSION}.tgz" "$HELM_SECRETS_CLI_SHA256" secrets.tgz; \
    tar xzf secrets.tgz -C /out/plugins; \
    test -f /out/plugins/secrets/plugin.yaml; \
    fetch "https://github.com/jkroepke/helm-secrets/releases/download/v${HELM_SECRETS_VERSION}/secrets-getter-${HELM_SECRETS_VERSION}.tgz" "$HELM_SECRETS_GETTER_SHA256" secrets-getter.tgz; \
    tar xzf secrets-getter.tgz -C /out/plugins; \
    test -f /out/plugins/secrets-getter/plugin.yaml; \
    fetch "https://codeload.github.com/aslafy-z/helm-git/tar.gz/${HELM_GIT_COMMIT}" "$HELM_GIT_SHA256" helm-git.tar.gz; \
    tar xzf helm-git.tar.gz -C /out/plugins; \
    mv "/out/plugins/helm-git-${HELM_GIT_COMMIT}" /out/plugins/helm-git; \
    test -f /out/plugins/helm-git/plugin.yaml

COPY --chmod=0755 helm-wrapper.sh /out/usr/local/bin/helm-wrapper.sh
# /usr/local/sbin comes before /usr/local/bin in PATH: ArgoCD's `helm` resolves to the wrapper.
RUN ln -s /usr/local/bin/helm-wrapper.sh /out/usr/local/sbin/helm


FROM ${ARGOCD_IMAGE} AS runtime

ENV HELM_SECRETS_BACKEND="sops" \
    HELM_SECRETS_ALLOWED_BACKENDS="sops" \
    HELM_SECRETS_HELM_PATH=/usr/local/bin/helm \
    HELM_PLUGINS="/home/argocd/.local/share/helm/plugins/" \
    HELM_SECRETS_VALUES_ALLOW_SYMLINKS=false \
    HELM_SECRETS_VALUES_ALLOW_ABSOLUTE_PATH=false \
    HELM_SECRETS_VALUES_ALLOW_PATH_TRAVERSAL=false \
    HELM_SECRETS_WRAPPER_ENABLED=false

COPY --from=fetch /out/usr/local/ /usr/local/
COPY --from=fetch --chown=999:999 /out/plugins/ /home/argocd/.local/share/helm/plugins/

USER 999


# Smoke test, built by the workflow with `--target test` before anything is pushed: renders a
# chart the way ArgoCD does, with a values file encrypted for a throwaway key.
FROM docker.io/library/alpine:3.25@sha256:69447917796609cfd4bc55d0e4989e311549510ca3c5ee4eb768e25dce5f78bc AS test-key
RUN apk add --no-cache age && age-keygen -o /age.key && chmod 0644 /age.key

FROM runtime AS test
COPY --from=test-key /age.key /tmp/age.key
ENV SOPS_AGE_KEY_FILE=/tmp/age.key
RUN set -eu; \
    mkdir -p /tmp/chart/templates; cd /tmp/chart; \
    printf 'apiVersion: v2\nname: smoke\nversion: 0.1.0\n' > Chart.yaml; \
    printf 'kind: ConfigMap\napiVersion: v1\nmetadata:\n  name: smoke\ndata:\n  v: {{ .Values.v }}\n' > templates/cm.yaml; \
    printf 'v: decrypted-ok\n' > plain.yaml; \
    sops --encrypt --age "$(sed -n 's/^# public key: //p' /tmp/age.key)" plain.yaml > secrets.yaml; \
    rm plain.yaml; \
    grep -q 'ENC\[' secrets.yaml; \
    test "$(command -v helm)" = /usr/local/sbin/helm; \
    helm plugin list; \
    helm template smoke . --values secrets://secrets.yaml | grep 'v: decrypted-ok'


# Last stage = what a plain build produces.
FROM runtime
