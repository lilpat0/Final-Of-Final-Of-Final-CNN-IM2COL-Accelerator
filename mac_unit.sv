//=====================================================================
// mac_unit -- two-stage pipelined multiply-accumulate
//
//   Stage 1: register the product, and the control signals alongside it
//   Stage 2: accumulate into acc_out
//
//   The single-stage version put an 8x8 signed multiply and a 32-bit add
//   in one clock period, which STA identified as the critical path
//   (startpoint u_im2col.ifmap_rdata[7], 13.16 ns achieved at ss).
//   Splitting at the product shortens each stage to roughly half.
//
//   Latency from operand to accumulated result is now 2 cycles, not 1.
//   Top.sv needs no change: clear_stage1 delays the clear by exactly the
//   one cycle the extra stage introduces.
//=====================================================================
module mac_unit #(
    parameter DW = 8,
    parameter ACC_W = 32
)(
    input  logic              clk,
    input  logic              rst_n,
    input  logic signed [DW-1:0]  a,
    input  logic signed [DW-1:0]  b,
    input  logic              valid_in,
    input  logic              clear_acc,

    output logic signed [ACC_W-1:0] acc_out,
    output logic              valid_out
);

    logic signed [2*DW-1:0] mult_res;
    logic signed [2*DW-1:0] product_stage1;
    logic                   valid_stage1;
    logic                   clear_stage1;

    assign mult_res = a * b;

    // Stage 1: multiply only
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            product_stage1 <= '0;
            valid_stage1   <= 1'b0;
            clear_stage1   <= 1'b0;
        end else begin
            product_stage1 <= mult_res;
            valid_stage1   <= valid_in;
            clear_stage1   <= clear_acc;
        end
    end

    // Stage 2: accumulate only
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            acc_out   <= '0;
            valid_out <= 1'b0;
        end else if (clear_stage1) begin
            acc_out   <= product_stage1;
            valid_out <= valid_stage1;
        end else if (valid_stage1) begin
            acc_out   <= acc_out + product_stage1;
            valid_out <= 1'b1;
        end else begin
            valid_out <= 1'b0;
        end
    end

endmodule
