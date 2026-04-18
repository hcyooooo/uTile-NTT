module pqc_xif_coproc_predecoder
  import pqc_xif_coproc_predecoder_pkg::NUM_INSTR;
  import pqc_xif_coproc_predecoder_pkg::OFFLOAD_INSTR;
(
  input  pqc_xif_coproc_pkg::prd_req_t prd_req_i,
  output pqc_xif_coproc_pkg::prd_rsp_t prd_rsp_o
);

  pqc_xif_coproc_pkg::prd_rsp_t [NUM_INSTR-1:0] instr_rsp;
  logic [NUM_INSTR-1:0] instr_sel;

  for (genvar i = 0; i < NUM_INSTR; i++) begin : gen_predecoder_selector
    assign instr_sel[i] = ((OFFLOAD_INSTR[i].instr_mask & prd_req_i.instr)
                           == OFFLOAD_INSTR[i].instr);
  end

  for (genvar i = 0; i < NUM_INSTR; i++) begin : gen_predecoder_mux
    assign instr_rsp[i].accept = instr_sel[i] ? OFFLOAD_INSTR[i].prd_rsp.accept : 1'b0;
    assign instr_rsp[i].writeback = instr_sel[i] ? OFFLOAD_INSTR[i].prd_rsp.writeback : 1'b0;
    assign instr_rsp[i].loadstore = instr_sel[i] ? OFFLOAD_INSTR[i].prd_rsp.loadstore : 1'b0;
    assign instr_rsp[i].use_gprs = instr_sel[i] ? OFFLOAD_INSTR[i].prd_rsp.use_gprs : '0;
  end

  always_comb begin
    prd_rsp_o.accept = 1'b0;
    prd_rsp_o.writeback = 1'b0;
    prd_rsp_o.loadstore = 1'b0;
    prd_rsp_o.use_gprs = '0;
    for (int unsigned i = 0; i < NUM_INSTR; i++) begin
      prd_rsp_o.accept |= instr_rsp[i].accept;
      prd_rsp_o.writeback |= instr_rsp[i].writeback;
      prd_rsp_o.loadstore |= instr_rsp[i].loadstore;
      prd_rsp_o.use_gprs |= instr_rsp[i].use_gprs;
    end
  end

endmodule
