// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The tests of cmd_dma. +UVM_TESTNAME names one. tb/sim.toml lists them for the scripts.
package cmd_dma_test_pkg;
  import uvm_pkg::*;
  import tb_util_pkg::*;
  import axi4_mem_agent_pkg::*;
  import cmd_dma_env_pkg::*;
  import cmd_dma_seq_pkg::*;
  `include "uvm_macros.svh"

  // Builds the environment and runs one virtual sequence. A test names it in choose(), and may change the
  // settings there. It must not change which components are built.
  virtual class cmd_dma_base_test extends uvm_test;
    cmd_dma_env_cfg   cfg;
    cmd_dma_env       env;
    cmd_dma_base_vseq vseq;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    pure virtual function void choose();

    virtual function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      cfg = cmd_dma_env_cfg::type_id::create("cfg");
      if (!uvm_config_db#(virtual clk_rst_if)::get(this, "", "clk_rst", cfg.clk_rst) || !uvm_config_db#(virtual apb_if)::get(this, "", "apb", cfg.apb.vif) ||
          !uvm_config_db#(virtual axi4_if)::get(this, "", "axi", cfg.axi.vif) || !uvm_config_db#(virtual irq_if)::get(this, "", "irq", cfg.irq.vif))
        `uvm_fatal("CFG", "tb_top did not give every interface")
      cfg.num_sq = NUM_SQ;
      uvm_config_db#(cmd_dma_env_cfg)::set(this, "env", "cfg", cfg);
      env = cmd_dma_env::type_id::create("env", this);
      choose();
    endfunction

    virtual task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      cfg.clk_rst.reset(4);
      vseq.start(env.vsequencer);
      cfg.clk_rst.wait_cycles(20);      // anything that the engine still does shows here
      vseq.read_statistics();
      phase.drop_objection(this);
    endtask
  endclass

  // A test that runs one sequence with the settings of the environment as they are
  `define CMD_DMA_TEST(NAME, VSEQ) \
  class NAME extends cmd_dma_base_test; \
    `uvm_component_utils(NAME) \
    function new(string name, uvm_component parent); super.new(name, parent); endfunction \
    virtual function void choose(); vseq = VSEQ::type_id::create("vseq"); endfunction \
  endclass

  `CMD_DMA_TEST(t_smoke, cmd_dma_smoke_vseq)
  `CMD_DMA_TEST(t_commands, cmd_dma_commands_vseq)
  `CMD_DMA_TEST(t_copy_rand, cmd_dma_lengths_vseq)
  `CMD_DMA_TEST(t_bad_cmd, cmd_dma_limits_vseq)
  `CMD_DMA_TEST(t_4k_boundary, cmd_dma_split_vseq)
  `CMD_DMA_TEST(t_strobe, cmd_dma_strobe_vseq)
  `CMD_DMA_TEST(t_crc_check, cmd_dma_crc_vseq)
  `CMD_DMA_TEST(t_sq_wrap, cmd_dma_sq_wrap_vseq)
  `CMD_DMA_TEST(t_sq_wrap_4sq, cmd_dma_sq_wrap_vseq)  // the same with NUM_SQ 4, see tb/sim.toml
  `CMD_DMA_TEST(t_multi_sq, cmd_dma_entry_vseq)
  `CMD_DMA_TEST(t_cq_wrap, cmd_dma_cq_wrap_vseq)
  `CMD_DMA_TEST(t_cq_full, cmd_dma_cq_full_vseq)
  `CMD_DMA_TEST(t_backpressure, cmd_dma_backpressure_vseq)
  `CMD_DMA_TEST(t_reg_reset, cmd_dma_reg_reset_vseq)
  `CMD_DMA_TEST(t_reg_access, cmd_dma_reg_access_vseq)
  `CMD_DMA_TEST(t_reg_refused, cmd_dma_reg_refused_vseq)
  `CMD_DMA_TEST(t_reset, cmd_dma_reset_vseq)
  `CMD_DMA_TEST(t_enable, cmd_dma_enable_vseq)
  `CMD_DMA_TEST(t_disable, cmd_dma_disable_vseq)
  `CMD_DMA_TEST(t_arb_rr, cmd_dma_arb_rr_vseq)
  `CMD_DMA_TEST(t_arb_wrr, cmd_dma_arb_wrr_vseq)
  `CMD_DMA_TEST(t_irq_sources, cmd_dma_irq_sources_vseq)
  `CMD_DMA_TEST(t_irq_coalesce, cmd_dma_irq_count_vseq)
  `CMD_DMA_TEST(t_irq_timeout, cmd_dma_irq_timer_vseq)
  `CMD_DMA_TEST(t_stats, cmd_dma_stats_vseq)
  `CMD_DMA_TEST(t_err_read, cmd_dma_read_error_vseq)
  `CMD_DMA_TEST(t_err_write, cmd_dma_write_error_vseq)
  `CMD_DMA_TEST(t_err_fetch, cmd_dma_fetch_error_vseq)
  `CMD_DMA_TEST(t_err_entry, cmd_dma_entry_error_vseq)
  `CMD_DMA_TEST(t_axi_error, cmd_dma_log_vseq)
  `CMD_DMA_TEST(t_perf_nop, cmd_dma_perf_nop_vseq)
  `CMD_DMA_TEST(t_perf_copy, cmd_dma_perf_copy_vseq)
  `CMD_DMA_TEST(t_perf_stream, cmd_dma_perf_stream_vseq)
  `CMD_DMA_TEST(t_stat_cycles, cmd_dma_stat_cycles_vseq)
  `CMD_DMA_TEST(t_stat_wrap, cmd_dma_stat_wrap_vseq)
  `CMD_DMA_TEST(t_reset_hit, cmd_dma_reset_hit_vseq)
  `CMD_DMA_TEST(t_reg_limits, cmd_dma_reg_limits_vseq)
  `CMD_DMA_TEST(t_axi_resp, cmd_dma_resp_vseq)
  `CMD_DMA_TEST(t_irq_mix, cmd_dma_irq_mix_vseq)
  `CMD_DMA_TEST(t_arb_sets, cmd_dma_arb_sets_vseq)
  `CMD_DMA_TEST(t_split_fast, cmd_dma_split_fast_vseq)
  `CMD_DMA_TEST(t_reserved, cmd_dma_reserved_vseq)
  `CMD_DMA_TEST(t_refused_actions, cmd_dma_refused_actions_vseq)
  `CMD_DMA_TEST(t_reset_work, cmd_dma_reset_work_vseq)
  `CMD_DMA_TEST(t_enable_pending, cmd_dma_enable_pending_vseq)
  `CMD_DMA_TEST(t_enable_keeps, cmd_dma_enable_keeps_vseq)
  `CMD_DMA_TEST(t_axi_ids, cmd_dma_ids_vseq)
  `CMD_DMA_TEST(t_sq_full, cmd_dma_sq_full_vseq)
  `CMD_DMA_TEST(t_sq_reuse, cmd_dma_sq_reuse_vseq)
  `CMD_DMA_TEST(t_fetch_form, cmd_dma_fetch_form_vseq)
  `CMD_DMA_TEST(t_queues, cmd_dma_queues_vseq)
  `CMD_DMA_TEST(t_arb_turns, cmd_dma_arb_turns_vseq)
  `CMD_DMA_TEST(t_turn_ends, cmd_dma_turn_ends_vseq)
  `CMD_DMA_TEST(t_byte_order, cmd_dma_byte_order_vseq)
  `CMD_DMA_TEST(t_unused_fields, cmd_dma_unused_vseq)
  `CMD_DMA_TEST(t_cid, cmd_dma_cid_vseq)
  `CMD_DMA_TEST(t_fill, cmd_dma_fill_vseq)
  `CMD_DMA_TEST(t_check_order, cmd_dma_check_order_vseq)
  `CMD_DMA_TEST(t_order, cmd_dma_order_vseq)
  `CMD_DMA_TEST(t_chain, cmd_dma_chain_vseq)
  `CMD_DMA_TEST(t_overlap, cmd_dma_overlap_vseq)
  `CMD_DMA_TEST(t_crc_rand, cmd_dma_crc_rand_vseq)
  `CMD_DMA_TEST(t_irq_stopped, cmd_dma_irq_stopped_vseq)
  `CMD_DMA_TEST(t_err_recover, cmd_dma_err_recover_vseq)
  `CMD_DMA_TEST(t_err_restart, cmd_dma_err_restart_vseq)

  // The same with a memory whose answers the sequence can hold back
  `define CMD_DMA_GATE_TEST(NAME, VSEQ) \
  class NAME extends cmd_dma_base_test; \
    `uvm_component_utils(NAME) \
    function new(string name, uvm_component parent); super.new(name, parent); endfunction \
    virtual function void choose(); \
      axi4_mem_responder::type_id::set_type_override(cmd_dma_gate_responder::get_type()); \
      vseq = VSEQ::type_id::create("vseq"); \
    endfunction \
  endclass

  `CMD_DMA_GATE_TEST(t_w1c_race, cmd_dma_w1c_vseq)
  `CMD_DMA_GATE_TEST(t_read_order, cmd_dma_read_order_vseq)
  `CMD_DMA_GATE_TEST(t_enable_busy, cmd_dma_enable_busy_vseq)
  `CMD_DMA_GATE_TEST(t_err_both, cmd_dma_two_errors_vseq)
  `CMD_DMA_GATE_TEST(t_log_clear, cmd_dma_log_clear_vseq)
  `CMD_DMA_GATE_TEST(t_timer_enable, cmd_dma_timer_enable_vseq)
  `CMD_DMA_GATE_TEST(t_stat_clear, cmd_dma_stat_clear_vseq)
  `CMD_DMA_GATE_TEST(t_irq_race, cmd_dma_irq_race_vseq)
  `CMD_DMA_GATE_TEST(t_log_race, cmd_dma_log_race_vseq)
  `CMD_DMA_GATE_TEST(t_err_late, cmd_dma_err_late_vseq)
  `CMD_DMA_GATE_TEST(t_err_halt, cmd_dma_err_halt_vseq)
  `CMD_DMA_GATE_TEST(t_apb_timing, cmd_dma_apb_timing_vseq)
  `CMD_DMA_GATE_TEST(t_whole_write, cmd_dma_whole_write_vseq)
  `CMD_DMA_GATE_TEST(t_sq_off, cmd_dma_sq_off_vseq)
  `CMD_DMA_GATE_TEST(t_arb_race, cmd_dma_arb_race_vseq)
  `CMD_DMA_GATE_TEST(t_cq_delay, cmd_dma_cq_delay_vseq)
  `CMD_DMA_GATE_TEST(t_cq_edge, cmd_dma_cq_edge_vseq)
  `CMD_DMA_GATE_TEST(t_w_first, cmd_dma_w_first_vseq)
  `CMD_DMA_GATE_TEST(t_err_open, cmd_dma_err_open_vseq)
  `CMD_DMA_GATE_TEST(t_err_enable, cmd_dma_err_enable_vseq)
  `CMD_DMA_GATE_TEST(t_err_held, cmd_dma_err_held_vseq)
  `CMD_DMA_GATE_TEST(t_log_full, cmd_dma_log_full_vseq)
  `CMD_DMA_GATE_TEST(t_log_keep, cmd_dma_log_keep_vseq)
  `CMD_DMA_GATE_TEST(t_fetch_waits, cmd_dma_fetch_waits_vseq)
  `CMD_DMA_GATE_TEST(t_err_burst, cmd_dma_err_burst_vseq)
  `CMD_DMA_GATE_TEST(t_irq_set, cmd_dma_irq_set_vseq)
endpackage
