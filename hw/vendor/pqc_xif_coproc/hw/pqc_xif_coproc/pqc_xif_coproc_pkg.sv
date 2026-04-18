package pqc_xif_coproc_pkg;

  localparam int X_NUM_RS = 2;
  localparam int X_ID_WIDTH = 4;
  localparam int X_RFR_WIDTH = 32;
  localparam int X_RFW_WIDTH = 32;
  localparam int XLEN = 32;

  localparam int unsigned NUM_COPRO_OPERATIONS = 4;
  localparam int unsigned COPRO_OPERATION_BITS = $clog2(NUM_COPRO_OPERATIONS);

  typedef enum logic [COPRO_OPERATION_BITS-1:0] {
    NONE,
    ADDQ2,
    SUBQ2,
    MONT2
  } copro_op_e;

  typedef struct packed {
    logic [31:0] instr;
  } prd_req_t;

  typedef struct packed {
    logic                accept;
    logic                loadstore;
    logic                writeback;
    logic [X_NUM_RS-1:0] use_gprs;
  } prd_rsp_t;

  typedef struct packed {
    copro_op_e copro_op;
    logic      use_copro;
  } decoder_t;

  typedef struct packed {
    logic [X_NUM_RS-1:0][X_RFR_WIDTH-1:0] rs;
    logic [31:0]                          instr;
    logic [X_ID_WIDTH-1:0]                id;
    logic [1:0]                           mode;
  } offloaded_data_t;

  typedef struct packed {
    logic [X_ID_WIDTH-1:0] id;
    logic [4:0]            rd;
  } copro_tag_t;

  typedef struct packed {
    logic [X_ID_WIDTH-1:0]      id;
    logic [X_RFW_WIDTH-1:0]     data;
    logic [4:0]                 rd;
    logic [X_RFW_WIDTH/XLEN-1:0] we;
    logic [5:0]                 ecsdata;
    logic [2:0]                 ecswe;
    logic                       exc;
    logic [5:0]                 exccode;
    logic                       err;
    logic                       dbg;
  } x_result_t;

endpackage
