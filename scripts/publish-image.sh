#!/usr/bin/env bash
# Prepare a multi-architecture candidate, then promote its exact digest after attestation.
# Called by build-image.yml; serialized by images.yml's concurrency group.
# Usage: scripts/publish-image.sh prepare|promote
# Environment: NAME (folder under images/), IMAGE, VERSION, REVISION (commit), BUILD_ID (workflow
# run), ARCHS and VARIANTS (workflow JSON inputs), RELEASE_DIR (temporary files shared with the
# attestation step). Needs the full git history and tags.
# prepare writes revision=<commit> to GITHUB_OUTPUT: the commit whose candidates are released,
# an earlier one when finishing its partial publication.
set -euo pipefail

phase="${1:?Usage: scripts/publish-image.sh prepare|promote}"
: "${NAME:?}" "${IMAGE:?}" "${VERSION:?}" "${REVISION:?}" "${VARIANTS:?}" "${RELEASE_DIR:?}"
mkdir -p "${RELEASE_DIR}"

# Only an explicit missing manifest permits a new tag. Authentication, network and other
# registry failures must stop the release, never be mistaken for an unpublished version.
inspect() {
    local ref="$1" manifest
    if manifest="$(docker buildx imagetools inspect "${ref}" --format '{{json .Manifest}}' 2> "${RELEASE_DIR}/inspect.err")"; then
        jq -er '.digest | select(test("^sha256:[0-9a-f]{64}$"))' <<< "${manifest}"
    elif grep -Fxq "ERROR: ${ref}: not found" "${RELEASE_DIR}/inspect.err" ||
         grep -Eq '(MANIFEST_UNKNOWN|manifest unknown)' "${RELEASE_DIR}/inspect.err"; then
        return 0
    else
        cat "${RELEASE_DIR}/inspect.err" >&2
        return 1
    fi
}

check_exact() {
    local ref="$1" expected="$2" existing
    existing="$(inspect "${ref}")"
    if [[ -n "${existing}" && "${existing}" != "${expected}" ]]; then
        echo "Refusing to replace ${ref}. No release candidate with the same image files matches it: bump the version." >&2
        exit 1
    fi
}

candidate() { # <commit> <variant>
    echo "${IMAGE}:release-${VERSION}-$1-$2"
}

higher() { # <version>: whether it's higher than the one being released
    [[ "$1" != "${VERSION}" && "$(printf '%s\n' "$1" "${VERSION}" | sort -V | tail -1)" == "$1" ]]
}

# Rerunning an old release must not move latest, 1, 1.0, ... back from a newer one. A release's
# git tag comes last and can be missing, so also look in the registry for every higher version
# main has had. promote pushes the exact tags first: without one, no moving tag has moved either.
check_not_superseded() {
    local last commits commit version published
    last="$(git tag -l "image_${NAME}_*" | sed "s/^image_${NAME}_//" | sort -V | tail -1)"
    if [[ -n "${last}" ]] && higher "${last}"; then
        echo "Refusing to publish ${NAME} ${VERSION}: ${last} is already published." >&2
        exit 1
    fi
    local -A checked=()
    commits="$(git rev-list --full-history origin/main -- "images/${NAME}/image.json")"
    for commit in ${commits}; do
        version="$(git show "${commit}:images/${NAME}/image.json" 2> /dev/null | jq -r '.version // empty' || true)"
        [[ -n "${version}" && -z "${checked[${version}]:-}" ]] || continue
        checked[${version}]=true
        higher "${version}" || continue
        published="$(inspect "${IMAGE}:${version}")"
        if [[ -n "${published}" ]]; then
            echo "Refusing to publish ${NAME} ${VERSION}: ${version} is already in the registry." >&2
            exit 1
        fi
    done
}

# Whether a commit has a candidate for every variant, and they match the exact tags in published.
# Called as a condition, where set -e is off: registry errors need their own exit.
matches_published() { # <commit>
    local variant digest
    for variant in "${variants[@]}"; do
        digest="$(inspect "$(candidate "$1" "${variant}")")" || exit 1
        [[ -n "${digest}" ]] || return 1
        [[ -z "${published[${variant}]:-}" || "${published[${variant}]}" == "${digest}" ]] || return 1
    done
}

