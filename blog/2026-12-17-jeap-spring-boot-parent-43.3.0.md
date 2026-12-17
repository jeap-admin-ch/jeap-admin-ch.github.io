---
slug: jeap-spring-boot-parent-43.3.0
title: jeap-spring-boot-parent - Release 43.3.0
authors: [jeap-team]
tags: [release]
---

New version [`43.3.0`](https://github.com/jeap-admin-ch/jeap-spring-boot-parent/blob/v43.3.0/CHANGELOG.md) of `jeap-spring-boot-parent` is available.

<!-- truncate -->

### Changed
- update jeap-messaging-outbox from 19.2.0 to 19.3.0
- `JeapKafkaMessageCallback.onSend` is now invoked after the commit instead of while a message is put into the outbox, and no
  longer for transactions that are rolled back, e.g. in tests. See [`onSend` callbacks](https://github.com/jeap-admin-ch/jeap-messaging-outbox/blob/main/docs/sending-messages.md#onsend-callbacks).
- If the outbox is called after the commit or rollback of the surrounding transaction, it now logs an error, and it rejects
  messages with Kafka headers or of encrypted message types with a `TransactionalOutboxException`. See
  [Do not send while a transaction completes](https://github.com/jeap-admin-ch/jeap-messaging-outbox/blob/main/docs/sending-messages.md#do-not-send-while-a-transaction-completes).
- Log and exception messages about a message that could not be sent now contain its `messageId`.
- **Breaking**, only for code that creates a `TransactionalOutbox` itself: the constructor parameter
  `List<JeapKafkaMessageCallback>` was replaced by `AfterCommitMessageCallbackInvoker`, and `TransactionalOutboxConfiguration`
  was added.
- **Breaking**, only for code that implements `DeferredMessageRepository` or calls `DeferredMessage.createDeferredMessage(..)`:
  new method `isJoinedToTransaction()` and new parameter `scheduleAfter`.
- Messages sent with `sendMessage(..)` without transaction synchronization or while the transaction was already being committed
  could get stranded, i.e. they were never sent. The relay now sends them, see
  [Fallback to the relay](https://github.com/jeap-admin-ch/jeap-messaging-outbox/blob/main/docs/sending-messages.md#fallback-to-the-relay).
  - **Upgrade:** messages that are already stranded are not sent automatically, see
    [Stranded messages](https://github.com/jeap-admin-ch/jeap-messaging-outbox/blob/main/docs/failure-handling.md#stranded-messages).
- The gauge `outbox_messages_oldest_waiting_age_seconds` no longer counts stranded messages.
- Some permanent Kafka errors were not recognized as such, so the relay kept retrying the message and did not send the messages
  behind it: message too large for the topic, no write access to the topic, topic does not exist, and message rejected as invalid
  (new failure reason `INVALID_RECORD`). These messages are now marked as failed.
  - **Upgrade:** messages that have blocked the relay up to now are marked as failed, too. Resend them once the cause has been
    fixed and all instances have been upgraded.
  - **Rollback:** older versions cannot read the failure reason `INVALID_RECORD`, remove it first. See
    [Upgrade and rollback](https://github.com/jeap-admin-ch/jeap-messaging-outbox/blob/main/docs/failure-handling.md#upgrade-and-rollback).
- update jeap-spring-modulith-error-handling-starter from 1.60.0 to 1.61.0
- update jeap-audit from 11.54.0 to 11.55.0

