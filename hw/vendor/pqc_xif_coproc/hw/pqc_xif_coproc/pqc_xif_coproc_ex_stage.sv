module pqc_xif_coproc_ex_stage #(
  parameter int unsigned XLEN = 32,
  parameter type         tag_t = logic
) (
  input  logic clk_i,
  input  logic rst_ni,

  input  logic [XLEN-1:0]                   operand_a_i,
  input  logic [XLEN-1:0]                   operand_b_i,
  input  pqc_xif_coproc_pkg::copro_op_e operator_i,
  input  tag_t                              tag_i,

  input  logic in_valid_i,
  output logic in_ready_o,
  output logic out_valid_o,
  input  logic out_ready_i,

  output tag_t             tag_o,
  output logic [XLEN-1:0]  result_o
);

  typedef enum logic [2:0] {
    S_IDLE,
    S_EXEC_SINGLE,
    S_EXEC_MONT_L0,
    S_EXEC_MONT_L1,
    S_OUTPUT
  } state_e;

  state_e state_q, state_d;
  logic [XLEN-1:0] operand_a_q, operand_a_d;
  logic [XLEN-1:0] operand_b_q, operand_b_d;
  pqc_xif_coproc_pkg::copro_op_e operator_q, operator_d;
  tag_t tag_q, tag_d;
  logic [XLEN-1:0] result_q, result_d;
  logic mont_hi_lane_q, mont_hi_lane_d;

  logic [31:0] addq2_result;
  logic [31:0] subq2_result;
  logic [15:0] mont_lane_result;
  logic input_hs;
  logic output_hs;

  pqc_lane_alu lane_alu_i (
      .packed_a_i(operand_a_q),
      .packed_b_i(operand_b_q),
      .mont_hi_lane_i(mont_hi_lane_q),
      .addq2_result_o(addq2_result),
      .subq2_result_o(subq2_result),
      .mont_lane_result_o(mont_lane_result)
  );

  assign input_hs = in_valid_i & in_ready_o;
  assign output_hs = out_valid_o & out_ready_i;

  assign in_ready_o = (state_q == S_IDLE);
  assign out_valid_o = (state_q == S_OUTPUT);
  assign tag_o = tag_q;
  assign result_o = result_q;

  always_comb begin
    state_d = state_q;
    operand_a_d = operand_a_q;
    operand_b_d = operand_b_q;
    operator_d = operator_q;
    tag_d = tag_q;
    result_d = result_q;
    mont_hi_lane_d = mont_hi_lane_q;

    if (input_hs) begin
      operand_a_d = operand_a_i;
      operand_b_d = operand_b_i;
      operator_d = operator_i;
      tag_d = tag_i;
      result_d = '0;
      mont_hi_lane_d = 1'b0;

      unique case (operator_i)
        pqc_xif_coproc_pkg::ADDQ2,
        pqc_xif_coproc_pkg::SUBQ2: state_d = S_EXEC_SINGLE;
        pqc_xif_coproc_pkg::MONT2: state_d = S_EXEC_MONT_L0;
        default: state_d = S_OUTPUT;
      endcase
    end else begin
      unique case (state_q)
        S_IDLE: begin
          state_d = S_IDLE;
        end
        S_EXEC_SINGLE: begin
          unique case (operator_q)
            pqc_xif_coproc_pkg::ADDQ2: result_d = addq2_result;
            pqc_xif_coproc_pkg::SUBQ2: result_d = subq2_result;
            default: result_d = '0;
          endcase
          state_d = S_OUTPUT;
        end
        S_EXEC_MONT_L0: begin
          result_d[15:0] = mont_lane_result;
          mont_hi_lane_d = 1'b1;
          state_d = S_EXEC_MONT_L1;
        end
        S_EXEC_MONT_L1: begin
          result_d[31:16] = mont_lane_result;
          mont_hi_lane_d = 1'b0;
          state_d = S_OUTPUT;
        end
        S_OUTPUT: begin
          if (output_hs) begin
            operand_a_d = '0;
            operand_b_d = '0;
            operator_d = pqc_xif_coproc_pkg::NONE;
            tag_d = '0;
            result_d = '0;
            mont_hi_lane_d = 1'b0;
            state_d = S_IDLE;
          end
        end
        default: begin
          operand_a_d = '0;
          operand_b_d = '0;
          operator_d = pqc_xif_coproc_pkg::NONE;
          tag_d = '0;
          result_d = '0;
          mont_hi_lane_d = 1'b0;
          state_d = S_IDLE;
        end
      endcase
    end
  end

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      state_q <= S_IDLE;
      operand_a_q <= '0;
      operand_b_q <= '0;
      operator_q <= pqc_xif_coproc_pkg::NONE;
      tag_q <= '0;
      result_q <= '0;
      mont_hi_lane_q <= 1'b0;
    end else begin
      state_q <= state_d;
      operand_a_q <= operand_a_d;
      operand_b_q <= operand_b_d;
      operator_q <= operator_d;
      tag_q <= tag_d;
      result_q <= result_d;
      mont_hi_lane_q <= mont_hi_lane_d;
    end
  end

endmodule
