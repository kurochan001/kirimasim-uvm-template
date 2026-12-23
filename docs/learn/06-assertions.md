# Chapter 6: assertions

[日本語](06-assertions.ja.md) · This English text is the main version; where the two differ, this text holds.

Checked with: kirimasim 0.7.1, UVM 2020.3.2.
After this chapter you can write an assertion with its cover, and attach it to the design without changing the design.

## Rules that hold in every cycle

The scoreboard looks at a command when it is complete. Some rules are about single cycles: "VALID stays 1 until READY", "PREADY is always 1". They are written as [assertions](../GLOSSARY.md#sva). The simulator checks them at each clock edge, in every test, and nobody has to call them.

```systemverilog
ap_ar_fixed: assert property (@(posedge clk) disable iff (!rst_n) m_axi_arvalid |-> m_axi_arsize == 3'd3)
  else $error("ap_ar_fixed: ARSIZE is not 3");
```

| Part | Meaning |
| --- | --- |
| `ap_ar_fixed` | The label. Reports, the item table and the mutants use it |
| `@(posedge clk)` | When it is looked at. The values are those just before the edge |
| `disable iff (!rst_n)` | Not during a reset |
| `a \|-> b` | Whenever `a` holds, `b` holds in the same cycle. `\|=>` means the next cycle |

The two arrows differ by one cycle, and this cycle is the most common mistake. The figure has both on the same signals:

![The two forms of the implication, on the same signals](../diagrams/implication.svg)

At an edge the assertion sees the value that the signal had just before it. At edge 2 both signals are 1, so `a |-> b` holds. `a |=> b` looks at edge 3, where `b` is 0 again, and fails. At edges 5 and 6 it is the other way round. A simulation with kirimasim 0.7.1 gave these four results.

When `a` never holds, the assertion passes without having checked anything. So each assertion needs a [cover](../GLOSSARY.md#cover-property) beside it. It counts how often the case happened.

## Where they stand

| Place | For |
| --- | --- |
| The interface of an agent | Rules of the bus, for every design |
| Inside a module of the RTL | Rules of this block, also for the formal tools |
| A checker in `tb/sva/`, attached with [bind](../GLOSSARY.md#bind) | Rules of the specification about this design, written by somebody who has not written the RTL |

`bind` puts an instance of the checker into the design while it is built. The files of the design stay as they are. With `.*`, each port of the checker is connected to the signal of the same name.

## Exercise

Section 6.4 of the specification says: when the write of a completion entry ends with an error, CQ_TAIL does not change. You write an assertion for this sentence. Use a copy of the repository, or undo the changes at the end.

1. Which signals tell that the write of a completion entry ends with an error? The AXI ID of an entry is 0, and `BRESP[1]` is 1 for SLVERR and DECERR.
2. Write a checker `tb/sva/my_tail_checker.sv` with the ports that you need, one assertion `ap_tail_stays`, and one cover `cp_refused`. Bind it to `cmd_dma_top`. The register is the signal `cq_tail`, with 8 bits.
3. Add the file to `files` in `tb/sim.toml`, before `tb/tb_top.sv`.
4. Run a test with write errors and one without. Keep the two sets of coverage separate.

   ```sh
   python3 scripts/dv.py sim --test t_err_entry --cov --out work/learn/t_err_entry
   python3 scripts/dv.py cov-report work/learn --out work/learn_coverage
   python3 scripts/dv.py sim --test t_smoke --cov --out work/learn_smoke/t_smoke
   python3 scripts/dv.py cov-report work/learn_smoke --out work/learn_smoke_coverage
   ```

   In each `summary.json`, look under `builds` → `cmd_dma` → `covers` for `tb_top.u_dut.u_my_tail_checker.cp_refused`.

5. Plant a bug and check `work/sim/t_err_entry-1/run.log` for `ap_tail_stays`.

   ```sh
   git apply mutants/cq_tail_after_error.patch
   python3 scripts/dv.py sim --test t_err_entry
   ```

6. Undo the bug with `git apply -R mutants/cq_tail_after_error.patch`. When you finish the exercise, also remove the checker you added and its entry in `tb/sim.toml`.

## A solution

```systemverilog
module my_tail_checker (
  input logic       clk, rst_n, m_axi_bvalid, m_axi_bready, m_axi_bid,
  input logic [1:0] m_axi_bresp,
  input logic [7:0] cq_tail
);
  logic refused;   // the write of a completion entry ends with an error
  assign refused = m_axi_bvalid && m_axi_bready && m_axi_bid == 1'b0 && m_axi_bresp[1];

  ap_tail_stays: assert property (@(posedge clk) disable iff (!rst_n) refused |=> $stable(cq_tail))
    else $error("ap_tail_stays: CQ_TAIL moved after an error");
  cp_refused: cover property (@(posedge clk) disable iff (!rst_n) refused);
endmodule

bind cmd_dma_top my_tail_checker u_my_tail_checker (.*);
```

With seed 1, both tests pass before the patch. Only one exercises the rule.

| Test | `cp_refused` | What the checker saw |
| --- | ---: | --- |
| `t_err_entry` | 6 | CQ_TAIL stayed unchanged after all six write errors |
| `t_smoke` | 0 | No write error triggered the check |

With the patch, `ap_tail_stays` fails six times in `t_err_entry`. Its first failure is at 10535 ns. The RTL assertion `ap_tail_kept` fails at the same time. It has no message of its own, so the log says `rtl/cmd_dma_cq.sv`, a line number and `Assertion failed`. The checkers in `tb/sva/cmd_dma_state_checker.sv` report the wrong tail again in every cycle that follows, more than 1000 times. Count only the lines that name `ap_tail_stays` to check your own assertion. The test reports its first `UVM_ERROR` at 10645 ns, 110 ns later, when it reads CQ_TAIL.

## Questions

1. Why is `cp_refused` worth as much as the assertion?
2. `t_err_entry` finds the bug without your assertion too: it reads CQ_TAIL. What does the assertion add?
3. Why does the checker look at the ports and not at the signal `fail` inside `cmd_dma_cq`?
4. Somebody writes `refused |-> $stable(cq_tail)`. The good design passes. Does the assertion find the bug?

## Answers

1. Without it nobody knows whether the case has happened. In `t_smoke` the assertion passes 0 times out of 0.
2. It looks in each test and in each cycle, and it fails in the cycle of the fault. The test reads the register some time later, and only where somebody has thought of it.
3. `fail` is the opinion of the design. If the design computes it wrongly, the assertion shares the mistake. The ports are what the specification speaks about.
4. No. `|->` looks at the cycle of the response, and compares with the cycle before. The tail moves one cycle later. An assertion that passes has to be tried with a bug once.
