---
slug: jeap-spring-boot-parent-43.2.0
title: jeap-spring-boot-parent - Release 43.2.0
authors: [jeap-team]
tags: [release]
---

New version [`43.2.0`](https://github.com/jeap-admin-ch/jeap-spring-boot-parent/blob/v43.2.0/CHANGELOG.md) of `jeap-spring-boot-parent` is available.

<!-- truncate -->

### Changed
- update jeap-crypto from 11.48.0 to 11.49.0
- Improved the validation of Vault key references: the secret engine path and the key name may contain letters, digits, `_`, `-` and `.`, with path segments separated by a single `/`. The path and the key name are each limited to 512 characters. Other secret engine paths and key names are no longer supported, neither in the configuration nor when decrypting existing data.
- Vault key references are now validated when they are created, e.g. from the configuration at application startup.
- Key references and key provider ids that are not valid are no longer included in exception messages.
- update jeap-messaging from 19.53.0 to 19.54.0
- update jeap-server-sent-events from 13.52.0 to 13.53.0
- update jeap-messaging-outbox from 19.1.0 to 19.2.0
- update jeap-messaging-sequential-inbox from 22.48.0 to 22.49.0
- update jeap-reaction-observer from 11.56.0 to 11.57.0
- update jeap-spring-modulith-error-handling-starter from 1.59.0 to 1.60.0
- update jeap-audit from 11.53.0 to 11.54.0

