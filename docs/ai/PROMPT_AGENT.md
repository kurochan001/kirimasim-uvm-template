# Prompt: draft a UVM agent

[日本語](PROMPT_AGENT.ja.md) · This English text is the main version; where the two differ, this text holds.

Prompt version: agent-2, 2026-12-20. Version agent-1 was tried ([record](../notes/m3-trials.md)). Version agent-2 adds that the self-test provokes each message, and that a rule may depend on a shared bus. It has not been tried.

With this prompt an AI assistant writes a [UVM](../GLOSSARY.md#uvm) [agent](../GLOSSARY.md#agent) for one bus, with a self-test that needs no design. The self-test shows that the agent works. It does not show that the agent reads the protocol correctly, because one session writes both. So somebody else checks the rules against the protocol.

## Before you start

- A specification of your organization is confidential, and the text of a protocol standard belongs to its publisher. Use only an assistant that your organization approves, and do not paste the text of a standard.
- Write the brief: the signals with their widths, the role of the agent, the settings that the tests need, what may be left out, and the commands that compile and run on your simulator.
- Open a new session. Give it the brief and one finished agent of your own as the model for the style, if you have one. Do not give it the design.
- For a bus that is close to a handshake with valid and ready, let the session start from the files of [`scripts/new_agent.py`](../manual/USER_MANUAL.md#start-an-agent-for-a-new-bus), and change them where they say `CHANGE`. No session has tried this yet.

## The prompt

```text
You write a UVM agent in SystemVerilog for the bus that the brief describes, and a self-test of the agent.
Use the brief and your knowledge of the protocol. Do not look for the design that the agent will test, and
do not copy code or text from a standard, a library or another project.

Write these files:
- <name>_if.sv: the interface, without UVM. It has one clocking block with inputs alone, which samples just
  before the clock edge, and the rules of the protocol as assertions. Each assertion has a label that
  starts with ap_, and an error message that starts with that label. One bit of the interface turns all of
  them off.
- <name>_agent_pkg.sv, which includes one file for each class: the configuration, the item, the driver,
  the sequencer, the monitor, the coverage, the agent and a few basic sequences.
- A self-test with a small model of the other side of the bus. The model keeps its own record of what
  happened, and the test compares it with what the monitor reports. Never compare the monitor with the
  driver alone: they can share an error. The test also provokes each error message of the agent, each
  signal that is X, and each setting that turns something off, and counts the messages.
- A rule test without UVM. It drives legal traffic, then breaks one rule at a time. Before each part it
  prints the name of the part and the labels that must fail. Every label has a part that breaks it, and
  legal traffic makes none fail.

Rules for the code:
- Nothing in the agent names a design or a register.
- The driver waits for the end of the reset. A reset in the middle of a transfer ends the transfer, returns
  the signals to idle, and marks the item. Neither the driver nor the sequence hangs.
- The monitor looks for X and Z before it puts a value into a two-state variable, and reports an unknown
  value where the protocol needs a known one.
- A wait for the other side has a limit from the configuration, and reports an error when it is reached.
- A failed randomize() stops the test.
- Variables with an initial value inside a procedure are declared automatic or static.
- Covergroups stand in the coverage component alone.

Compile and run both tests with the commands of the brief until they pass. Then plant five faults of your
own in the agent, one at a time, and say which test found each. Report: the rules that you are not sure of, the rules that
do not hold when the bus has more participants than the brief names,
what the agent leaves out, what you could not run, and every construct that the simulator refused.
```

## After the draft

1. Run both tests yourself, and read the rules one by one against the protocol.
2. Let a person or a session that has not seen the agent break the rules of the bus, and see that each break is reported.
3. Connect the agent to a design that you trust before you use it on a new one.
