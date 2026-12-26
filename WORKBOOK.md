# DBRE practice record

Copy this file outside the repository. Keep one entry per attempt. Record
measurements from your own run and omit passwords or connection secrets.

## Progress

- [ ] Cluster lifecycle
- [ ] Maintenance and performance
- [ ] Concurrency and capacity
- [ ] Physical replication
- [ ] Logical replication
- [ ] Recovery
- [ ] Access control
- [ ] Upgrades
- [ ] Availability
- [ ] Automation
- [ ] Final assessment

## Exercise record

| Field | Evidence |
| --- | --- |
| Date, exercise and attempt | |
| Engine version, project, instance and role | |
| Client symptom and affected scope | |
| Baseline and first observed failure in UTC | |
| Hypothesis and a check that could disprove it | |
| Observation and interpretation | |
| Proposed action, risk and stopping condition | |
| Rollback or recovery path | |
| Result through the application path | |
| Remaining risk and next diagnostic | |
| Independent repeat and outcome | |

## Recovery assessment

| Measurement | Result |
| --- | --- |
| Last known good write and replay position | |
| First failed client probe in UTC | |
| First successful fresh connection and write in UTC | |
| Observed interruption and sampling interval | |
| Old and new leader, timeline and client address | |
| Confirmed marker present or missing | |
| Time to restored redundancy | |
| Backup and recovery target for deletion drill | |
| Restored records and excluded changes | |
| Decision to resume or hold writes, with evidence | |

## Incident review

Write a short update for the application owner. Include the impact, the
timeline, the mitigation and the verification result. Then write one
preventive change with an owner and a test that would catch recurrence.
