---
slug: jeap-spring-boot-parent-43.0.0
title: jeap-spring-boot-parent - Release 43.0.0
authors: [jeap-team]
tags: [release]
---

New version [`43.0.0`](https://github.com/jeap-admin-ch/jeap-spring-boot-parent/blob/v43.0.0/CHANGELOG.md) of `jeap-spring-boot-parent` is available.

<!-- truncate -->

### Changed
- update jeap-messaging from 19.51.0 to 19.52.0
- The Glue serializer fails with an explanatory `IllegalStateException` instead of a `NullPointerException` if a value of
  an encrypted message type is serialized without record headers.
- Documented the rotation of the publisher certificate and that encryption requires record headers.
- update jeap-server-sent-events from 13.50.0 to 13.51.0
- update jeap-messaging-sequential-inbox from 22.46.0 to 22.47.0
- update jeap-reaction-observer from 11.54.0 to 11.55.0
- update jeap-messaging-outbox from 18.51.0 to 19.0.0
- Message types whose producer contract declares an `encryptionKeyId` are now signed and encrypted with jeap-crypto when they are
  put into the outbox. Previously they were stored and sent in plain text (Confluent) or could not be enqueued (Glue,
  `NullPointerException`). The signature and encryption headers are stored in `deferred_message_header` and sent unchanged by the
  relay. See [Encryption and signing](https://github.com/jeap-admin-ch/jeap-messaging-outbox/blob/main/docs/encryption-and-signing.md).
- update jeap-messaging from 19.51.0 to 19.52.0.
- **Breaking:** The table `deferred_message_header` is now part of the outbox schema and required in every service, see
  [Database](https://github.com/jeap-admin-ch/jeap-messaging-outbox/blob/main/docs/database.md#header-storage). Create it with a migration before you update. The application fails to start if the
  table cannot be read. The property `jeap.messaging.transactional-outbox.headers-enabled` was removed, header storage is
  always on. The built-in header repository builds its own `JdbcTemplate` from the primary `DataSource`. Services that create their
  schema with `spring.jpa.hibernate.ddl-auto` (for example in tests) need a script for this table, because it has no JPA entity.
- **Breaking:** The constructor of `TransactionalOutbox` has a new parameter `OutboxMessageHeadersRepository` and its method
  `setMessageHeadersRepository` was removed.
- **Breaking:** `OutboxMetrics.countMessagingSend` has a new parameter `boolean encrypted`, `DeferredMessageRepository` has a new method
  `findCreatedOfOldestWaitingMessage()`, and custom `MessageSerializer` implementations must implement the new method
  `isEncryptionRequired` and, if it returns `true`, override `serializeMessage(message, topic, headers)` and
  `serializeKey(key, topic, headers)` (they delegate to the old methods by default).
- Messages of encrypted types that are still plain text when the outbox is updated are signed and encrypted when they are sent,
  see [Rollout](https://github.com/jeap-admin-ch/jeap-messaging-outbox/blob/main/docs/encryption-and-signing.md#rollout).
- **Rollback:** Do not roll back to 18.x while encrypted message types are in use, see
  [Rollback](https://github.com/jeap-admin-ch/jeap-messaging-outbox/blob/main/docs/encryption-and-signing.md#rollback). Older instances cannot read the new failure reasons either.
- New send failure reason `ENCRYPTION_FAILED`, see [Failure handling](https://github.com/jeap-admin-ch/jeap-messaging-outbox/blob/main/docs/failure-handling.md).
- New gauge `outbox_messages_oldest_waiting_age_seconds` and `encrypted` tag value on the `jeap_messaging` send metric, see
  [Metrics](https://github.com/jeap-admin-ch/jeap-messaging-outbox/blob/main/docs/metrics.md).
- The header name `jeap_encrypted_value` is reserved.
- update jeap-spring-modulith-error-handling-starter from 1.57.0 to 1.58.0
- update jeap-audit from 11.51.0 to 11.52.0

