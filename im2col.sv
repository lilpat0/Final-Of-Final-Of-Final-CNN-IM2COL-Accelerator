module a_provider_im2col #(
    parameter int H      = 8,
    parameter int W      = 8,
    parameter int M      = 36,
    parameter int K      = 9,
    parameter int DATA_W = 8,
    parameter int IF_AW  = 6,
    parameter int M_W    = 6,
    parameter int K_W    = 4
)(
    input  logic clk,
    input  logic rst_n,

    // IM2COL indices (must be driven by FSM/counter)
    input  logic [M_W-1:0] a_m,
    input  logic [K_W-1:0] a_k,

    output logic signed [DATA_W-1:0] a_data,

    // Image loading interface
    input  logic load_we,
    input  logic [IF_AW-1:0] load_addr,
    input  logic signed [DATA_W-1:0] load_data
);

    logic [2:0] mr;
    logic [2:0] mc;

    logic [1:0] kr;
    logic [1:0] kc;

    logic [3:0] row;
    logic [3:0] col;

    logic [IF_AW-1:0] ifmap_addr;

    logic a_valid;
    logic a_valid_q;

    logic signed [DATA_W-1:0] ifmap_rdata;

    // Image memory
    logic signed [DATA_W-1:0] ifmap_mem [0:H*W-1];

    //------------------------------------------------
    // IM2COL address generation
    //------------------------------------------------

    always_comb begin

        // Default values
        mr = 0;
        mc = 0;
        kr = 0;
        kc = 0;

        row = 0;
        col = 0;

        ifmap_addr = 0;
        a_valid = 1'b0;

        if (a_m < M && a_k < K) begin

            // Output matrix position
            mr = a_m / 6;
            mc = a_m % 6;

            // Kernel position
            kr = a_k / 3;
            kc = a_k % 3;

            row = mr + kr;
            col = mc + kc;

            // 8x8 image
            ifmap_addr = (row * 8) + col;
            a_valid = 1'b1;

        end

    end

    //------------------------------------------------
    // Synchronous memory write (no async reset on RAM)
    //------------------------------------------------
    always_ff @(posedge clk) begin
        if (load_we)
            ifmap_mem[load_addr] <= load_data;
    end

    //------------------------------------------------
    // Sequential logic with active-low async reset
    //------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            a_valid_q   <= 1'b0;
            ifmap_rdata <= '0;

        end

        else begin

            // Read image pixel
            if (a_valid)
                ifmap_rdata <= ifmap_mem[ifmap_addr];
            else
                ifmap_rdata <= '0;

            a_valid_q <= a_valid;

        end

    end

    //------------------------------------------------
    // Output register
    //------------------------------------------------

    always_comb begin

        if (a_valid_q)
            a_data = ifmap_rdata;
        else
            a_data = '0;

    end

endmodule