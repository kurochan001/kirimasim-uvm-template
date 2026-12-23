# Rules of the block assessment

[日本語](assessment-rules.ja.md) · This English text is the main version; where the two differ, this text holds.

`dv.py assess` gathers facts about each block and drafts candidates for its verification methods ([plan](../PLAN.md#51-block-assessment-decision-support), section 5.1). This page has the facts, the rules and the format of `assess.json`. With both formal checkers the script measures every fact of M6. Without them these facts have the state `not_run`, and the rule S1 alone gives a candidate. The option `--unr` adds the facts of M7, for the blocks that kirimasim-unr is asked about. Numbers in the example are invented.

![From the facts about a block to the method that people choose](../diagrams/assess_flow.svg)

The assessment decides nothing. People read the draft, choose, and write their reasons in the strategy sheet.

## Input

[blocks.toml](blocks.toml) lists the blocks. Its head explains the keys.

## Facts

Each fact has a state. Only `measured` has a value.

| State | Meaning |
| --- | --- |
| `measured` | A tool reported it. The value is a number, a text, a list, or true or false |
| `refused` | The tool does not accept the block. The reason of the tool is kept |
| `timeout` | The tool did not finish within the limit that the file states |
| `error` | The tool failed in another way, or its output could not be read |
| `not_reported` | No tool of the series reports this fact |
| `not_run` | The tool was missing, or the milestone that adds this fact has not come |

| Fact | Value | Source | From |
| --- | --- | --- | --- |
| `ports` | The name, the direction and the width of each port | `kirimasim inspect` | M2 |
| `parameters` | The name and the value of each parameter | `kirimasim inspect` | M2 |
| `instances` | The paths of the instances below the block | `kirimasim inspect` | M2 |
| `state_bits`, `memory_bits` | Bits of registers and of memories | The reports of both checkers, which have to agree ([trial](../notes/m2-formal.md#bits-of-state)). A small property is put into the block for this run, or around it. Not the SIR of kirimasim, which lists registers and other variables alike | M6 |
| `accepts.native`, `accepts.fork` | True when kirimasim-formal-native or kirimasim-formal takes the block | A run of the checker | M6 |
| `accepts.unr` | True when kirimasim-unr gives an answer to a missed point of the block, and false when it takes none of them. It is not measured where nothing was missed | `dv.py unr`, with `--unr` | M7 |
| `depth.native`, `depth.fork` | The greatest of the depths 4, 8, 16 and so on at which the checker has an answer for every assertion within the limit. Only for a formal target, and only with `--max-depth` | Runs of the checker | M6 |
| `missed_covers` | The labels of the covers of the block that no run reached. Only for a formal target | The merged coverage, through `dv.py unr --coverage` | M7 |
| `unr` | The number of points with each answer of kirimasim-unr | `dv.py unr`, with `--unr` | M7 |

## Rules

A rule looks at facts and names a candidate. It never names a method as unsuitable. When a fact that a rule needs is not `measured`, the rule gives no candidate and the fact is listed as open. For `accepts.*` a refusal is an answer too.

| Rule | Candidate | When | Reason |
| --- | --- | --- | --- |
| S1 | Simulation | Always | Every block runs in the simulation of the whole design. Only simulation covers data paths over long sequences and recovery from errors |
| P1 | Formal: properties | The block has a clock, and `accepts.native` and `accepts.fork` are true | Two independent checkers can compare their results |
| P2 | Formal: properties, with one checker | The block has a clock, and one of the two is true | The result has no second opinion. The strategy has to say so |
| A1 | Simulation assertions in place of formal properties | Both are `refused` | The same properties still run in simulation. The reasons of the refusals go into the limits of the method |
| E1 | Formal: equivalence | The block has `same_as`, both blocks have the same ports, and `state_bits` is 0 for both | Without state, one sample checks every input, so a bounded check of depth 2 is enough ([plan](../PLAN.md#82-equivalence-checks), section 8.2) |
| U1 | UNR | `accepts.unr` is true and `missed_covers` is not empty | kirimasim-unr can say whether a stimulus reaches them |

For a block with other blocks inside, the candidates P1 and P2 mean that a checker reads the block, and no more. `dv.py formal` takes it with its [sources joined](../guide/formal-tools.md#a-block-with-other-blocks-inside). The result is bounded and begins in reset, so the small parts are still targets of their own.

Two things are for people to judge, and the draft says so beside each candidate:

- Whether the depth of `depth.native` and `depth.fork` is enough. It depends on the property: a timer of 1000 cycles is not checked by a depth of 50. The draft shows the depth and the limit of time.
- Whether a number of state bits is small. The assessment states the number and draws no line, because the depth that a checker reaches says more than the size.

A candidate that people do not follow stays in the draft. The strategy sheet has the choice and its reason.

## Format of assess.json

The schema is `kirimasim-assess/1`. A later version that changes the meaning of a key gets a new number.

| Key | Content |
| --- | --- |
| `schema` | `kirimasim-assess/1` |
| `tools` | For each tool that ran: its version or its commit |
| `machine` | The system and the processor type, such as `Linux` and `x86_64`. Not the name of the machine |
| `limits` | `seconds` for each run of a checker, and `max_depth` |
| `blocks` | A list with one entry for each block |
| `blocks[].name`, `top`, `clock`, `reset`, `same_as` | From `blocks.toml`. A key that is not there is left out |
| `blocks[].sources` | The path and the SHA-256 of each source |
| `blocks[].facts` | For each fact of the table above: `state`, `value` when it is measured, `tool`, and `detail` with the reason of the tool |
| `blocks[].candidates` | `rule`, `method` and `facts`, the names of the facts that the rule looked at |
| `blocks[].open` | The facts that a rule needed and did not have |

An example of one block, invented and shortened:

```json
{
  "schema": "kirimasim-assess/1",
  "tools": {"kirimasim": "0.7.1", "kirimasim-formal-native": "1cecfc1441c5"},
  "machine": {"system": "Linux", "processor": "x86_64"},
  "limits": {"seconds": 60, "max_depth": 100},
  "blocks": [
    {
      "name": "cmd_dma_arb",
      "top": "cmd_dma_arb",
      "clock": "clk",
      "reset": "rst_n",
      "sources": [{"path": "rtl/cmd_dma_arb.sv", "sha256": "..."}],
      "facts": {
        "accepts.native": {"state": "measured", "value": true, "tool": "kirimasim-formal-native"},
        "accepts.fork": {"state": "refused", "tool": "kirimasim-formal", "detail": "the reason that the tool gave"},
        "state_bits": {"state": "not_reported"}
      },
      "candidates": [
        {"rule": "S1", "method": "simulation", "facts": []},
        {"rule": "P2", "method": "formal_property", "facts": ["accepts.native", "accepts.fork"]}
      ],
      "open": ["state_bits"]
    }
  ]
}
```

`assess.md` is written from the same data, as a table for people.
