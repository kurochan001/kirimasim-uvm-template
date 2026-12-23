# The formal checkers

[日本語](formal-tools.ja.md) · This English text is the main version; where the two differ, this text holds.

How to build the two formal checkers, run them on the blocks, and read what they say. For the idea behind a property check, see the [plan](../PLAN.md#8-formal-verification), section 8. Words such as [bounded check](../GLOSSARY.md) are in the glossary.

## What you need

Two checkers of the kirimasim series look at the same file. They share no code for the search, so an error in one of them shows as a difference.

| Checker | Solver | Built with |
| --- | --- | --- |
| kirimasim-formal-native | Z3 | CMake 3.28 or later, Ninja, a C++23 compiler |
| kirimasim-formal | CaDiCaL | Rust 1.100.0, a C++ compiler, Make, Tcl 8.6 |

The commits are in [tools.lock.json](../../tools.lock.json), and the licences in the [record of M2](../notes/m2-formal.md#what-kirimasim-formal-needs). Neither checker is needed to run a simulation. Without them the check `formal` says that it was not run.

## Build them

First install the tools of the table. Both commands need the rights of an administrator or Homebrew:

| System | Packages |
| --- | --- |
| Ubuntu 24.04 | `sudo apt-get install cmake ninja-build g++ make tcl8.6-dev` |
| macOS | `brew install cmake ninja tcl-tk@8`, and the command line tools of Xcode for the compiler |

Rust comes from [rustup](https://rustup.rs/). The clone of kirimasim-formal names its version of Rust, and rustup fetches that version at the first call of `cargo`. On a machine of GitHub the first build took about five minutes for kirimasim-formal-native and three for kirimasim-formal.

Build both outside this repository, beside the other clones of the series. `KIRIMA_TOOLS` names the directory that holds them.

```sh
git clone https://github.com/kurochan001/kirimasim-formal-native.git
git -C kirimasim-formal-native checkout 1cecfc1441c5ddbf17314d57e6d51d0dad388bf1
git clone https://github.com/kurochan001/kirimasim-formal.git
git -C kirimasim-formal checkout 5cca4536bf33f9ae9902353e4c453a467b581f0f
git clone https://github.com/arminbiere/cadical.git
git -C cadical checkout c60730422e758ef1cebe7aeddf2dda31c996bf04
export KIRIMA_TOOLS="$PWD"
```

kirimasim-formal-native takes Z3 from its Python package. The first `cmake` fetches the parser slang from the network:

```sh
python3 -m venv z3
z3/bin/python -m pip install --only-binary :all: z3-solver==5.3.3.0
Z3_ROOT="$(z3/bin/python -c 'import pathlib, z3; print(pathlib.Path(z3.__file__).parent)')"
cmake -S kirimasim-formal-native -B kirimasim-formal-native/build -G Ninja -DCMAKE_BUILD_TYPE=Release -DZ3_ROOT="$Z3_ROOT"
cmake --build kirimasim-formal-native/build --target kirimasim-formal-native
```

The executable looks for the library of Z3 in this directory `z3`, so do not move it.

Tcl 8.6 comes from the package `tcl8.6-dev` on Ubuntu. On macOS use the Homebrew formula `tcl-tk@8`. Run the following command only on macOS, before invoking `cargo`.

```sh
export INFORMAL_TCL_LIB_DIR="$(brew --prefix tcl-tk@8)/lib"
```

On both systems, build CaDiCaL first and then kirimasim-formal.

```sh
export INFORMAL_CADICAL_DIR="$PWD/cadical"
(cd cadical && ./configure -fPIC && make)
(cd kirimasim-formal && cargo build --locked --release -p informal-cli)
```

To see that both work, run one small target from the top of this repository:

```sh
python3 scripts/dv.py formal --block cmd_dma_irq --out work/formal_first
```

These steps were run on macOS arm64. The workflow `.github/workflows/formal.yml` has the same steps for ubuntu-24.04. They pass there, in its first [run](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50617728489).

## Run the checks

Return to the root of this repository. [Step 7 of the tutorial](../learn/00-run-template.md#7-formal-verification) walks through checking the interrupt block and replaying a counterexample. [Step 10](../learn/00-run-template.md#10-find-which-property-a-missed-case-breaks) opens one in Surfer.

```sh
python3 scripts/dv.py formal --out work/formal
python3 scripts/dv.py formal --block cmd_dma_irq --out work/formal_irq
```

![What dv.py formal does with a target](../diagrams/formal_run.svg)

One line for each target says how many assertions hold and how many covers are reached, and below it stands everything that keeps the target from passing:

```text
pass  cmd_dma_irq        2 samples  8 of 8 assertions hold, 5 of 5 covers are reached  (kirimasim-formal-native 0.4 s, kirimasim-formal 0.3 s)
```

| It says | It means |
| --- | --- |
| `violated at sample 3` | A counterexample. The first sample is 0. The line also says whether the replay in kirimasim breaks the same assertion at the same sample |
| `unreached within 16 samples` | No path reaches the cover. The depth is too small, or the assumptions are too strict |
| `no answer within the limit of time` | Nothing is known. It is never counted as a pass |
| `the checkers contradict each other` | One of the two is wrong. Record the case. It does not pass |
| `the answer of one checker alone` | A note. The other one had no answer in time, or refuses the block |

The limits are 20 seconds for one question and 240 seconds for one target on one checker. `--seconds` and `--total` change them. An answer depends on the time that a checker gets, so run nothing else beside it. After a missing answer, run the target again alone before you change anything.

`tools/local_ci.py --only formal` runs all targets and then every mutant that names a formal property. `dv.py regress --formal` runs the items of the item table that rest on a formal property.

## Add a target

1. Write the properties into the module itself, below its logic. Simulation and both checkers then read the same file. Section 8.1 of the plan lists what the checkers accept.
2. Give the block the key `formal` in [blocks.toml](../strategy/blocks.toml): the number of samples.
3. Run it. Then plant a bug, and see that a property breaks ([mutants](../manual/REFERENCE.md#head-of-a-mutant)).

Two ways lead to a result that is worth something.

![Two ways to begin: from a reset, or from any sound state](../diagrams/formal_start.svg)

| | From a reset | From any sound state |
| --- | --- | --- |
| The first sample | In reset | In reset, or in any state that fits `sound` |
| What you write beside the properties | One assumption | The invariant `sound`, which often takes longer than the properties |
| The result holds | For the number of samples after the reset | After any number of cycles |
| Samples | As many as the case needs, such as 16 | 2. The covers may need more |
| Good for | Blocks whose cases come soon after the reset, and blocks with others inside | Timers, counters, and rules about a long wait |

Begin with the first way. Take the second one when a case that matters lies beyond the samples that the checkers reach.

### From a reset

The first sample is in reset, and the checker follows every path from there:

```systemverilog
logic started_q = 1'b0;
always_ff @(posedge clk) started_q <= 1'b1;
am_reset: assume property (@(posedge clk) !started_q |-> !rst_n);
```

The result says nothing beyond the number of samples. With 16 samples, a limit of 45 choices or a queue of 256 entries is out of sight.

### From any sound state

Describe in one signal what is true of the state at all times. Then let the checker start in any state that fits the description:

```systemverilog
am_first: assume property (@(posedge clk) !started_q |-> !rst_n || sound);
ap_sound: assert property (@(posedge clk) rst_n && started_q |-> sound);
```

`ap_sound` shows two things at once: a reset gives a sound state, and one cycle leads from each sound state to another. So the design never leaves the sound states, and a property that holds in all of them holds after any number of cycles. Two samples are enough, and a greater depth only costs time.

- If `sound` says too much, `ap_sound` fails. An assumption that is too strong does not stay hidden.
- If `sound` says too little, a property fails from a state that the design never reaches. Read the counterexample, and add to `sound` what is wrong with its first state.

  ![How much sound says, and what the check shows](../diagrams/sound_strength.svg)

- A cover may begin in a sound state that no reset leads to, and a simulation cannot begin there. A cover has to show that something can be reached, so let it count only after a reset. The register `from_reset_q` does this in the three blocks below:

  ```systemverilog
  logic from_reset_q = 1'b0;
  always_ff @(posedge clk) if (!rst_n) from_reset_q <= 1'b1;
  cp_both: cover property (@(posedge clk) rst_n && from_reset_q && by_time && cpl);
  ```

- Give every register of such a block a reset. One without a reset is X in a simulation until something is written to it, and kirimasim-unr then cannot replay the way to a cover.
- A cover that needs more samples than the assertions gets them with the key `formal_covers`. The covers of `cmd_dma_arb` and `cmd_dma_irq` need three: one for the reset, and one or two more.

`cmd_dma_arb`, `cmd_dma_burst` and `cmd_dma_irq` are written in this way.

## A block with other blocks inside

The checkers take one file. When a block in [blocks.toml](../strategy/blocks.toml) has several sources, `dv.py formal` joins them in their order into `<out>/<target>/made/design.sv`. The RTL stays as it is, and the joined file is not committed.

A small block assumes something about its inputs. This is its [contract](../GLOSSARY.md#contract). In a check of the block alone the contract has to be taken as given. Inside a parent it would be taken as given too, and a parent that breaks it would look right.

![The contract of a block, alone, inside its parent, and in a wrapper](../diagrams/contract.svg)

So the properties of the inner blocks change in the joined file:

| In a module below the top | In the joined file |
| --- | --- |
| An assumption on an input | An assertion, and a cover `case_<label>` for the case that it speaks of |
| An assumption on the first sample, which begins with `!started_q \|->` | Stays |
| A cover | Left out. The target of the block itself answers it |
| An assertion, when the module is a target itself and has the same parameters there | Left out |
| Every other assertion | Stays |

[tests/formal/](../../tests/formal/pair.sv) has a small example: `pair` holds two instances of `slot`, which has room for one word.

```sh
python3 scripts/dv.py formal --blocks tests/formal/blocks.toml --block pair --out work/formal_pair
```

```text
pass  pair               8 samples  9 of 9 assertions hold, 9 of 9 covers are reached  (kirimasim-formal-native 0.0 s, kirimasim-formal 0.2 s)
      note: contracts of inner blocks checked as assertions: 8
      note: assumed of the outside: am_cancel, am_word
      note: left to targets of their own: slot
```

The notes say what the result rests on. `pair` moves a word on only when the second slot has room. Without this condition the contract of the second slot breaks, and the table names the place in the source:

```text
      u_second.am_push breaks at sample 3: rising edge 4 of the clock, at 35 ns.
      Values are hexadecimal, read just before the edge.
      tests/formal/slot.sv:27: am_push: assume property (@(posedge clk) rst_n && push |-> !full || pop);
      This is a contract of slot: the block around u_second has to keep it.
```

`python3 tests/formal/run.py --out <directory>` plants this bug and five others, and sees that each is found.

In the example, [cmd_dma_wr](../../rtl/cmd_dma_wr.sv) and [cmd_dma_rd](../../rtl/cmd_dma_rd.sv) are such targets. Each has a burst splitter and two FIFOs inside, and the second one the step of the CRC too (records of [F2](../notes/formal-files-proposal.md#step-f2-cmd_dma_wr) and [F4](../notes/formal-files-proposal.md#step-f4-cmd_dma_rd)).

### Make a block with others inside a target

1. Begin with the inner blocks. Each of them needs `am_reset` or `am_first` as above, and its contract as `am_` properties with labels.
2. Give the parent the key `formal`. The number of samples has to reach the case of every contract, from the reset on.
3. Write what the outside does as `am_` properties in the parent, as for any other block.
4. Run it, and look at each contract that breaks:

| The reason | What to do |
| --- | --- |
| The parent connects or controls the block wrongly | Correct the design |
| The outside does something in the counterexample that it never does | Write this rule as an assumption in the parent, or into the wrapper below. The simulation then checks it too |
| Only the outside can keep the contract, and a rule for it would need too much, such as what software may write | Name it in `formal_assumed`, with the reason beside it. It stays an assumption, and every report lists it |

The instances of one module share its text. So a contract in `formal_assumed` has to be named for every instance of the module, or the command refuses it.

### A model of the outside

A memory that answers in order is a short model, but the memory of the simulation does not answer in order. Such a simplification does not belong in the RTL, where the simulation would break it. Put it into a [wrapper](../GLOSSARY.md#wrapper): a module with the block, the model, and properties on the ports of the block. Name its file in `formal_wrapper`. The module has the name of the file, and the clock and the reset have the names that they have in the block.

[pair_env.sv](../../tests/formal/pair_env.sv) is an example. The assumptions of the block itself are contracts in this target, so a model that breaks one of them shows. Say in the head of the file what the model leaves out. The path in `formal_assumed` begins below the block, not below the wrapper.

In the example, [cmd_dma_top_env.sv](../../tb/formal/cmd_dma_top_env.sv) stands around the whole design, with a bus master and a memory ([record](../notes/formal-files-proposal.md#step-f3-cmd_dma_top)). kirimasim takes no variable index inside a property, so the model gives such a value a name first. Without this no counterexample can be replayed ([tool gap G4](../notes/tool-gaps.md#g4-a-variable-index-inside-a-concurrent-assertion)).

A wrapper is easier to write when each of its parts allows too much at first. The counterexamples then show which rule is missing:

| Part | Begin with | Add a rule when |
| --- | --- | --- |
| Bus master | Any access in any cycle, as long as the protocol of the bus holds | A counterexample does something that the specification forbids to software |
| Memory | Any wait, any response, any data. It only counts what it owes | The design gets an answer that it has not asked for |
| Properties of the ports | What the design promises to the outside | A planted bug breaks none of them |

### What a run says here

| It says | It means |
| --- | --- |
| `the case of a contract does not occur within 8 samples` | The contract holds because nobody asked for it. The depth is too small, or the assumptions are too strict. An input that is tied to a constant gives this too, and there is no way around it yet |
| `an assumption of an inner block that hides what breaks it` | A checker used an assumption that the joined file should not have, for example one that a macro writes. Write it out |
| `the case of these assertions of inner blocks does not occur` | A note. The parent never brings the inner block into this case |
| `contracts that stay assumptions, as blocks.toml says` | A note. Nothing here shows them |

The replay drives the inputs alone when the counterexample begins in reset, and the reset sets the registers, as in every simulation. In the table the names have their path, and `others` has the block of the property and the one around it. The waveform has everything.

The result is bounded: it says nothing beyond its number of samples after the reset. `dv.py unr` leaves these blocks out.

## Compare two modules

An `[[equivalence]]` in `blocks.toml` names two modules with the same ports, and the script that writes them. The checkers see both on the same inputs, with one assertion for each output. The pair may have no state, so that one sample shows every case.

Wide networks of XOR are hard for the solvers. The two forms of the CRC complete at 8 and at 16 bits of data, and not at 64. `cmd_dma_crc_bytes` goes around this: both sides are built from XOR alone, so two sides that agree on each single bit agree on every input. The inputs of this pair are the number of the one bit that is 1, and the number of bytes. A unit test sees that there is nothing but XOR.

## Read a counterexample

The directory of `--out` has one directory for each target. `replay_<label>` in it holds the test that repeats the counterexample in kirimasim, with its log and the waveform `replay.vcd`. The replay sets the registers to the first state of the counterexample. Words of a memory cannot be set, so they are X until the design writes them.

When the replay confirms a counterexample, `dv.py formal` shows which inputs break which property, and at which sample. This is the output for a copy with the bug `irq_early`, without the lines above the table:

```text
      ap_not_early breaks at sample 0: rising edge 1 of the clock, at 5 ns.
      Values are hexadecimal, read just before the edge.
      design.sv:70: ap_not_early: assert property (@(posedge clk) rst_n && settled_q && timeout == timeout_q && set && !by_count |-> age_q == {1'b0, timeout});

      sample        0
      ns            5
      property
        rst_n       1
        settled_q   1
        timeout    80
        timeout_q  80
        set         1
        by_count    0
        age_q      7f
      others
        count_q     5
        pending_q   4
        timer_q     2

      ap_not_early: work/bug/cmd_dma_irq/replay_ap_not_early/counterexample.txt
        surfer -c work/bug/cmd_dma_irq/replay_ap_not_early/view.sucl work/bug/cmd_dma_irq/replay_ap_not_early/replay.vcd
```

Each column is one sample, the state just before a rising edge of the clock. The rows stand in three groups:

| Group | Signals |
| --- | --- |
| `property` | Those that the text of the property names, in its order. Names inside a function or a named property are not followed |
| `inputs` | The other inputs |
| `others` | The registers. When kirimasim-formal alone gives the counterexample, also wires and outputs |

A signal outside the property that keeps one value in every sample is not in the table. With one sample alone, those that are 0 are left out. The end of `counterexample.txt` lists them. When several properties break, the output has the table of the shortest counterexample. For the others it names the files.

The last line opens the waveform in [Surfer](https://surfer-project.org/), an open-source viewer that you install yourself. `view.sucl` adds the signals of the table and puts the cursor 1 ns before the edge at which the property breaks. It was tried with Surfer 0.7.0. No command here starts Surfer, and any other viewer can open `replay.vcd`. `scripts/mutate.py --formal` writes the same files for each bug, in `<out>/<bug>/out/<target>/`.
