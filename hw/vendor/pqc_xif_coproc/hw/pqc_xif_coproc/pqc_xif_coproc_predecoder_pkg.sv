package pqc_xif_coproc_predecoder_pkg;

  typedef struct packed {
    logic [31:0]                 instr;
    logic [31:0]                 instr_mask;
    pqc_xif_coproc_pkg::prd_rsp_t prd_rsp;
  } offload_instr_t;

  localparam int unsigned NUM_INSTR = 3;

  localparam offload_instr_t OFFLOAD_INSTR[NUM_INSTR] = '{
      '{
          instr: 32'b0000000_00000_00000_000_00000_0101011,
          instr_mask: 32'b1111111_00000_00000_111_00000_1111111,
          prd_rsp: '{accept: 1'b1, loadstore: 1'b0, writeback: 1'b1, use_gprs: 2'b11}
      },
      '{
          instr: 32'b0000001_00000_00000_000_00000_0101011,
          instr_mask: 32'b1111111_00000_00000_111_00000_1111111,
          prd_rsp: '{accept: 1'b1, loadstore: 1'b0, writeback: 1'b1, use_gprs: 2'b11}
      },
      '{
          instr: 32'b0000010_00000_00000_000_00000_0101011,
          instr_mask: 32'b1111111_00000_00000_111_00000_1111111,
          prd_rsp: '{accept: 1'b1, loadstore: 1'b0, writeback: 1'b1, use_gprs: 2'b11}
      }
  };

endpackage
