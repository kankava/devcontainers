#!/usr/bin/env bash
# Runs as root at image build time. Options arrive as upper-cased env vars.
set -euo pipefail

JDK_VERSION="${JDKVERSION:-21}"
CLOJURE_VERSION="${CLOJUREVERSION:-1.12.8.1691}"
LEININGEN="${LEININGEN:-true}"
NODEJS="${NODEJS:-true}"
BABASHKA_VERSION="${BABASHKAVERSION:-1.13.232}"
CLOJURE_LSP_VERSION="${CLOJURELSPVERSION:-2026.10.15-11.42.38}"
CLJ_KONDO_VERSION="${CLJKONDOVERSION:-2026.12.07}"

# deps-new project generator, installed as the `new` tool
DEPS_NEW_TAG=v0.17.0
DEPS_NEW_SHA=657fca6

case "$(uname -m)" in
    x86_64) arch=amd64 ;;
    aarch64 | arm64) arch=aarch64 ;;
    *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac

# rlwrap gives clj line editing; git is used by deps.edn git dependencies
packages=(ca-certificates curl git rlwrap unzip "openjdk-${JDK_VERSION}-jdk-headless")
if [[ "${LEININGEN}" == true ]]; then
    packages+=(leiningen)
fi
if [[ "${NODEJS}" == true ]]; then
    packages+=(nodejs npm)
fi
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${packages[@]}"

# The chosen JDK as the default java, and a fixed JAVA_HOME (must match containerEnv)
# whatever the version and architecture. Leiningen may pull in the distribution's default JRE too.
jdk_dir="/usr/lib/jvm/java-${JDK_VERSION}-openjdk-$(dpkg --print-architecture)"
for tool in java javac; do
    update-alternatives --set "${tool}" "${jdk_dir}/bin/${tool}"
done
ln -sfn "${jdk_dir}" /usr/lib/jvm/jdk

# su - and ssh start without containerEnv's variables: set JAVA_HOME again, as in
# devcontainer-feature.json. The commands themselves are in Debian's own PATH folders
cat > /etc/profile.d/clojure.sh << 'EOF'
export JAVA_HOME="${JAVA_HOME:-/usr/lib/jvm/jdk}"
EOF

tmp="$(mktemp -d)"

# Downloads a release asset and checks it against the .sha256 file published next to it
fetch_verified() {
    local url="$1" dest="$2"
    curl -fsSL --retry 3 "${url}" -o "${dest}"
    echo "$(curl -fsSL --retry 3 "${url}.sha256" | cut -d' ' -f1)  ${dest}" | sha256sum -c -
}

# Clojure CLI; the official installer verifies its own download
(cd "${tmp}" \
    && curl -fsSLO --retry 3 "https://github.com/clojure/brew-install/releases/download/${CLOJURE_VERSION}/linux-install.sh" \
    && bash linux-install.sh --prefix /usr/local)

# `clojure -Tnew app :name me/my-app`. Tools are per-user (~/.clojure/tools), so install it
# as the user the container will run as, and fetch its dependencies (~30 MB in ~/.m2) so
# the first use is quick and works offline.
tool_user="${_REMOTE_USER:-root}"
id -u "${tool_user}" > /dev/null 2>&1 || tool_user=root
su "${tool_user}" -s /bin/bash -c \
    "clojure -Ttools install io.github.seancorfield/deps-new '{:git/tag \"${DEPS_NEW_TAG}\" :git/sha \"${DEPS_NEW_SHA}\"}' :as new && clojure -P -Tnew"

fetch_verified "https://github.com/babashka/babashka/releases/download/v${BABASHKA_VERSION}/babashka-${BABASHKA_VERSION}-linux-${arch}-static.tar.gz" "${tmp}/bb.tar.gz"
tar xzf "${tmp}/bb.tar.gz" -C "${tmp}"
install -m 0755 "${tmp}/bb" /usr/local/bin/bb

fetch_verified "https://github.com/clojure-lsp/clojure-lsp/releases/download/${CLOJURE_LSP_VERSION}/clojure-lsp-native-linux-${arch}.zip" "${tmp}/clojure-lsp.zip"
unzip -q "${tmp}/clojure-lsp.zip" -d "${tmp}"
install -m 0755 "${tmp}/clojure-lsp" /usr/local/bin/clojure-lsp

fetch_verified "https://github.com/clj-kondo/clj-kondo/releases/download/v${CLJ_KONDO_VERSION}/clj-kondo-${CLJ_KONDO_VERSION}-linux-${arch}.zip" "${tmp}/clj-kondo.zip"
unzip -q "${tmp}/clj-kondo.zip" -d "${tmp}"
install -m 0755 "${tmp}/clj-kondo" /usr/local/bin/clj-kondo

rm -rf "${tmp}"
apt-get clean
rm -rf /var/lib/apt/lists/*
