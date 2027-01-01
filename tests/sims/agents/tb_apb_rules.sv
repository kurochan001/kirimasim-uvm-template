// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Test of the assertions of apb_if, without UVM: legal traffic, then one broken rule at a time.
// "PART <name>: <labels>" says which labels must be reported until the next PART line.
module tb;

  logic clk = 1'b0;
  logic rst_n;
  always #5 clk = ~clk;

  apb_if bus (.clk, .rst_n);

  // One clock cycle with these values. pready is the completer's, the rest the requester's.
  task cycle(logic psel, logic penable, logic pready = 1'bx);
    bus.psel    <= psel;
    bus.penable <= penable;
    bus.pready  <= pready;
    @(posedge clk);
  endtask

  task control(logic pwrite, logic [31:0] paddr, logic [31:0] pwdata, logic [3:0] pstrb, logic [2:0] pprot = 3'b000);
    bus.pwrite <= pwrite;
    bus.paddr  <= paddr;
    bus.pwdata <= pwdata;
    bus.pstrb  <= pstrb;
    bus.pprot  <= pprot;
  endtask

  task response(logic [31:0] prdata, logic pslverr);
    bus.prdata  <= prdata;
    bus.pslverr <= pslverr;
  endtask

  // The defaults of a part: a legal write, and a legal response.
  task defaults();
    control(1'b1, 32'h10, 32'h1234_5678, 4'hf);
    response(32'h0, 1'b0);
  endtask

  task start_part(string name, string labels = "");
    defaults();
    $display("PART %s: %s", name, labels);
  endtask

  // Two idle cycles, so that the last assertion has ended before the next PART line
  task end_part();
    cycle(1'b0, 1'b0);
    cycle(1'b0, 1'b0);
    @(negedge clk);
    @(posedge clk);
  endtask

  task legal_parts();
    start_part("write and read without wait states");
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b1); cycle(1'b0, 1'b0);
    control(1'b0, 32'h10, 'x, 4'h0); response(32'h55, 1'b0);
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b1);
    end_part();

    start_part("wait states, with a response that is unknown until the completion");
    control(1'b0, 32'h14, 'x, 4'h0, 3'b101); response('x, 'x);
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b0);
    response(32'haa, 1'b0);
    cycle(1'b1, 1'b1, 1'b1);
    end_part();

    start_part("transfers without an idle cycle");
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b1);
    control(1'b1, 32'h18, 32'h1, 4'h3);
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b1);
    control(1'b0, 32'h1c, 32'h0, 4'h0);
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b1);
    end_part();

    start_part("a read that ends with an error and has unknown data");
    control(1'b0, 32'hffff_fffc, 32'h0, 4'h0); response('x, 1'b1);
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b1);
    end_part();

    start_part("a write with an unknown byte in a lane without its strobe");
    control(1'b1, 32'h10, 32'hxx34_5678, 4'h7);
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b1);
    end_part();

    start_part("high impedance in an inactive write lane during a wait");
    control(1'b1, 32'h10, 32'h1234_56zz, 4'he);
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b1);
    end_part();

    start_part("zero strobes in a write with no valid bytes");
    control(1'b1, 32'h10, 'x, 4'h0);
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b1);
    end_part();

    start_part("high impedance ready outside access");
    cycle(1'b1, 1'b0, 1'bz); cycle(1'b1, 1'b1, 1'b1);
    end_part();

    start_part("unknown control signals between transfers");
    control('x, 'x, 'x, 'x, 'x); response('x, 'x);
    cycle(1'b0, 1'b0); cycle(1'b0, 1'b0);
    end_part();

    start_part("a reset of one cycle in a wait state");
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b0);
    rst_n <= 1'b0; cycle(1'b1, 1'b1, 1'b0);
    rst_n <= 1'b1; cycle(1'b0, 1'b0); cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b1);
    end_part();

    start_part("a long reset in the setup phase");
    rst_n <= 1'b0; cycle(1'b1, 1'b0); repeat (3) cycle(1'b0, 1'b0);
    rst_n <= 1'b1; cycle(1'b0, 1'b0);
    end_part();
  endtask

  task known_parts();
    start_part("unknown psel", "ap_psel_known");
    cycle(1'bx, 1'b0);
    end_part();

    for (int i = 0; i < 5; i++) begin
      start_part($sformatf("unknown control signal %0d", i), "ap_control_known");
      case (i)
        0: bus.paddr  <= 32'hx;
        1: bus.pwrite <= 1'bx;
        2: bus.pstrb  <= 4'bx111;
        3: bus.pprot  <= 3'b0z0;
        default: ;   // penable, below
      endcase
      cycle(1'b1, i == 4 ? 1'bx : 1'b0); cycle(1'b1, 1'b1, 1'b1);
      end_part();
    end

    start_part("unknown byte in a lane with its strobe", "ap_pwdata_known");
    control(1'b1, 32'h10, 32'h12xx_5678, 4'h4);
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b1);
    end_part();

    start_part("unknown pready", "ap_pready_known");
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'bx); cycle(1'b1, 1'b1, 1'b1);
    end_part();

    start_part("high impedance ready during access", "ap_pready_known");
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'bz); cycle(1'b1, 1'b1, 1'b1);
    end_part();

    start_part("high impedance in an active write lane during a wait", "ap_pwdata_known");
    control(1'b1, 32'h10, 32'h1234_56zz, 4'h1);
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b1);
    end_part();

    start_part("unknown pslverr", "ap_pslverr_known");
    response(32'h0, 1'bx);
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b1);
    end_part();

    start_part("unknown prdata", "ap_prdata_known");
    control(1'b0, 32'h10, 32'h0, 4'h0); response(32'h0000_00z0, 1'b0);
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b1);
    end_part();
  endtask

  task phase_parts();
    start_part("no setup phase", "ap_setup_first");
    cycle(1'b1, 1'b1, 1'b1);
    end_part();

    start_part("setup phase of two cycles", "ap_setup_one_cycle");
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b1);
    end_part();

    start_part("setup phase without an access phase", "ap_setup_one_cycle");
    cycle(1'b1, 1'b0);
    end_part();

    start_part("psel falls in a wait state", "ap_access_hold");
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b0);
    end_part();

    start_part("penable falls in a wait state", "ap_access_hold");
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b0); cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b1);
    end_part();

    start_part("penable stays high after the completion", "ap_access_ends");
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b1); cycle(1'b1, 1'b1, 1'b1);
    end_part();

    start_part("penable without psel, for another completer");
    cycle(1'b0, 1'b0); cycle(1'b0, 1'b1);
    end_part();
  endtask

  task stable_parts();
    for (int i = 0; i < 4; i++) begin
      start_part($sformatf("changed control signal %0d", i), "ap_control_stable");
      bus.pstrb <= 4'h0;   // so that the change of pwrite gives a legal read
      cycle(1'b1, 1'b0);
      case (i)
        0: bus.paddr  <= 32'h14;
        1: bus.pwrite <= 1'b0;
        2: bus.pstrb  <= 4'h1;
        3: bus.pprot  <= 3'b010;
      endcase
      cycle(1'b1, 1'b1, 1'b1);
      end_part();
    end

    start_part("paddr changes between two wait states", "ap_control_stable");
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b0);
    bus.paddr <= 32'h14;
    cycle(1'b1, 1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b1);
    end_part();

    start_part("changed pwdata", "ap_pwdata_stable");
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b0);
    bus.pwdata <= 32'h0;
    cycle(1'b1, 1'b1, 1'b1);
    end_part();
  endtask

  task other_parts();
    start_part("strobes in a read", "ap_read_strobes");
    control(1'b0, 32'h10, 32'h0, 4'h1);
    cycle(1'b1, 1'b0); cycle(1'b1, 1'b1, 1'b1);
    end_part();

    start_part("psel in reset", "ap_reset_idle");
    rst_n <= 1'b0; cycle(1'b0, 1'b0); cycle(1'b1, 1'b0); cycle(1'b0, 1'b0);
    rst_n <= 1'b1; cycle(1'b0, 1'b0);
    end_part();

    start_part("broken rules with checks_on at 0");
    bus.checks_on = 1'b0;
    control(1'b0, 'x, 'x, 4'h1); response('x, 'x);
    cycle(1'b1, 1'b1, 1'b1); cycle(1'b1, 1'b0); cycle(1'b1, 1'b0); cycle(1'bx, 1'b1);
    rst_n <= 1'b0; repeat (3) cycle(1'b1, 1'b1);
    rst_n <= 1'b1; repeat (3) cycle(1'b0, 1'b0);
    bus.checks_on = 1'b1;
    end_part();
  endtask

  initial begin
    start_part("first reset");   // everything is unknown before it
    rst_n <= 1'b0; repeat (3) cycle(1'b0, 1'b0);
    rst_n <= 1'b1; cycle(1'b0, 1'b0);
    end_part();

    legal_parts();
    known_parts();
    phase_parts();
    stable_parts();
    other_parts();

    $finish;
  end

endmodule
