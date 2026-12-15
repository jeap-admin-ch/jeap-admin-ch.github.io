---
slug: jeap-spring-boot-parent-42.8.1
title: jeap-spring-boot-parent - Release 42.8.1
authors: [jeap-team]
tags: [release]
---

New version [`42.8.1`](https://github.com/jeap-admin-ch/jeap-spring-boot-parent/blob/v42.8.1/CHANGELOG.md) of `jeap-spring-boot-parent` is available.

<!-- truncate -->

### Changed
- update jeap-spring-boot-starters from 25.47.0 to 25.47.1
- security-starter: read the client id of access tokens from the claims `client_id`, `azp` and `clientId` (in this order) instead of from `clientId` only. `JeapAuthenticationToken.getClientId()` and the log messages about tokens without an audience now also provide the client id for user tokens issued by Keycloak.
- security-starter: the log message about a token with a non-matching audience now identifies the token (issuer, subject, client id, context, audience).
- update jeap-spring-boot-mcp-starter from 1.19.0 to 1.19.1
- update jeap-starter from 25.47.0 to 25.47.1
- update jeap-crypto from 11.46.0 to 11.46.1
- update jeap-spring-boot-vault-starter from 25.47.0 to 25.47.1
- update jeap-opensearch-searchitem-api from 3.48.0 to 3.48.1
- update jeap-opensearch-client-starter from 3.48.0 to 3.48.1
- update jeap-messaging from 19.50.0 to 19.50.1
- update jeap-server-sent-events from 13.49.0 to 13.49.1
- update jeap-messaging-outbox from 18.50.0 to 18.50.1
- update jeap-messaging-sequential-inbox from 22.45.0 to 22.45.1
- update jeap-spring-boot-security-starter from 25.47.0 to 25.47.1
- update jeap-reaction-observer from 11.53.0 to 11.53.1
- update jeap-spring-modulith-error-handling-starter from 1.56.0 to 1.56.1
- update jeap-audit from 11.50.0 to 11.50.1

