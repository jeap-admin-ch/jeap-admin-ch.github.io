---
slug: jeap-messaging-outbox-encrypts-messages
title: The transactional outbox now encrypts messages (jeap-messaging-outbox 19.0.0)
authors: [jeap-team]
tags: [announcement]
---

Message types whose producer contract declares an `encryptionKeyId` were not encrypted with jeap-crypto when
they were sent through the transactional outbox. `jeap-messaging-outbox` 19.0.0 fixes this: the outbox signs
and encrypts such messages when they are put into the outbox, so they are never stored unencrypted in the
database either. The release contains breaking changes, so please read the upgrade notes below.

You get it with `jeap-spring-boot-parent` 43.0.0, which manages `jeap-messaging-outbox` 19.0.0 and
`jeap-messaging` 19.52.0. The parent has a new major version because of the breaking changes of the outbox.

<!-- truncate -->

## The problem

The outbox serialized messages without Kafka record headers. The jEAP serializers only encrypt when they can
mark the record as encrypted with the header `jeap_encrypted_value`, because consumers only decrypt records
that carry this header. As a result:

- With the Confluent schema registry, a message of an encrypted message type was **sent in plain text**,
  without any error.
- With AWS Glue, putting the message into the outbox failed with a `NullPointerException`, and the
  transaction of the caller was rolled back.

Either way the messages were stored in plain text in the table `deferred_message`.

## What changed

When a message of an encrypted message type is put into the outbox, the outbox now serializes it like a
Kafka producer would: the jEAP serializer signs the value, encrypts it and adds the headers `jeap-sign`,
`jeap-sign-key` (if there is a key), `jeap-cert` and `jeap_encrypted_value`. The outbox stores the
ciphertext in `deferred_message` and the headers in the table `deferred_message_header`. When the message is
sent, the relay adds the stored headers unchanged. It does not decrypt the message, so no decryption
permission is needed and the relay makes no key service call for these messages.

Signing happens before encryption because consumers verify the signature over the decrypted bytes. The
signature of an encrypted message is therefore created when it is put into the outbox. Messages of message
types without encryption are signed when they are sent, as before.

## What you need to do

The table `deferred_message_header` is now part of the outbox schema and **required in every service that uses the
outbox**, also if you do not send encrypted message types. The library does not ship migrations, so:

1. **Create the table** with a migration of your service **before** you update, if it is not already present (services that
   already used the optional header storage with `headers-enabled=true` have it). It is compatible with older versions of the
   outbox. For PostgreSQL:

   ```sql
   CREATE TABLE deferred_message_header
   (
       deferred_message_id BIGINT       NOT NULL,
       header_index        INTEGER      NOT NULL,
       header_name         VARCHAR(255) NOT NULL,
       header_value        BYTEA,
       PRIMARY KEY (deferred_message_id, header_index),
       FOREIGN KEY (deferred_message_id) REFERENCES deferred_message (id) ON DELETE CASCADE
   );
   ```

2. **Make sure your consumers can decrypt** before the producer is updated, if you send encrypted message types. Until now
   they received these messages in plain text, so they may not be configured for decryption yet.
3. Remove the property `jeap.messaging.transactional-outbox.headers-enabled` if you set it. It no longer exists, the header
   storage is always on.

The application fails to start with an explanatory error if the table cannot be read, so a missing migration is noticed at
once and never leads to failing or unencrypted sends later.

If you create the schema with `spring.jpa.hibernate.ddl-auto` (for example in tests), add a script for this table: it has no
JPA entity, so Hibernate does not create it.

## Messages that are already in the outbox

Nothing has to be emptied before the update. Messages of an encrypted type that are still stored in plain
text when the new version starts are recognized by the missing encryption marker and are signed and
encrypted when they are sent. This needs access to the key service in the sending instance. If signing or
encrypting fails, the message is marked as failed with the new failure reason `ENCRYPTION_FAILED` and never sent in
plain text. The plain text stays in the database row until
the housekeeping removes it, so let the new version send the pending messages soon after the update.

## Rolling deployments and rollbacks

During a rolling deployment, an instance that still runs the old version may pick up a message that a new
instance has already encrypted. It then adds a signature over the ciphertext, and consumers reject the
message. Set `scheduled-relay-enabled=false` on the old instances, or stop them, before the new instances send
encrypted messages.

Do not roll back to an earlier major version while encrypted message types are in use: an older instance
sends pending encrypted messages incorrectly and marks them as sent.

## Certificates and monitoring

Consumers reject a message if the certificate that signed it has expired when the message is received. For
encrypted message types the signature is created when the message is put into the outbox, so a message that
waits in the outbox longer than the validity of the certificate becomes unusable. Rotate the certificate in
the usual order (add the new certificate to the consumers, switch the producer, remove the old certificate
last) and keep the old certificate on the consumers at least as long as a message can stay in the outbox.

To help with this, the outbox has a new gauge `outbox_messages_oldest_waiting_age_seconds`, the age of the
oldest message that the relay will still send (not sent yet and not failed, or marked for a resend). Alert on a
fixed threshold that is shorter than the time the old certificate stays valid after a rotation. Do not derive
the threshold from `jeap_messaging_signature_certificate_days_remaining`: it shows the current certificate and
jumps up after a rotation, while waiting encrypted messages are still signed with the old certificate. In
addition, the send metric `jeap_messaging` of the outbox now reports `encrypted="1"` for encrypted messages; it
always reported `encrypted="0"` before.

## Changes for custom implementations

- `MessageSerializer` has a new method `isEncryptionRequired(Message)` without a default, so a custom
  implementation does not compile until it decides. If it returns `true`, the implementation must also override
  `serializeMessage(message, topic, headers)` and `serializeKey(key, topic, headers)`.
- The constructor of `TransactionalOutbox` has a new parameter `OutboxMessageHeadersRepository` and its method
  `setMessageHeadersRepository` was removed.
- `OutboxMetrics.countMessagingSend` has a new parameter `boolean encrypted`.
- `DeferredMessageRepository` has a new method `findCreatedOfOldestWaitingMessage()`.
- The header name `jeap_encrypted_value` is reserved and rejected in custom headers.
- The outbox now builds its own `JdbcTemplate` from the primary `DataSource` instead of
  using a `JdbcTemplate` bean of your application.

A matching change in `jeap-messaging` replaces the misleading `NullPointerException`: the AWS Glue serializer
now fails with an explanatory `IllegalStateException` if a value of an encrypted message type is serialized
without record headers. Its documentation also describes the rotation of the publisher certificate.

See the [documentation](https://github.com/jeap-admin-ch/jeap-messaging-outbox/blob/main/docs/encryption-and-signing.md)
for the details, including the rollout, rollback and certificate rotation, and the
[changelog](https://github.com/jeap-admin-ch/jeap-messaging-outbox/blob/main/CHANGELOG.md).
The [jeap-messaging documentation](https://github.com/jeap-admin-ch/jeap-messaging/blob/main/docs/encrypting-messages.md)
explains how encryption is configured for message types.
