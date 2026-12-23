# Verification for beginners

[日本語](README.ja.md) · This English text is the main version; where the two differ, this text holds.

A course for people who are new to verification, taught on the environment of this repository. You should be able to read a little Verilog or SystemVerilog. You need no knowledge of [UVM](../GLOSSARY.md#uvm).

Start by [running the template from a fresh clone](00-run-template.md). Chapters 1 onward take about an hour each with the exercise and end with questions and answers. See the [user manual](../manual/USER_MANUAL.md#set-up) for additional tools.

| Chapter | Subject | State |
| --- | --- | --- |
| [0](00-run-template.md) | Run UVM, [constrained random tests](00-run-template.md#9-constrained-random-verification) and [formal checks](00-run-template.md#7-formal-verification) from a fresh clone, then [use UNR to add a test case](00-run-template.md#8-use-unr-to-cover-a-missed-condition) and [find which property a missed case breaks](00-run-template.md#10-find-which-property-a-missed-case-breaks) | Written |
| [1](01-verification.md) | What verification is | Written |
| [2](02-first-test.md) | Running the first test and reading its log | Written |
| [3](03-uvm-blocks.md) | The building blocks of UVM | Written |
| [4](04-register-model.md) | The register model | Written |
| [5](05-scoreboard.md) | The scoreboard and the reference model | Written |
| [6](06-assertions.md) | Assertions | Written |
| [7](07-random.md) | Random stimulus and seeds | Written |
| [8](08-coverage.md) | Coverage | Written |
| [9](09-performance.md) | Measuring performance | Written |
| [10](10-formal.md) | Formal checks | Written |
| [11](11-unr.md) | Missed coverage and UNR | Written |
| [12](12-regression.md) | Regression, reports, progress and sign-off | Written |

![The chapters of the course](../diagrams/course_map.svg)

What you do in each chapter, and what you need for it:

| Chapter | You will | Tools for the exercise |
| --- | --- | --- |
| 0 | Run one COPY with the supplied testbench and check its completion | Git, curl, tar, Python 3.12 or later and a C++17 compiler |
| 1 | Turn one section of a specification into checks, and compare them with a reviewed table | Programs that open `.docx` and `.xlsx` |
| 2 | Run a test, read its log, and make it fail | kirimasim, UVM, a C++ compiler |
| 3 | Follow one register access from the sequence to the wires and back | kirimasim, UVM |
| 4 | Predict three values of a register, and see where the model is behind the design | kirimasim, UVM |
| 5 | Find a planted bug from its first error message | kirimasim, UVM, a C++ compiler, and a [viewer for FST](../FAQ.md#with-what-do-i-open-wavesfst) |
| 6 | Write an assertion and its cover, and attach them without changing the design | kirimasim and [its sources](00-run-template.md#5-read-a-coverage-report-optional), UVM, a C++ compiler |
| 7 | Change a constraint, and measure what the tests lose | The same as for chapter 6 |
| 8 | Add a coverpoint, and close the hole that it shows | The same as for chapter 6 |
| 9 | Explain a throughput that misses its limit | The same as for chapter 6, kirimasim-regress, and a viewer for FST |
| 10 | Read a counterexample, and see what an invariant that says too little does | kirimasim and both formal checkers |
| 11 | Decide whether a missed cover can be reached, and see what a wrong assumption does to the answer | The same as for chapters 6 and 10, kirimasim-unr and the checkers of certificates |
| 12 | Run a regression, find a bug that only a new seed shows, and add the result to the plan | The same as for chapter 6, kirimasim-regress and openpyxl |

The chapters build on each other in this order. Chapters 1, 3 and 10 need no knowledge of cmd_dma. For the others, read [cmd_dma at a glance](../dut/overview.md) first. The [glossary](../GLOSSARY.md#words-that-are-easily-mixed-up) has a table of words that are easily mixed up.

The commands of every chapter need the settings of chapter 0. In a new terminal, run the block of [Resume in a new terminal](00-run-template.md#resume-in-a-new-terminal) first. Without it a command says that kirimasim is not found.

Some exercises change the sources or plant a bug. Undo the change at the end, or do them in a copy of the repository. A copy has no UVM library, so tell it where the first one is. Run this at the top of your clone, and choose another name for each copy:

```sh
export UVM_HOME="$PWD/third_party/uvm/2020.3.2"
git clone --local . ../practice
cd ../practice
```
