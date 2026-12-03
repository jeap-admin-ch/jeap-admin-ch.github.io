---
slug: jeap-spring-boot-parent-42.0.0
title: jeap-spring-boot-parent - Release 42.0.0
authors: [jeap-team]
tags: [release]
---

New version [`42.0.0`](https://github.com/jeap-admin-ch/jeap-spring-boot-parent/blob/v42.0.0/CHANGELOG.md) of `jeap-spring-boot-parent` is available.

<!-- truncate -->


### Changed
- Update parent from 12.0.1 to 13.0.0
  - io.rest-assured 6.3.0 → 7.0.0 (major)
- REST Assured 7 renamed `json-path` and `xml-path` to `json-path-gpath` and `xml-path-gpath` and no longer
  brings them along with `rest-assured`. The new modules are now managed as well. **Breaking:** projects whose
  tests evaluate JSON or XML paths (e.g. `body("field", ...)`) fail with "no JSON path engine is on the
  classpath" until they add `io.rest-assured:json-path-gpath` (or `xml-path-gpath`) as a test dependency.
  `json-path` and `xml-path` stay managed for now; they relocate to the new names and are removed in REST Assured 8.

