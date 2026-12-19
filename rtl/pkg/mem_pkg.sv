package mem_pkg;

    localparam int MEM_ADDR_W = 64;
    localparam int MEM_DATA_W = 64;
    localparam int MEM_BYTE_W = 8;

    localparam int MEM_STRB_W = MEM_DATA_W/MEM_BYTE_W;

    typedef logic[MEM_ADDR_W -1 :0] mem_addr_t;
    typedef logic [MEM_DATA_W -1:0] mem_data_t;
    typedef logic [MEM_STRB_W -1:0] mem_strb_t;

    //memory access size enumeration
    typedef enum logic [1:0] {
        MEM_SIZE_BYTE = 2'b00,
        MEM_SIZE_HALF = 2'b01,
        MEM_SIZE_WORD = 2'b10,
        MEM_SIZE_DOUBLE = 2'b11
    }mem_access_size_t;

    //memory request structure
    typedef struct packed{
        mem_addr_t addr;
        logic write;
        mem_data_t wdata;
        mem_strb_t wstrb;
        mem_access_size_t size;

    }mem_req_t;

    //memory response structure
    typedef struct packed{
        mem_data_t rdata;
        logic error;
    }mem_rsp_t;

    localparam mem_req_t MEM_REQ_IDLE = '0;

    localparam mem_rsp_t MEM_RSP_IDLE = '0;
endpackage:mem_pkg
