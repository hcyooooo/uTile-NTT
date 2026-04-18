module pqc_xif_coproc_controller (
  input logic clk_i,
  input logic rst_ni,

  input  logic                               xif_issue_valid_i,
  output logic                               xif_issue_ready_o,
  input  logic                               accept_i,
  input  logic [pqc_xif_coproc_pkg::X_NUM_RS-1:0] prd_rsp_use_gprs_i,
  input  logic [pqc_xif_coproc_pkg::X_NUM_RS-1:0] xif_issue_req_rs_valid_i,
  input  pqc_xif_coproc_pkg::offloaded_data_t issue_data_i,

  if_xif.coproc_commit xif_commit_if,

  output logic                                 req_valid_o,
  output pqc_xif_coproc_pkg::offloaded_data_t req_data_o,

  input  logic use_copro_i,
  output logic ex_in_valid_o,
  input  logic ex_in_ready_i,
  input  logic ex_out_valid_i,
  output logic ex_out_ready_o,

  output logic result_valid_o,
  input  logic result_ready_i,
  output logic result_capture_o,
  output logic result_clear_o
);

  typedef enum logic [1:0] {
    S_IDLE,
    S_WAIT_COMMIT,
    S_EXEC,
    S_RESULT
  } state_e;

  state_e state_q, state_d;
  pqc_xif_coproc_pkg::offloaded_data_t req_data_q, req_data_d;
  logic committed_q, committed_d;

  logic issue_rs_ready;
  logic issue_hs_accept;
  logic commit_match;
  logic commit_kill;
  logic commit_go;
  logic launch_valid;
  logic launch_hs;

  assign issue_rs_ready = ((prd_rsp_use_gprs_i[0] & xif_issue_req_rs_valid_i[0]) | !prd_rsp_use_gprs_i[0])
                        & ((prd_rsp_use_gprs_i[1] & xif_issue_req_rs_valid_i[1]) | !prd_rsp_use_gprs_i[1]);
  assign xif_issue_ready_o = (state_q == S_IDLE) & issue_rs_ready;
  assign issue_hs_accept = xif_issue_valid_i & xif_issue_ready_o & accept_i;

  assign commit_match = xif_commit_if.commit_valid & (xif_commit_if.commit.id == req_data_q.id);
  assign commit_kill = commit_match & xif_commit_if.commit.commit_kill;
  assign commit_go = commit_match & ~xif_commit_if.commit.commit_kill;

  assign launch_valid = (state_q == S_WAIT_COMMIT) & (committed_q | commit_go) & use_copro_i;
  assign ex_in_valid_o = launch_valid;
  assign launch_hs = ex_in_valid_o & ex_in_ready_i;

  assign ex_out_ready_o = (state_q == S_EXEC);
  assign result_capture_o = ex_out_valid_i & ex_out_ready_o;
  assign result_valid_o = (state_q == S_RESULT);
  assign result_clear_o = result_valid_o & result_ready_i;

  assign req_valid_o = (state_q != S_IDLE);
  assign req_data_o = req_data_q;

  always_comb begin
    state_d = state_q;
    req_data_d = req_data_q;
    committed_d = committed_q;

    unique case (state_q)
      S_IDLE: begin
        if (issue_hs_accept) begin
          req_data_d = issue_data_i;
          committed_d = 1'b0;
          state_d = S_WAIT_COMMIT;
        end
      end
      S_WAIT_COMMIT: begin
        if (commit_kill) begin
          req_data_d = '0;
          committed_d = 1'b0;
          state_d = S_IDLE;
        end else begin
          if (commit_go) begin
            committed_d = 1'b1;
          end
          if (launch_hs) begin
            committed_d = 1'b0;
            state_d = S_EXEC;
          end
        end
      end
      S_EXEC: begin
        if (result_capture_o) begin
          state_d = S_RESULT;
        end
      end
      S_RESULT: begin
        if (result_clear_o) begin
          req_data_d = '0;
          committed_d = 1'b0;
          state_d = S_IDLE;
        end
      end
      default: begin
        req_data_d = '0;
        committed_d = 1'b0;
        state_d = S_IDLE;
      end
    endcase
  end

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      state_q <= S_IDLE;
      req_data_q <= '0;
      committed_q <= 1'b0;
    end else begin
      state_q <= state_d;
      req_data_q <= req_data_d;
      committed_q <= committed_d;
    end
  end

endmodule
