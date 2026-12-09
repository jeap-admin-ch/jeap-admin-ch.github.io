---
slug: jeap-spring-boot-parent-42.5.0
title: jeap-spring-boot-parent - Release 42.5.0
authors: [jeap-team]
tags: [release]
---

New version [`42.5.0`](https://github.com/jeap-admin-ch/jeap-spring-boot-parent/blob/v42.5.0/CHANGELOG.md) of `jeap-spring-boot-parent` is available.

<!-- truncate -->

### Changed
- update jeap-messaging from 19.44.0 to 19.45.0
- Message signing: the certificates of a subscriber certificate chain can now be configured in any order, the chain is
  ordered by issuer/subject relationship before validation
- Message signing: an entry of a subscriber certificate chain can contain several certificates, e.g. a PEM bundle of
  the intermediate and the root certificate
- update jeap-server-sent-events from 13.44.0 to 13.45.0
- update jeap-messaging-outbox from 18.45.0 to 18.46.0
- update jeap-messaging-sequential-inbox from 22.40.0 to 22.41.0
- update jeap-reaction-observer from 11.48.0 to 11.49.0
- update jeap-spring-modulith-error-handling-starter from 1.50.0 to 1.51.0
- update jeap-audit from 11.45.0 to 11.46.0

