module top #(
    parameter int DATA_W = 8,
    parameter int ACC_W  = 20,
    parameter int IF_AW  = 6,
    parameter int M_W    = 6,
    parameter int K_W    = 4,
    parameter int M      = 36,
    parameter int K      = 9
)(
    input  logic clk,
    input  logic rst_n,
    input  logic start,

    // Image input stream
    input  logic img_we,
    input  logic [DATA_W-1:0] img_data,

    // Weight input stream
    input  logic wt_we,
    input  logic [DATA_W-1:0] wt_data,

    // Output
    output logic [DATA_W-1:0] out_data,

    // Status
    output logic busy,
    output logic done
);

    //------------------------------------------------
    // Control
    //------------------------------------------------
    logic run_mm;
    logic mmm_done;
    logic process_done;

    /* verilator lint_off UNUSED */
    logic run_process;
    /* verilator lint_on UNUSED */

    //------------------------------------------------
    // IM2COL coordinates + address seam (from mmm_sequencer)
    //------------------------------------------------
    logic [M_W-1:0] a_m;
    logic [K_W-1:0] a_k;
    logic [K_W-1:0] w_addr;
    logic           mac_valid;
    logic           mac_clear;

    /* verilator lint_off UNUSED */
    logic           seq_out_valid;
    logic [M_W-1:0] seq_out_idx;
    /* verilator lint_on UNUSED */

    //------------------------------------------------
    // Image memory address
    //------------------------------------------------
    logic [IF_AW-1:0] img_addr;

    //------------------------------------------------
    // Weight memory load address (write side only; read side
    // comes from mmm_sequencer's w_addr, which wraps 0..K-1 once
    // per output window so the K stored taps are reused across
    // every window instead of being read once and exhausted)
    //------------------------------------------------
    logic [K_W-1:0] weight_load_addr;

    //------------------------------------------------
    // Datapath
    //------------------------------------------------
    logic signed [DATA_W-1:0] a_data;
    logic signed [DATA_W-1:0] weight_data;
    
    /* verilator lint_off UNUSED */
    logic signed [ACC_W-1:0]  mac_out;
    /* verilator lint_on UNUSED */

    //------------------------------------------------
    // Image input counter
    //------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            img_addr <= '0;
        end
        else if (img_we) begin
            img_addr <= img_addr + IF_AW'(1);
        end
    end

    //------------------------------------------------
    // Weight loading counter
    //------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            weight_load_addr <= '0;
        end
        else if (wt_we) begin
            weight_load_addr <= weight_load_addr + K_W'(1);
        end
    end

    //------------------------------------------------
    // FSM
    //------------------------------------------------
    fsm u_fsm (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),
        .mmm_done(mmm_done),
        .process_done(process_done),
        .busy(busy),
        .done(done),
        .run_mm(run_mm),
        .run_process(run_process)
    );

    //------------------------------------------------
    // Address sequencer -- drives a_m/a_k/w_addr and the
    // latency-aligned mac_valid/mac_clear pulses
    //------------------------------------------------
    mmm_sequencer #(
        .M   (M),
        .K   (K),
        .M_W (M_W),
        .K_W (K_W)
    ) u_seq (
        .clk       (clk),
        .rst_n     (rst_n),
        .run_mm    (run_mm),
        .a_m       (a_m),
        .a_k       (a_k),
        .w_addr    (w_addr),
        .mac_valid (mac_valid),
        .mac_clear (mac_clear),
        .out_valid (seq_out_valid),
        .out_idx   (seq_out_idx),
        .mmm_done  (mmm_done)
    );

    //------------------------------------------------
    // IM2COL provider
    //------------------------------------------------
    a_provider_im2col u_im2col (
        .clk(clk),
        .rst_n(rst_n),
        .a_m(a_m),
        .a_k(a_k),
        .a_data(a_data),
        .load_we(img_we),
        .load_addr(img_addr),
        .load_data(img_data)
    );

    //------------------------------------------------
    // Weight memory
    //------------------------------------------------
    memory #(
        .DATA_WIDTH(DATA_W),
        .ADDR_WIDTH(K_W),
        .DEPTH(K)
    ) u_weight_mem (
        .clk(clk),
        .rst_n(rst_n),
        .we(wt_we),
        .addr(wt_we ? weight_load_addr : w_addr),
        .din(wt_data),
        .dout(weight_data)
    );

    //------------------------------------------------
    // MAC
    //------------------------------------------------
    mac_unit #(
        .DW(DATA_W),
        .ACC_W(ACC_W)
    ) u_mac (
        .clk(clk),
        .rst_n(rst_n),
        .a(a_data),
        .b(weight_data),
        .valid_in(mac_valid),
        .clear_acc(mac_clear),
        .acc_out(mac_out)
    );

    //------------------------------------------------
    // Output
    //------------------------------------------------
    assign out_data = mac_out[DATA_W-1:0];

    //------------------------------------------------
    // Finish conditions
    //------------------------------------------------
    // mmm_done is driven by u_seq above. There's no separate POST
    // pass in this integration, so process_done just follows it.
    assign process_done = mmm_done;

endmodule 