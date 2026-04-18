module pqc_xif_coproc_decoder (
  input  logic [31:0]                      instr_i,
  output pqc_xif_coproc_pkg::decoder_t decoder_o
);

  always_comb begin
    decoder_o.copro_op = pqc_xif_coproc_pkg::NONE;
    decoder_o.use_copro = 1'b1;

    unique casez (instr_i)
      pqc_xif_coproc_instr_pkg::PQ_ADDQ2: begin
        decoder_o.copro_op = pqc_xif_coproc_pkg::ADDQ2;
      end
      pqc_xif_coproc_instr_pkg::PQ_SUBQ2: begin
        decoder_o.copro_op = pqc_xif_coproc_pkg::SUBQ2;
      end
      pqc_xif_coproc_instr_pkg::PQ_MONT2: begin
        decoder_o.copro_op = pqc_xif_coproc_pkg::MONT2;
      end
      default: begin
        decoder_o.use_copro = 1'b0;
      end
    endcase
  end

endmodule
