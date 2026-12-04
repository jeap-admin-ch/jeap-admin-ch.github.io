---
slug: jeap-spring-boot-parent-42.2.0
title: jeap-spring-boot-parent - Release 42.2.0
authors: [jeap-team]
tags: [release]
---

New version [`42.2.0`](https://github.com/jeap-admin-ch/jeap-spring-boot-parent/blob/v42.2.0/CHANGELOG.md) of `jeap-spring-boot-parent` is available.

<!-- truncate -->


### Added
- Manage `jeap-spring-boot-db-rhos-starter` 19.75.0, which evicts HikariCP connections that became read-only after a
  PostgreSQL BCP/RHOS failover or switchover (SQLSTATE `25006`).

### Changed
- `jeap-spring-boot-db-migration-starter` now lives in the `jeap-spring-boot-db-rhos-starter` repository and is
  released together with it. Both artifacts are managed by `jeap-db-rhos-starter.version`, which replaces
  `jeap-db-migration-starter.version`. `jeap-spring-boot-db-migration-starter` is updated from 19.74.0 to 19.75.0.
  **Note:** projects that override the old property must override the new one.

