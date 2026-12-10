---
slug: jeap-spring-boot-parent-42.6.1
title: jeap-spring-boot-parent - Release 42.6.1
authors: [jeap-team]
tags: [release]
---

New version [`42.6.1`](https://github.com/jeap-admin-ch/jeap-spring-boot-parent/blob/v42.6.1/CHANGELOG.md) of `jeap-spring-boot-parent` is available.

<!-- truncate -->


### Changed
- Update parent from 13.5.0 to 14.0.0
- postgresql-aws-starter: avoid an additional DB roundtrip per NULL parameter without SQL type (JEAP-7981) by
  setting `spring.jdbc.getParameterType.ignore=true` (Spring does not detect the PostgreSQL driver behind the
  AWS JDBC Wrapper)
- Refactor `CertificateHelperTest` so that the lambdas passed to `assertThrows` contain a single invocation
- postgresql-aws-starter: fix Sonar code smell (empty methods) in the NullParameterRoundtripProbe test helper
- update jeap-spring-boot-starters from 25.43.0 to 25.44.0
- update jeap-messaging from 19.46.0 to 19.47.0
- update jeap-messaging-outbox from 18.47.0 to 18.47.1
- update jeap-messaging-sequential-inbox from 22.42.0 to 22.42.1
- update jeap-reaction-observer from 11.50.0 to 11.50.1
- update jeap-crypto from 11.42.0 to 11.43.0
- update jeap-server-sent-events from 13.46.0 to 13.46.1
- update jeap-open-api-publisher from 8.42.0 to 8.43.0
- update jeap-audit from 11.47.0 to 11.47.1
- update jeap-opensearch-index-type from 1.76.0 to 1.77.0
- update jeap-opensearch-searchitem-api and jeap-opensearch-client-starter from 3.44.0 to 3.45.0
- update jeap-spring-boot-jwe-starter from 1.73.0 to 1.74.0
- update jeap-spring-modulith-error-handling-starter from 1.52.0 to 1.53.0
- update jeap-spring-boot-mcp-starter from 1.15.0 to 1.16.0
- update jeap-spring-boot-tls-starter from 19.78.0 to 19.79.0
- update jeap-spring-boot-config-aws-starter from 19.80.0 to 19.81.0
- update jeap-spring-boot-db-rhos-starter from 19.79.0 to 19.80.0
- update jeap-spring-boot-roles-anywhere-starter from 3.80.0 to 3.81.0
- update jeap-db-schema-publisher from 3.79.0 to 3.80.0
- update jeap-truststore-maven-plugin from 3.78.0 to 3.79.0
- update jeap-opensearch-index-type-registry-maven-plugin from 3.58.0 to 3.59.0

