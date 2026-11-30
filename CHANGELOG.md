# Changelog

This changelog starts with the first release of the Kubex fork.

## [1.22.2] - 2026-11-30

### Added

- Expose `k8s_ephemeral_storage_metrics_build_info` with the release version and Git revision.

### Changed

- Sync exporter changes from upstream `1.21.5` and update to Go `1.27.4`.
- Calculate container and `emptyDir` limit percentages directly from bytes and allow readings above 100%.
- Update GitHub Actions and pin actions to release commits.

### Fixed

- Keep lookup and eviction separate for same-named pods in different namespaces.
- Include native sidecars in container storage limit and volume metrics.
- Use the target architecture for the runtime image.

## [1.22.0] - 2026-08-04

### Added

- Add container log capacity and available-byte metrics, and a Kind workload script for testing ephemeral storage.

### Changed

- Sync exporter changes from upstream `1.21.3`, including scrape-driven pod metric eviction and a dedicated readiness endpoint.

## [1.21.0] - 2026-07-03

### Added

- Expand unit test coverage and run Go tests in CI.

### Changed

- Update package dependencies.

## [1.20.0] - 2026-02-20

### Added

- Publish fork images to Docker Hub from release tags.
- Add container root filesystem and log usage metrics to the fork.

### Changed

- Move Helm chart ownership to `densify-dev/helm-charts`.
