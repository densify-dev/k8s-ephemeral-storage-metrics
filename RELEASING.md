## Image release

### 1. Pick release tag

Use `X.Y.Z` or `vX.Y.Z` for stable releases. Use SemVer prerelease suffixes,
such as `vX.Y.Z-rc.1`, for release candidates. Build metadata (`+...`) is not
supported because Docker tags cannot contain `+`.

```bash
export T=v1.22.1
```

### 2. Update the changelog for a stable release

Add the new version as the first `##` section in [`CHANGELOG.md`](CHANGELOG.md).
Use `## [X.Y.Z]` without a `v` prefix, and include at least one `-` bullet.
Commit the entry before tagging. Stable releases fail early if the top entry
does not match the tag or has no release notes. Prereleases skip this check.

### 3. Create and push tag

Pushing a tag triggers `.github/workflows/release-tag.yml`. Trivy and Docker Scout
scan both `linux/amd64` and `linux/arm64` before publishing. Fixable high or
critical vulnerabilities block the release. Scan reports are attached to the workflow run.

```bash
git tag "$T"
git push origin "$T"
```

### 4. Verify release

Confirm GitHub Actions run succeeds and image reaches Docker Hub. Stable tags
also update `latest`; prerelease tags do not.

### 5. Review the Helm chart PR

After publishing a stable image, the workflow opens or updates a PR in
[`densify-dev/helm-charts`](https://github.com/densify-dev/helm-charts/tree/master/charts/k8s-ephemeral-storage-metrics).
The PR bumps the chart patch version, sets `appVersion` and the default image tag
to the release version, and copies that release's notes into the chart changelog.
Review and merge the PR to release the chart. Prereleases do not update the chart.

After the chart update job succeeds, the workflow publishes a GitHub Release.
It prepends the matching `CHANGELOG.md` entry to GitHub's generated notes.
Existing GitHub Releases are left unchanged on reruns. Prereleases do not create
a GitHub Release.

The workflow requires `KUBEXAUTOMATION_APP_ID` and
`KUBEXAUTOMATION_APP_PRIVATE_KEY`. The GitHub App must be installed on
`densify-dev/helm-charts` with Contents and Pull requests write permissions.
If the chart update fails after the image is published, rerun the failed job.

## Registry configuration

- `DOCKER_USERNAME` and `DOCKER_PASSWORD` secrets are required.
- Optional `DOCKER_IMAGE_REPO` repository variable overrides default
  `docker.io/${DOCKER_USERNAME}/k8s-ephemeral-storage-metrics` target.
