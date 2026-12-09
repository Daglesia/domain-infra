ARG ARGOCD_IMAGE=quay.io/argoproj/argocd:v3.3.2@sha256:5882f28f7aaeaac397949c4511fdc1ad66c1260af44166ccf7e57aca3d7b9797

FROM --platform=$BUILDPLATFORM docker.io/library/alpine:3.22@sha256:49340b346798875b5592e5d420241f2f9cfba5f47e62ebb1446a1b34734e898f AS fetch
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
ARG HELM_SECRETS_VERSION="v4.7.5"
ARG HELM_SECRETS_SHA256="f1e332f159e67100612815dcb8773ea46ae75a682fcf058c29bd300581fe2401"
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

# Same directory names `helm plugin install <git url>` gives them upstream
# (the helm wrapper below calls into plugins/helm-secrets).
RUN fetch "https://github.com/jkroepke/helm-secrets/releases/download/${HELM_SECRETS_VERSION}/helm-secrets.tar.gz" "$HELM_SECRETS_SHA256" helm-secrets.tar.gz; \
    tar xzf helm-secrets.tar.gz -C /out/plugins; \
    test -f /out/plugins/helm-secrets/plugin.yaml; \
    fetch "https://codeload.github.com/aslafy-z/helm-git/tar.gz/${HELM_GIT_COMMIT}" "$HELM_GIT_SHA256" helm-git.tar.gz; \
    tar xzf helm-git.tar.gz -C /out/plugins; \
    mv "/out/plugins/helm-git-${HELM_GIT_COMMIT}" /out/plugins/helm-git; \
    test -f /out/plugins/helm-git/plugin.yaml

COPY --chmod=0755 helm-wrapper.sh /out/usr/local/bin/helm-wrapper.sh
# /usr/local/sbin comes before /usr/local/bin in PATH: ArgoCD's `helm` resolves to the wrapper.
RUN ln -s /usr/local/bin/helm-wrapper.sh /out/usr/local/sbin/helm


FROM ${ARGOCD_IMAGE}

ENV HELM_SECRETS_BACKEND="sops" \
    HELM_SECRETS_HELM_PATH=/usr/local/bin/helm \
    HELM_PLUGINS="/home/argocd/.local/share/helm/plugins/" \
    HELM_SECRETS_VALUES_ALLOW_SYMLINKS=false \
    HELM_SECRETS_VALUES_ALLOW_ABSOLUTE_PATH=false \
    HELM_SECRETS_VALUES_ALLOW_PATH_TRAVERSAL=false \
    HELM_SECRETS_WRAPPER_ENABLED=false

COPY --from=fetch /out/usr/local/ /usr/local/
COPY --from=fetch --chown=999:999 /out/plugins/ /home/argocd/.local/share/helm/plugins/

USER 999
