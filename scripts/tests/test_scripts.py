"""Regression tests for publication retries, staged parents and failure detection."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
IMAGE = "registry.test/images/base"
VERSION = "1.2.3"
VARIANTS = [
    {"name": "trixie", "tags": "1.2.3-trixie trixie latest 1 1.2 1.2.3"},
    {"name": "trixie-slim", "tags": "1.2.3-trixie-slim trixie-slim 1-trixie-slim"},
]


class WorkspaceTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.work = Path(self.temp.name)
        self.bin = self.work / "bin"
        self.bin.mkdir()
        self.env = {**os.environ, "PATH": f"{self.bin}:{os.environ['PATH']}"}

    def executable(self, name, content):
        path = self.bin / name
        path.write_text(content)
        path.chmod(0o755)


class ScriptTests(WorkspaceTest):
    def test_build_uses_custom_parent_without_editing_source(self):
        capture = self.work / "config.json"
        source = ROOT / "images/cpp/devcontainer.json"
        original = source.read_bytes()
        self.executable("devcontainer", """#!/usr/bin/env python3
import json, os, pathlib, sys
args = sys.argv[1:]
workspace = pathlib.Path(args[args.index('--workspace-folder') + 1])
pathlib.Path(os.environ['CAPTURE']).write_text(json.dumps({
    'config': (workspace / '.devcontainer/devcontainer.json').read_text(),
    'args': args,
}))
""")
        result = subprocess.run(
            ["bash", str(ROOT / "scripts/build.sh"), "cpp"],
            env={**self.env, "REGISTRY": "localhost:5000/custom", "BUILDX_BUILDER": "test",
                 "DEVCONTAINER": str(self.bin / "devcontainer"), "CAPTURE": str(capture)},
            capture_output=True, text=True,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        data = json.loads(capture.read_text())
        parent_version = json.loads((ROOT / "images/base-debian/image.json").read_text())["version"]
        self.assertIn(f'"image": "localhost:5000/custom/base:{parent_version}-trixie"', data["config"])
        self.assertTrue(any(arg.startswith("localhost:5000/custom/cpp:") for arg in data["args"]))
        self.assertEqual(source.read_bytes(), original)


class ReleaseTests(WorkspaceTest):
    def setUp(self):
        super().setUp()
        shutil.copyfile(Path(__file__).with_name("fake_docker.py"), self.bin / "docker")
        (self.bin / "docker").chmod(0o755)
        self.registry = self.work / "registry.json"
        self.release_dir = self.work / "release"
        self.output = self.work / "output"
        self.repo = self.work / "repo"
        (self.repo / "scripts").mkdir(parents=True)
        for script in ("publish-image.sh", "inputs.sh", "image-info.sh"):
            shutil.copy(ROOT / "scripts" / script, self.repo / "scripts" / script)
        self.git("init", "-q")
        image = self.repo / "images/demo"
        image.mkdir(parents=True)
        (image / "devcontainer.json").write_text('{ "build": { "dockerfile": "Dockerfile" } }\n')
        self.first = self.release_commit(VERSION)
        self.advance_main(self.first)
        self.env.update(NAME="demo", GITHUB_OUTPUT=str(self.output),
                        IMAGE=IMAGE, VERSION=VERSION, REVISION=self.first, BUILD_ID="123",
                        ARCHS='["amd64", "arm64"]', VARIANTS=json.dumps(VARIANTS),
                        RELEASE_DIR=str(self.release_dir), FAKE_REGISTRY=str(self.registry))
        self.write({"tags": {
            f"{IMAGE}:build-123-{variant['name']}-{arch}": f"sha256:{number:064x}"
            for number, (variant, arch) in enumerate(
                ((v, a) for v in VARIANTS for a in ("amd64", "arm64")), 1)
        }, "writes": []})

    def read(self):
        return json.loads(self.registry.read_text())

    def write(self, state):
        self.registry.write_text(json.dumps(state))

    def git(self, *args):
        config = ["-c", "user.name=test", "-c", "user.email=test@example.com",
                  "-c", "commit.gpgsign=false", "-c", "tag.gpgsign=false"]
        return subprocess.run(["git", *config, *args], cwd=self.repo, check=True,
                              capture_output=True, text=True).stdout.strip()

    def commit(self, path, content):
        (self.repo / path).write_text(content)
        self.git("add", "-A")
        self.git("commit", "-q", "-m", f"Change {path}")
        return self.git("rev-parse", "HEAD")

    def release_commit(self, version):
        return self.commit("images/demo/image.json",
                           json.dumps({"version": version, "variants": [v["name"] for v in VARIANTS]}))

    def advance_main(self, commit):
        self.git("update-ref", "refs/remotes/origin/main", commit)

    def fail_during_promotion(self):
        self.run_phase("prepare")
        state = self.read()
        state["fail_after_tag"] = f"{IMAGE}:{VERSION}-trixie"
        self.write(state)
        self.run_phase("promote", success=False)
        state = self.read()
        del state["fail_after_tag"]
        self.write(state)

    def rebuild(self, revision):
        """A new run on another commit, whose builds differ from the first run's."""
        self.env.update(REVISION=revision, BUILD_ID="456")
        state = self.read()
        for number, (variant, arch) in enumerate(
                ((v, a) for v in VARIANTS for a in ("amd64", "arm64")), 100):
            state["tags"][f"{IMAGE}:build-456-{variant['name']}-{arch}"] = f"sha256:{number:064x}"
        self.write(state)

    def run_phase(self, phase, success=True):
        result = subprocess.run(["bash", str(self.repo / "scripts/publish-image.sh"), phase],
                                cwd=self.repo, env=self.env, capture_output=True, text=True)
        self.assertEqual(result.returncode == 0, success, result.stdout + result.stderr)
        return result

    def test_prepare_does_not_publish_release_tags(self):
        self.run_phase("prepare")
        tags = self.read()["tags"]
        self.assertNotIn(f"{IMAGE}:latest", tags)
        self.assertNotIn(f"{IMAGE}:{VERSION}", tags)
        self.assertEqual(len(self.read()["writes"]), 2)
        self.assertEqual(len((self.release_dir / "subjects.txt").read_text().splitlines()), 2)

    def test_promote_uses_attested_digests_for_all_tags(self):
        self.run_phase("prepare")
        subjects = (self.release_dir / "subjects.txt").read_text().splitlines()
        self.run_phase("promote")
        for variant, subject in zip(VARIANTS, subjects):
            for tag in variant["tags"].split():
                self.assertEqual(self.read()["tags"][f"{IMAGE}:{tag}"], "sha256:" + subject.split()[0])

    def test_retry_ignores_changed_staging_and_keeps_subjects(self):
        self.run_phase("prepare")
        subjects = (self.release_dir / "subjects.txt").read_text()
        self.run_phase("promote")
        state = self.read()
        published = {key: value for key, value in state["tags"].items() if ":build-" not in key}
        for key in state["tags"]:
            if ":build-" in key:
                state["tags"][key] = "sha256:" + "f" * 64
        self.write(state)
        self.env["BUILD_ID"] = "456"  # New run, same commit; no new staging tags are needed.
        self.run_phase("prepare")
        self.assertEqual(self.read()["writes"], state["writes"])
        self.assertEqual((self.release_dir / "subjects.txt").read_text(), subjects)
        self.run_phase("promote")
        for tag, digest in published.items():
            self.assertEqual(self.read()["tags"][tag], digest)

    def test_retry_after_partial_promotion(self):
        self.run_phase("prepare")
        state = self.read()
        state["fail_after_tag"] = f"{IMAGE}:{VERSION}-trixie"
        self.write(state)
        self.run_phase("promote", success=False)
        digest = self.read()["tags"][state["fail_after_tag"]]
        state = self.read()
        del state["fail_after_tag"]
        self.write(state)
        self.run_phase("prepare")
        self.run_phase("promote")
        self.assertEqual(self.read()["tags"][f"{IMAGE}:{VERSION}"], digest)

    def test_retry_after_candidate_push_succeeds_but_client_reports_failure(self):
        state = self.read()
        candidate = f"{IMAGE}:release-{VERSION}-{self.first}-trixie"
        state["fail_after_tag"] = candidate
        self.write(state)
        self.run_phase("prepare", success=False)
        state = self.read()
        digest = state["tags"][candidate]
        del state["fail_after_tag"]
        state["tags"][f"{IMAGE}:build-123-trixie-amd64"] = "sha256:" + "f" * 64
        self.write(state)
        self.run_phase("prepare")
        self.run_phase("promote")
        self.assertEqual(self.read()["tags"][f"{IMAGE}:{VERSION}"], digest)

    def test_existing_version_is_never_replaced_after_image_files_change(self):
        self.run_phase("prepare")
        self.run_phase("promote")
        self.rebuild(self.commit("images/demo/Dockerfile", "FROM scratch\n"))
        before = self.read()
        self.run_phase("prepare", success=False)
        self.assertEqual(self.read(), before)

    def test_later_commit_finishes_a_partial_publication(self):
        self.fail_during_promotion()
        subjects = (self.release_dir / "subjects.txt").read_text()
        self.rebuild(self.commit("unrelated.txt", "change\n"))
        self.run_phase("prepare")
        self.assertEqual(self.output.read_text().splitlines()[-1], f"revision={self.first}")
        self.assertEqual((self.release_dir / "subjects.txt").read_text(), subjects)
        self.run_phase("promote")
        for variant, subject in zip(VARIANTS, subjects.splitlines()):
            for tag in variant["tags"].split():
                self.assertEqual(self.read()["tags"][f"{IMAGE}:{tag}"], "sha256:" + subject.split()[0])

    def test_later_commit_builds_its_own_candidates_when_nothing_was_published(self):
        self.run_phase("prepare")
        later = self.commit("unrelated.txt", "change\n")
        self.rebuild(later)
        self.run_phase("prepare")
        self.assertEqual(self.output.read_text().splitlines()[-1], f"revision={later}")
        self.assertIn(f"{IMAGE}:release-{VERSION}-{later}-trixie", self.read()["tags"])

    def test_registry_error_while_looking_for_candidates_stops(self):
        self.fail_during_promotion()
        self.rebuild(self.commit("unrelated.txt", "change\n"))
        state = self.read()
        state["errors"] = {f"{IMAGE}:release-{VERSION}-{self.first}-trixie": "ERROR: unauthorized"}
        self.write(state)
        result = self.run_phase("prepare", success=False)
        self.assertIn("unauthorized", result.stderr)
        self.assertEqual(self.read(), state)

    def test_old_release_cannot_replace_a_higher_released_version(self):
        self.run_phase("prepare")
        self.release_commit("1.2.10")
        self.git("tag", "image_demo_1.2.10")
        before = self.read()
        for phase in ("prepare", "promote"):
            result = self.run_phase(phase, success=False)
            self.assertIn("1.2.10 is already published", result.stderr)
        self.assertEqual(self.read(), before)

    def test_old_release_cannot_replace_a_higher_version_without_its_git_tag(self):
        self.run_phase("prepare")
        self.advance_main(self.release_commit("1.2.10"))
        # Only on main so far: the older release can still go first
        self.run_phase("prepare")
        state = self.read()
        state["tags"][f"{IMAGE}:1.2.10"] = "sha256:" + "f" * 64
        self.write(state)
        self.run_phase("promote", success=False)
        self.assertEqual(self.read(), state)

    def test_old_release_cannot_replace_an_intervening_version_without_its_git_tag(self):
        self.run_phase("prepare")
        self.release_commit("1.2.10")
        self.advance_main(self.release_commit("1.2.11"))  # not published yet
        state = self.read()
        state["tags"][f"{IMAGE}:1.2.10"] = "sha256:" + "f" * 64
        self.write(state)
        for phase in ("prepare", "promote"):
            result = self.run_phase(phase, success=False)
            self.assertIn("1.2.10 is already in the registry", result.stderr)
        self.assertEqual(self.read(), state)

    def test_registry_error_while_looking_for_higher_versions_stops(self):
        self.release_commit("1.2.10")
        self.advance_main(self.release_commit("1.2.11"))
        state = self.read()
        state["errors"] = {f"{IMAGE}:1.2.10": "ERROR: unauthorized"}
        self.write(state)
        self.run_phase("prepare", success=False)
        self.assertEqual(self.read(), state)

    def test_exact_tags_of_every_variant_come_before_moving_tags(self):
        self.run_phase("prepare")
        prepared = len(self.read()["writes"])
        self.run_phase("promote")
        tags = [tag.removeprefix(f"{IMAGE}:") for write in self.read()["writes"][prepared:] for tag in write["tags"]]
        exact = [tag.startswith(VERSION) for tag in tags]
        self.assertEqual(exact, sorted(exact, reverse=True))
        self.assertCountEqual(tags, " ".join(v["tags"] for v in VARIANTS).split())

    def test_lower_released_versions_do_not_block(self):
        self.git("tag", "image_demo_1.2.2")
        self.run_phase("prepare")
        self.run_phase("promote")

    def test_legacy_or_conflicting_exact_tags_block_writes(self):
        for tag in (VERSION, f"{VERSION}-trixie"):
            with self.subTest(tag=tag):
                state = self.read()
                state["tags"][f"{IMAGE}:{tag}"] = "sha256:" + "f" * 64
                self.write(state)
                self.run_phase("prepare", success=False)
                self.assertEqual(self.read(), state)

    def test_inspection_errors_are_not_treated_as_missing(self):
        for error in ("ERROR: unauthorized", "ERROR: lookup registry.test: no such host",
                      "ERROR: credential helper not found", "ERROR: unexpected status: 500"):
            with self.subTest(error=error):
                state = self.read()
                state["errors"] = {f"{IMAGE}:release-{VERSION}-{self.first}-trixie": error}
                self.write(state)
                self.run_phase("prepare", success=False)
                self.assertEqual(self.read(), state)

    def test_promotion_checks_all_variants_before_any_write(self):
        self.run_phase("prepare")
        state = self.read()
        state["tags"][f"{IMAGE}:{VERSION}-trixie-slim"] = "sha256:" + "f" * 64
        self.write(state)
        self.run_phase("promote", success=False)
        self.assertEqual(self.read(), state)


if __name__ == "__main__":
    unittest.main()
