# Trials: an assistant writes an agent, and another breaks its rules

[日本語](m3-trials.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-20, for M3 ([plan](../PLAN.md#21-work-given-to-ai-assistants), section 2.1). One new session of Claude wrote the [agent](../GLOSSARY.md#agent) for APB4. Another one wrote traffic that breaks the rules of APB4 and AXI4, without having seen the rules that the interfaces check. The agents for AXI4 and for the interrupt were written by the session that wrote the prompt, so they are no trial of it.

## How it was done

| Point | Agent for APB4 | Traffic that breaks the rules |
| --- | --- | --- |
| Assistant and model | Claude, `claude-opus-5-5`, a subagent of Claude Code | The same |
| Given | The prompt, a brief for APB4, and the commands of the simulator | The signals of both interfaces without an assertion, and a brief |
| Prompt | [agent-1](../ai/PROMPT_AGENT.md) | The brief alone. It asks for parts that break one rule each, and for legal parts that a careless rule would report |
| Time | 12 minutes, with about 10 rounds of compiling and running | 12 minutes |

Both sessions were told to read nothing of this repository. Claude Code still puts the instructions of this repository into the context of a subagent, as in M1b, and the first session said so. They hold no code of an agent.

## The agent for APB4

The session delivered the interface with 15 assertions, the classes of the agent, a self-test and a rule test. Both tests passed in our own run too. What was changed in the draft:

| Point in the draft | Change | Why |
| --- | --- | --- |
| A rule that PENABLE does not rise without PSEL | Removed | On a bus with more completers, PENABLE belongs to the transfer of another one |
| A transfer that is open at the end of the test gave a warning | It is an error | A warning does not fail a run |
| The interface counted its failures for the rule test | Removed | `tests/sims/run.py` compares the log with what each part announces, for all agents alike |
| The adapter of the register model passes the strobes of a single field | A setting is explained, and the test of the registers uses it | cmd_dma refuses a write with partial strobes. The session had pointed out what UVM does here |
| Names of classes and settings | Those of the other two agents | One form for all agents |

Then 22 faults were planted in the agent, one at a time. The tests of the draft found 15 and missed 7:

| Missed fault | Test added |
| --- | --- |
| An unknown PREADY, PSLVERR or PADDR is not reported, three faults | Each signal of the bus is X once, and both monitors have to report it |
| The adapter calls a transfer good that a reset ended, or whose data is X, two faults | A register read with a reset, and one with unknown data |
| A transfer that the requester drops is not reported | The test drives such a transfer itself |
| The switch that turns the checks off has no effect | A second interface that nobody drives, with the checks off |

With these tests all 22 are found, and three more like them.

The session also named four constructs that kirimasim refuses. Three were new, and are now [G7 to G9](tool-gaps.md).

## The traffic that breaks the rules

| | AXI4 | APB4 |
| --- | --- | --- |
| Parts that break a rule | 108 | 31 |
| Not reported by any assertion | 2 | 0 |
| Legal parts | 33 | 25 |
| Reported although legal | 0 | 0 |

The two that were missed are one rule, for writes and for reads: AxCACHE must not allow to allocate when it does not allow to modify. The session that wrote the interface had not thought of it. The rules `ap_aw_cache` and `ap_ar_cache` were added, and all 139 parts are reported now.

Eight parts are reported by more than one assertion. In each the second report follows from the first, such as an unknown RLAST that also is not the RLAST that was expected.

The session was not sure of five rules: four on X in data, and one on PENABLE at the end of a transfer. The interfaces check all five. Data that a design may copy from memory that was never written would need a setting. cmd_dma has no such case, as its memory answers with known data.

The parts are not in this repository. The rule tests `tb_axi4_rules.sv` and `tb_apb_rules.sv` break each assertion at least once, and run in CI.

## Faults in the other two agents

The session that wrote the agents for AXI4 and the interrupt planted 32 faults in them. The first version of its tests missed 8. The tests were extended until all 32 were found. The last run was made on the final files.

## What the trial says

- A draft whose own tests pass is not finished. Its tests missed a third of the faults, all in paths that a good bus never takes.
- The prompt did not ask that the self-test provokes each message of the agent. It does since version agent-2, which has not been tried.
- Two sessions that do not know each other found a missing rule in 12 minutes.
- The result holds for two protocols that are well known, one model of an assistant and one run.
