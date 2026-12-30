// Simple UVM test: send 100 random bytes into pcs_tx, check they come out of pcs_rx.
`timescale 1ns/1ns
`include "uvm_macros.svh"
import uvm_pkg::*;

// the wires between the testbench and the design
interface pcs_if(input logic clk);
  logic rst_n, tx_valid, tx_ready, rx_valid, rx_k, locked, line;
  logic [7:0] tx_data, rx_data;
endinterface

// 1. ITEM: one thing to send
class byte_item extends uvm_sequence_item;
  rand bit [7:0] data;
  `uvm_object_utils(byte_item)
  function new(string name = "byte_item"); super.new(name); endfunction
endclass

// 2. SEQUENCE: makes 100 random items
class byte_seq extends uvm_sequence #(byte_item);
  `uvm_object_utils(byte_seq)
  function new(string name = "byte_seq"); super.new(name); endfunction
  task body();
    repeat (100) begin
      req = byte_item::type_id::create("req");
      start_item(req);
      if (!req.randomize()) `uvm_error("SEQ", "randomize failed")
      finish_item(req);
    end
  endtask
endclass

// 3. DRIVER: puts each item on the pins
class driver extends uvm_driver #(byte_item);
  `uvm_component_utils(driver)
  virtual pcs_if vif;
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
  task run_phase(uvm_phase phase);
    wait (vif.locked === 1'b1);                  // receiver must lock first
    forever begin
      seq_item_port.get_next_item(req);
      do @(negedge vif.clk); while (!vif.tx_ready);
      vif.tx_data = req.data;
      vif.tx_valid = 1;
      @(negedge vif.clk);
      vif.tx_valid = 0;
      seq_item_port.item_done();
    end
  endtask
endclass

// 4. MONITOR: watches the pins, never drives them
class monitor extends uvm_monitor;
  `uvm_component_utils(monitor)
  virtual pcs_if vif;
  uvm_analysis_port #(bit [7:0]) sent_port, got_port;
  function new(string name, uvm_component parent);
    super.new(name, parent);
    sent_port = new("sent_port", this);
    got_port = new("got_port", this);
  endfunction
  task run_phase(uvm_phase phase);
    forever begin
      @(posedge vif.clk);
      if (vif.tx_valid && vif.tx_ready) sent_port.write(vif.tx_data);
      if (vif.rx_valid && !vif.rx_k)    got_port.write(vif.rx_data);
    end
  endtask
endclass

// 5. SCOREBOARD: compares what went in with what came out
`uvm_analysis_imp_decl(_sent)
`uvm_analysis_imp_decl(_got)
class scoreboard extends uvm_scoreboard;
  `uvm_component_utils(scoreboard)
  uvm_analysis_imp_sent #(bit [7:0], scoreboard) sent_in;
  uvm_analysis_imp_got  #(bit [7:0], scoreboard) got_in;
  bit [7:0] expected[$];
  int matched;
  function new(string name, uvm_component parent);
    super.new(name, parent);
    sent_in = new("sent_in", this);
    got_in = new("got_in", this);
  endfunction
  function void write_sent(bit [7:0] d);
    expected.push_back(d);
  endfunction
  function void write_got(bit [7:0] d);
    bit [7:0] e;
    if (expected.size() == 0) begin `uvm_error("SB", "got a byte nobody sent") return; end
    e = expected.pop_front();
    if (d == e) matched++;
    else `uvm_error("SB", $sformatf("expected %h, got %h", e, d))
  endfunction
  function void check_phase(uvm_phase phase);
    if (matched != 100) `uvm_error("SB", $sformatf("only %0d of 100 matched", matched))
    else `uvm_info("SB", "PASS: 100 of 100 bytes matched", UVM_LOW)
  endfunction
endclass

// 6. ENV: builds the parts and connects them
class env extends uvm_env;
  `uvm_component_utils(env)
  uvm_sequencer #(byte_item) sqr;
  driver drv;
  monitor mon;
  scoreboard sb;
  virtual pcs_if vif;
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
  function void build_phase(uvm_phase phase);
    sqr = uvm_sequencer #(byte_item)::type_id::create("sqr", this);
    drv = driver::type_id::create("drv", this);
    mon = monitor::type_id::create("mon", this);
    sb  = scoreboard::type_id::create("sb", this);
  endfunction
  function void connect_phase(uvm_phase phase);
    if (!uvm_config_db #(virtual pcs_if)::get(this, "", "vif", vif))
      `uvm_fatal("ENV", "no interface")
    drv.vif = vif;
    mon.vif = vif;
    drv.seq_item_port.connect(sqr.seq_item_export);
    mon.sent_port.connect(sb.sent_in);
    mon.got_port.connect(sb.got_in);
  endfunction
endclass

// 7. TEST: starts the sequence
class basic_test extends uvm_test;
  `uvm_component_utils(basic_test)
  env e;
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
  function void build_phase(uvm_phase phase);
    e = env::type_id::create("e", this);
  endfunction
  task run_phase(uvm_phase phase);
    byte_seq seq = byte_seq::type_id::create("seq");
    phase.raise_objection(this);                 // "don't stop yet"
    seq.start(e.sqr);
    #1000;                                       // let the last bytes arrive
    phase.drop_objection(this);                  // "done"
  endtask
endclass

// TOP: clock, design, and start UVM
module tb_top;
  logic clk = 0;
  always #5 clk = ~clk;
  pcs_if vif(clk);

  pcs_tx tx(.ser_clk(clk), .rst_n(vif.rst_n), .tx_data(vif.tx_data), .tx_k(1'b0),
            .tx_valid(vif.tx_valid), .tx_ready(vif.tx_ready), .serial_out(vif.line));
  pcs_rx rx(.ser_clk(clk), .rst_n(vif.rst_n), .serial_in(vif.line), .rx_data(vif.rx_data),
            .rx_k(vif.rx_k), .rx_valid(vif.rx_valid), .locked(vif.locked),
            .code_err(), .disp_err());

  initial begin
    vif.tx_valid = 0; vif.tx_data = 0; vif.rst_n = 0;
    #20 vif.rst_n = 1;
  end
  initial begin
    uvm_config_db #(virtual pcs_if)::set(null, "*", "vif", vif);
    run_test("basic_test");
  end
  initial begin #100000; `uvm_fatal("TB", "timeout") end
endmodule
