//=====================================================================
// memory -- simple single-port register-array memory
//
//   DEPTH is now explicit rather than implied by 2**ADDR_WIDTH. The
//   weight memory holds K = 9 taps and the output feature map holds
//   M = 36 entries; rounding both up to a power of two wasted 280
//   flip-flops between them. Read and write remain mutually exclusive:
//   dout only updates when we is low.
//=====================================================================
module memory #(
    parameter int DATA_WIDTH = 8,
    parameter int ADDR_WIDTH = 4,
    parameter int DEPTH      = (1 << ADDR_WIDTH)
) (
    input  logic                  clk,
    input  logic                  rst_n,
    input  logic                  we,
    input  logic [ADDR_WIDTH-1:0] addr,
    input  logic [DATA_WIDTH-1:0] din,
    output logic [DATA_WIDTH-1:0] dout
);

    logic [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    // Write port
    always_ff @(posedge clk) begin
        if (we)
            mem[addr] <= din;
    end

    // Synchronous read port
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            dout <= '0;
        else if (!we)
            dout <= mem[addr];
    end

endmodule
