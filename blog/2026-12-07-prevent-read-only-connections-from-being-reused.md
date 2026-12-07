---
slug: prevent-read-only-connections-from-being-reused
title: Prevent read-only connections from being reused (PostgreSQL)
authors: [jeap-team]
tags: [announcement]
---

After a PostgreSQL failover or switchover, a connection pool can keep handing out a connection that
is attached to a node that has become read-only, and every write on it fails with SQLSTATE `25006`.
The new `jeap-spring-boot-db-rhos-starter` makes HikariCP discard such connections automatically.

<!-- truncate -->

## The problem

When the primary role of a PostgreSQL cluster moves to another node, the database endpoint of your
service is re-pointed to the new primary. That only affects **new** connections. A connection pool such
as HikariCP keeps connections open and reuses them, so some pooled connections may still be attached to
the node that is now a read-only replica, or a new connection may briefly be routed there while the
endpoint is still being updated.

Such a connection often still looks healthy: a validation query like `SELECT 1` succeeds, because reads
still work. Only a write fails, with SQLSTATE `25006` (`read_only_sql_transaction`, for example
`cannot execute INSERT in a read-only transaction`). Because the pool keeps handing out the same
connection, every retry fails with the same error until the pool is restarted.

## The solution

HikariCP lets an application decide, for every `SQLException` raised on a pooled connection, whether the
connection must be evicted (closed and removed from the pool). The new starter provides
`EvictReadOnlyTransaction`, which asks for eviction on SQLSTATE `25006` and leaves everything else to
HikariCP's default behaviour. The next borrow from the pool then opens a fresh physical connection that
reaches the current primary.

The override is installed on every auto-configured `HikariDataSource` through a `BeanPostProcessor`, so
there is no class-name property to configure. A data source that already has its own exception override
is left untouched.

## How to use it

Add the dependency; the version is managed by `jeap-spring-boot-parent`:

```xml
<dependency>
    <groupId>ch.admin.bit.jeap</groupId>
    <artifactId>jeap-spring-boot-db-rhos-starter</artifactId>
</dependency>
```

No further configuration is needed. To opt out, for example to install your own override, set:

```yaml
database-rhos:
  read-only-transaction-eviction-enabled: false
```

The starter evicts the broken connection, but the statement that failed is not repeated for you. If a
single failed request is not acceptable, retry the transaction in your application, for example with
Spring Retry. The retry then gets a fresh connection.

## How we tested it

A unit test only proves that the override returns the right value, so we also tested against real
clusters:

- Against a primary and a hot standby PostgreSQL in Docker: a pooled connection to the read-only node
  is evicted after the first `25006`, while the same service without the starter keeps failing after the
  endpoint has been switched to the primary.
- Against a Patroni cluster (the same image as on the platform) behind a load balancer that is updated
  late, with a real switchover. The service with the starter recovers after the endpoint is updated,
  the service without it keeps its read-only connection.

During a regular switchover the demoted node restarts, so most pooled connections are simply closed
(SQLSTATE `57P01`) and HikariCP replaces them on its own. The `25006` case needs a connection that
reaches a read-only node, which is why it is rare, but then it does not fix itself.

## Related changes

- The starter is independent of `jeap-spring-boot-db-migration-starter`; you can use either or both.
- `jeap-spring-boot-db-migration-starter` now lives in the same repository and is released together with
  the new starter at the same version. The previous repository is discontinued, and its release history
  was moved to the changelog of the new one.

See the [documentation](https://github.com/jeap-admin-ch/jeap-spring-boot-db-rhos-starter/tree/main/docs/db-rhos-starter)
for details.
