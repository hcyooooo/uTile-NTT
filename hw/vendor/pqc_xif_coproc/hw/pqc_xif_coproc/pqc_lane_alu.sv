module pqc_lane_alu #(
    parameter logic [15:0] Q = 16'd3329,
    parameter logic [15:0] QINV = 16'd62209
) (
    input  logic [31:0] packed_a_i,
    input  logic [31:0] packed_b_i,
    input  logic        mont_hi_lane_i,
    output logic [31:0] addq2_result_o,
    output logic [31:0] subq2_result_o,
    output logic [15:0] mont_lane_result_o
);

  logic [15:0] a_lane0, a_lane1;
  logic [15:0] b_lane0, b_lane1;
  logic [15:0] mont_coeff;
  logic [15:0] mont_zeta;

  function automatic logic [15:0] add_mod_q(input logic [15:0] lhs, input logic [15:0] rhs);
    logic [16:0] sum;
    begin
      sum = {1'b0, lhs} + {1'b0, rhs};
      add_mod_q = (sum >= {1'b0, Q}) ? (sum[15:0] - Q) : sum[15:0];
    end
  endfunction

  function automatic logic [15:0] sub_mod_q(input logic [15:0] lhs, input logic [15:0] rhs);
    logic [15:0] diff;
    begin
      diff = (lhs >= rhs) ? (lhs - rhs) : (lhs + Q - rhs);
      sub_mod_q = diff;
    end
  endfunction

  function automatic logic [15:0] mont_reduce_lane(input logic [15:0] coeff, input logic [15:0] zeta);
    int prod;
    shortint t16;
    shortint q_signed;
    int reduced;
    begin
      // Match the Kyber reference: truncate to int16_t before QINV multiply,
      // then arithmetic-shift the corrected product.
      q_signed = shortint'($signed(Q));
      prod = $signed({1'b0, coeff}) * $signed(zeta);
      t16 = shortint'($signed(prod[15:0]) * $signed({1'b0, QINV}));
      reduced = (prod - (t16 * q_signed)) >>> 16;
      if (reduced < 0) begin
        reduced = reduced + int'(q_signed);
      end
      if (reduced >= int'(q_signed)) begin
        reduced = reduced - int'(q_signed);
      end
      mont_reduce_lane = reduced[15:0];
    end
  endfunction

  assign a_lane0 = packed_a_i[15:0];
  assign a_lane1 = packed_a_i[31:16];
  assign b_lane0 = packed_b_i[15:0];
  assign b_lane1 = packed_b_i[31:16];
  assign mont_coeff = mont_hi_lane_i ? a_lane1 : a_lane0;
  assign mont_zeta = packed_b_i[15:0];

  assign addq2_result_o = {
      add_mod_q(a_lane1, b_lane1),
      add_mod_q(a_lane0, b_lane0)
  };

  assign subq2_result_o = {
      sub_mod_q(a_lane1, b_lane1),
      sub_mod_q(a_lane0, b_lane0)
  };

  assign mont_lane_result_o = mont_reduce_lane(mont_coeff, mont_zeta);

endmodule
