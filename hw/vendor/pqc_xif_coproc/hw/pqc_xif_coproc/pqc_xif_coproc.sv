module pqc_xif_coproc #(
  parameter int unsigned XLEN = 32,
  parameter int unsigned INPUT_BUFFER_DEPTH = 1,
  parameter bit          FORWARDING = 1
) (
  input logic clk_i,
  input logic rst_ni,

  if_xif.coproc_compressed xif_compressed_if,
  if_xif.coproc_issue      xif_issue_if,
  if_xif.coproc_commit     xif_commit_if,
  if_xif.coproc_mem        xif_mem_if,
  if_xif.coproc_mem_result xif_mem_result_if,
  if_xif.coproc_result     xif_result_if
);

  pqc_xif_coproc_pkg::prd_req_t prd_req;
  pqc_xif_coproc_pkg::prd_rsp_t prd_rsp;
  pqc_xif_coproc_pkg::offloaded_data_t issue_data;
  pqc_xif_coproc_pkg::offloaded_data_t req_data;
  pqc_xif_coproc_pkg::decoder_t decoded_data;
  pqc_xif_coproc_pkg::copro_tag_t ex_tag_in;
  pqc_xif_coproc_pkg::copro_tag_t ex_tag_out;
  pqc_xif_coproc_pkg::x_result_t result_q;

  logic req_valid;
  logic ex_in_valid;
  logic ex_in_ready;
  logic ex_out_valid;
  logic ex_out_ready;
  logic result_capture;
  logic result_clear;
  logic result_valid;
  logic [XLEN-1:0] data_result;
  logic unused_inputs;

  assign xif_compressed_if.compressed_ready = xif_compressed_if.compressed_valid;
  assign xif_compressed_if.compressed_resp.instr = '0;
  assign xif_compressed_if.compressed_resp.accept = '0;

  assign prd_req.instr = xif_issue_if.issue_req.instr;

  assign xif_issue_if.issue_resp.accept = prd_rsp.accept;
  assign xif_issue_if.issue_resp.writeback = prd_rsp.writeback;
  assign xif_issue_if.issue_resp.dualwrite = '0;
  assign xif_issue_if.issue_resp.dualread = '0;
  assign xif_issue_if.issue_resp.loadstore = prd_rsp.loadstore;
  assign xif_issue_if.issue_resp.ecswrite = '0;
  assign xif_issue_if.issue_resp.exc = '0;

  assign issue_data.rs = xif_issue_if.issue_req.rs[pqc_xif_coproc_pkg::X_NUM_RS-1:0];
  assign issue_data.instr = xif_issue_if.issue_req.instr;
  assign issue_data.id = xif_issue_if.issue_req.id;
  assign issue_data.mode = xif_issue_if.issue_req.mode;

  pqc_xif_coproc_predecoder pqc_xif_coproc_predecoder_i (
    .prd_req_i(prd_req),
    .prd_rsp_o(prd_rsp)
  );

  pqc_xif_coproc_decoder pqc_xif_coproc_decoder_i (
    .instr_i(req_data.instr),
    .decoder_o(decoded_data)
  );

  pqc_xif_coproc_controller pqc_xif_coproc_controller_i (
    .clk_i(clk_i),
    .rst_ni(rst_ni),

    .xif_issue_valid_i(xif_issue_if.issue_valid),
    .xif_issue_ready_o(xif_issue_if.issue_ready),
    .accept_i(prd_rsp.accept),
    .prd_rsp_use_gprs_i(prd_rsp.use_gprs),
    .xif_issue_req_rs_valid_i(xif_issue_if.issue_req.rs_valid[pqc_xif_coproc_pkg::X_NUM_RS-1:0]),
    .issue_data_i(issue_data),

    .xif_commit_if(xif_commit_if),

    .req_valid_o(req_valid),
    .req_data_o(req_data),

    .use_copro_i(decoded_data.use_copro),
    .ex_in_valid_o(ex_in_valid),
    .ex_in_ready_i(ex_in_ready),
    .ex_out_valid_i(ex_out_valid),
    .ex_out_ready_o(ex_out_ready),

    .result_valid_o(result_valid),
    .result_ready_i(xif_result_if.result_ready),
    .result_capture_o(result_capture),
    .result_clear_o(result_clear)
  );

  assign ex_tag_in.id = req_data.id;
  assign ex_tag_in.rd = req_data.instr[11:7];

  pqc_xif_coproc_ex_stage #(
    .XLEN(XLEN),
    .tag_t(pqc_xif_coproc_pkg::copro_tag_t)
  ) pqc_xif_coproc_ex_stage_i (
    .clk_i(clk_i),
    .rst_ni(rst_ni),

    .operand_a_i(req_data.rs[0]),
    .operand_b_i(req_data.rs[1]),
    .operator_i(decoded_data.copro_op),
    .tag_i(ex_tag_in),

    .in_valid_i(ex_in_valid),
    .in_ready_o(ex_in_ready),
    .out_valid_o(ex_out_valid),
    .out_ready_i(ex_out_ready),

    .tag_o(ex_tag_out),
    .result_o(data_result)
  );

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      result_q <= '0;
    end else if (result_capture) begin
      result_q.id <= ex_tag_out.id;
      result_q.data <= data_result;
      result_q.rd <= ex_tag_out.rd;
      result_q.we <= 1'b1;
      result_q.ecsdata <= '0;
      result_q.ecswe <= '0;
      result_q.exc <= 1'b0;
      result_q.exccode <= '0;
      result_q.err <= 1'b0;
      result_q.dbg <= 1'b0;
    end else if (result_clear) begin
      result_q <= '0;
    end
  end

  assign xif_mem_if.mem_valid = 1'b0;
  assign xif_mem_if.mem_req = '0;

  assign xif_result_if.result_valid = result_valid;
  assign xif_result_if.result = result_q;

  assign unused_inputs = &{
      1'b0,
      req_valid,
      req_data.mode,
      xif_mem_if.mem_ready,
      xif_mem_if.mem_resp.exc,
      xif_mem_if.mem_resp.exccode,
      xif_mem_if.mem_resp.dbg,
      xif_mem_result_if.mem_result_valid,
      xif_mem_result_if.mem_result.id,
      xif_mem_result_if.mem_result.rdata,
      xif_mem_result_if.mem_result.err,
      xif_mem_result_if.mem_result.dbg,
      (INPUT_BUFFER_DEPTH != 0),
      FORWARDING
  };

endmodule
