#!/usr/bin/env bash
set -euo pipefail

: "${VERSION:?Stable image version is required}"
: "${RELEASE_NOTES:?Exporter release notes are required}"
: "${APP_SLUG:?GitHub App slug is required}"
: "${GH_TOKEN:?GitHub App token is required}"

if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "::error::Expected a stable image version, got $VERSION"
  exit 1
fi

repo=densify-dev/helm-charts
branch="update/k8s-ephemeral-storage-metrics-${VERSION}"
work_dir=$(mktemp -d "${RUNNER_TEMP:-/tmp}/helm-charts.XXXXXX")
trap 'rm -rf -- "$work_dir"' EXIT

gh auth setup-git --hostname github.com
git clone --quiet --depth 1 --branch master "https://github.com/${repo}.git" "$work_dir"
cd "$work_dir/charts/k8s-ephemeral-storage-metrics"

ref="refs/heads/${branch}"
remote_branch=$(git ls-remote origin "$ref")
remote_sha=${remote_branch%%$'\t'*}

python3 - <<'PY'
from datetime import datetime, timezone
import os
from pathlib import Path
import re

version = os.environ["VERSION"]
notes = os.environ["RELEASE_NOTES"].strip()
chart = Path("Chart.yaml")
values = Path("values.yaml")
readme = Path("README.md")
changelog = Path("CHANGELOG.md")

def find(pattern, path, text):
    matches = list(re.finditer(pattern, text, re.MULTILINE))
    if len(matches) != 1:
        raise SystemExit(f"Expected one match for {pattern!r} in {path}, found {len(matches)}.")
    return matches[0]

chart_text = chart.read_text()
chart_version = find(r"^version: ([0-9]+\.[0-9]+\.[0-9]+)$", chart, chart_text)
app_version = find(r'^appVersion: ["\']?([0-9]+\.[0-9]+\.[0-9]+)["\']?$', chart, chart_text)
values_text = values.read_text()
image = find(r"^image:\n(?:^[ \t].*\n|^\n)+", values, values_text)
image_tag = find(r'^  tag: ["\']?([0-9]+\.[0-9]+\.[0-9]+)["\']?$', values, image[0])
readme_text = readme.read_text()
readme_tag = find(r'^(\| image\.tag \| string \| `")[^"]*("` \|.*)$', readme, readme_text)
history = changelog.read_text()
heading = f"### Exporter release notes for {version}"

def parts(number):
    return tuple(map(int, number.split(".")))

if any(parts(current) > parts(version) for current in (image_tag[1], app_version[1])):
    print(f"Chart already references a newer exporter than {version}; skipping.")
    raise SystemExit(0)

if image_tag[1] == app_version[1] == version and heading in history.splitlines():
    print(f"Chart already includes exporter {version}; skipping.")
    raise SystemExit(0)

major, minor, patch = parts(chart_version[1])
next_version = f"{major}.{minor}.{patch + 1}"
today = datetime.now(timezone.utc).date()
first_release = re.search(r"^## \[", history, re.MULTILINE)
if first_release is None:
    raise SystemExit(f"No release headings found in {changelog}.")
offset = first_release.start()
nested_notes = re.sub(r"^(#{3,5})(?= )", r"#\1", notes, flags=re.MULTILINE)
entry = (
    f"## [{next_version}] - {today}\n\n"
    f"### Changed\n\n- Updated the exporter image and app version to `{version}`.\n\n"
    f"{heading}\n\n{nested_notes}\n\n---\n\n"
)

chart_text = chart_text.replace(chart_version[0] + "\n", f"version: {next_version}\n", 1)
chart.write_text(chart_text.replace(app_version[0] + "\n", f'appVersion: "{version}"\n', 1))
updated_image = image[0].replace(image_tag[0] + "\n", f'  tag: "{version}"\n', 1)
values.write_text(values_text[:image.start()] + updated_image + values_text[image.end():])
readme.write_text(readme_text[:readme_tag.start()] + readme_tag[1] + version + readme_tag[2] + readme_text[readme_tag.end():])
changelog.write_text(history[:offset] + entry + history[offset:])
PY

if git diff --quiet; then
  exit 0
fi

title="Update k8s-ephemeral-storage-metrics to ${VERSION}"
bot="${APP_SLUG}[bot]"
bot_id=$(gh api "users/${bot}" --jq .id)
git -c user.name="$bot" -c user.email="${bot_id}+${bot}@users.noreply.github.com" \
  commit --quiet -m "$title" -- Chart.yaml values.yaml README.md CHANGELOG.md
git push --quiet --force-with-lease="${ref}:${remote_sha}" origin "HEAD:${ref}"

body="Bumps the chart patch version, sets the app version and default image tag to \`${VERSION}\`, and copies the exporter release notes into the chart changelog.

Workflow run: ${GITHUB_SERVER_URL}/${GITHUB_REPOSITORY}/actions/runs/${GITHUB_RUN_ID}"
existing=$(gh pr list --repo "$repo" --base master --head "$branch" --state open --json number --jq '.[0].number // empty')
if [[ -n "$existing" ]]; then
  gh pr edit "$existing" --repo "$repo" --title "$title" --body "$body"
else
  gh pr create --repo "$repo" --base master --head "$branch" --title "$title" --body "$body"
fi
