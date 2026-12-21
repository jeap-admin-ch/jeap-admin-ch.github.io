---
slug: jeap-spring-boot-parent-44.0.0
title: jeap-spring-boot-parent - Release 44.0.0
authors: [jeap-team]
tags: [release]
---

New version [`44.0.0`](https://github.com/jeap-admin-ch/jeap-spring-boot-parent/blob/v44.0.0/CHANGELOG.md) of `jeap-spring-boot-parent` is available.

<!-- truncate -->

### Changed
- update jeap-reaction-observer from 11.59.0 to 12.0.0
- Property `jeap.reaction.observer.reporting.transport` (`kafka` or `http`) chooses the way an instance reports its
  reactions. Not set, it follows the service: `kafka` with jEAP Messaging, else `http`.
- Module `jeap-reaction-observer-core-autoconfigure`: the Spring configuration of the core, without jEAP Messaging,
  Kafka or Avro. The starter brings it.
- Transport `http`: module `jeap-reaction-observer-http-reporter`, part of the starter, sends the reactions as
  reaction reports to the ingestion API of the Reaction Observer Service (version 15.0.0 or later), authenticated by
  OAuth2 client credentials of a client registration the service brings (e.g. with
  `jeap-spring-boot-security-client-starter`), configured with `jeap.reaction.observer.reporting.http.*`. Missing settings fail the
  start. An interval larger than `jeap.reaction.observer.reporting.http.max-body-size` is sent as several reports.
  Metrics `jeap.reaction.observer.reports` and `jeap.reaction.observer.reports.discarded`.
- Internal refactoring without change of behaviour: the core hands identifications and counts over to a reporter of
  the transport; the Kafka event publication is the reporter of the transport `kafka`. Events, reaction ids and the
  reaction model version are unchanged.
- `ReactionsObservedEventScheduler` is replaced by `ReactionReportingScheduler` in the core.
- The starter can be used by every service, also one without jEAP Messaging: it no longer brings jEAP Messaging,
  Kafka, Avro or a schema registry, and activates only what fits the service. The observation of messages and the
  transport `kafka` are active with jEAP Messaging, which services that use it bring themselves; without it the
  starter reports by `http`. Services that got jEAP Messaging only through the starter have to declare a dependency
  on jEAP Messaging (`jeap-messaging-infrastructure-kafka`) themselves to keep reporting by `kafka`.
- Keep Kafka count events distinct when the clock moves back.