# The commit whose candidates to release: this one, unless the version is already partly
# published from an earlier commit with the same image files. If none matches, stays on this
# commit, where check_exact refuses to replace the existing tags.
find_source() {
    local variant commit inputs partial=false
    declare -A published
    for variant in "${variants[@]}"; do
        published[${variant}]="$(inspect "${IMAGE}:${VERSION}-${variant}")"
        [[ -z "${published[${variant}]}" ]] || partial=true
    done
    source="${REVISION}"
    ${partial} || return 0
    inputs="$(scripts/inputs.sh "${NAME}")"
    mapfile -t inputs <<< "${inputs}"
    while IFS= read -r commit; do
        git diff --quiet "${commit}" "${REVISION}" -- "${inputs[@]}" || continue
        if matches_published "${commit}"; then
            source="${commit}"
            return 0
        fi
    done < <(git rev-list "${REVISION}")
}

mapfile -t variants < <(jq -r '.[].name' <<< "${VARIANTS}")
check_not_superseded

is_exact() { # <tag>
    [[ "$1" == "${VERSION}" || "$1" == "${VERSION}-"* ]]
}

# Tag every variant's attested digest with its exact or its moving tags
push_tags() { # <exact|moving>
    local index digest tag tags args kind
    while IFS= read -r index; do
        digest="$(jq -r .digest <<< "${index}")"
        read -ra tags <<< "$(jq -r .tags <<< "${index}")"
        args=()
        for tag in "${tags[@]}"; do
            kind=moving
            if is_exact "${tag}"; then kind=exact; fi
            [[ "${kind}" == "$1" ]] || continue
            args+=(--tag "${IMAGE}:${tag}")
        done
        (( ${#args[@]} > 0 )) || continue
        # One index source is copied byte-for-byte, preserving its attested digest.
        docker buildx imagetools create "${args[@]}" "${IMAGE}@${digest}"
    done < "${RELEASE_DIR}/indexes.jsonl"
}

case "${phase}" in
    prepare)
        : "${BUILD_ID:?}" "${ARCHS:?}"
        find_source
        if [[ "${source}" != "${REVISION}" ]]; then
            echo "Finishing the publication of ${VERSION} started from ${source}"
        fi
        echo "revision=${source}" >> "${GITHUB_OUTPUT:-/dev/null}"
        # A retry starts clean locally, but reuses the candidate already stored in the registry.
        : > "${RELEASE_DIR}/subjects.txt"
        : > "${RELEASE_DIR}/indexes.jsonl"
        for variant in "${variants[@]}"; do
            candidate="$(candidate "${source}" "${variant}")"
            digest="$(inspect "${candidate}")"
            # Check both exact tags before writing anything, including a new candidate.
            check_exact "${IMAGE}:${VERSION}-${variant}" "${digest}"
            if [[ "${variant}" == "${variants[0]}" ]]; then
                check_exact "${IMAGE}:${VERSION}" "${digest}"
            fi
            if [[ -z "${digest}" ]]; then
                mapfile -t sources < <(jq -r --arg image "${IMAGE}" --arg id "${BUILD_ID}" --arg variant "${variant}" \
                    '.[] | "\($image):build-\($id)-\($variant)-\(.)"' <<< "${ARCHS}")
                docker buildx imagetools create --tag "${candidate}" "${sources[@]}"
                digest="$(inspect "${candidate}")"
                [[ -n "${digest}" ]] || { echo "Candidate disappeared: ${candidate}" >&2; exit 1; }
            fi
            echo "${digest#sha256:}  ${IMAGE}" >> "${RELEASE_DIR}/subjects.txt"
            jq -c --arg variant "${variant}" --arg digest "${digest}" \
                '.[] | select(.name == $variant) | . + {$digest}' <<< "${VARIANTS}" >> "${RELEASE_DIR}/indexes.jsonl"
        done
        ;;
    promote)
        # Preflight every exact tag before advancing any moving tag. Read the digests that
        # were attested, not the staging tags, which a full rerun may have rebuilt.
        while IFS= read -r index; do
            digest="$(jq -r .digest <<< "${index}")"
            read -ra tags <<< "$(jq -r .tags <<< "${index}")"
            for tag in "${tags[@]}"; do
                if is_exact "${tag}"; then
                    check_exact "${IMAGE}:${tag}" "${digest}"
                fi
            done
        done < "${RELEASE_DIR}/indexes.jsonl"
        # Exact tags first, for check_not_superseded
        push_tags exact
        push_tags moving
        ;;
    *) echo "Usage: scripts/publish-image.sh prepare|promote" >&2; exit 1 ;;
esac
