//=====================================================================
// mmm_sequencer -- on-die address generation for the im2col matmul
//
//   Replaces testbench-driven addressing. Walks m = 0..M-1 (output
//   window) and k = 0..K-1 (dot-product term), one term per cycle, and
//   reports each result as it emerges from the MAC pipeline.
//
//   LATENCY ACCOUNTING (the addr_pipe problem from Part 1):
//     cycle C    address (m,k) presented on a_m / a_k / w_addr
//     cycle C+1  ifmap_mem and weight mem reads land -> a_data, b
//     cycle C+2  MAC stage 1 registers the product
//     cycle C+3  MAC stage 2 accumulates -> acc_out final for that term
//
//   So the result for window m is valid on acc_out for exactly one
//   cycle, three cycles after that window's k=K-1 term was issued.
//   lastk_d1..d3 and m_d1..d3 carry the "this is the last term" flag and
//   the window index down that same three-cycle shadow, so out_valid and
//   out_idx line up with the data without the consumer needing to know
//   the MAC's internal latency.
//
//   mac_valid and mac_clear are emitted one cycle delayed, because the
//   MAC samples them alongside a_data (cycle C+1), not alongside the
//   address (cycle C).
//
//   Yosys note: parameters rather than a package import, and literal
//   comparisons rather than width casts, for read_verilog compatibility.
//=====================================================================
module mmm_sequencer #(
    parameter M   = 36,   // output windows (H_OUT * W_OUT)
    parameter K   = 9,    // dot-product terms per window (R * S)
    parameter M_W = 6,
    parameter K_W = 4
)(
    input  logic             clk,
    input  logic             rst_n,
    input  logic             run_mm,      // FSM is in the MMM state

    // address seam to im2col and the weight memory
    output logic [M_W-1:0]   a_m,
    output logic [K_W-1:0]   a_k,
    output logic [K_W-1:0]   w_addr,

    // control to the MAC, aligned to the operands (cycle C+1)
    output logic             mac_valid,
    output logic             mac_clear,

    // result tagging, aligned to acc_out (cycle C+3)
    output logic             out_valid,
    output logic [M_W-1:0]   out_idx,

    // back to the FSM
    output logic             mmm_done
);

    logic [M_W-1:0] m_cnt;
    logic [K_W-1:0] k_cnt;
    logic           issuing;

    logic last_k, last_m, issue, first_k;

    assign last_k  = (k_cnt == (K - 1));
    assign last_m  = (m_cnt == (M - 1));
    assign first_k = (k_cnt == 0);
    assign issue   = run_mm && issuing;

    assign a_m    = m_cnt;
    assign a_k    = k_cnt;
    assign w_addr = k_cnt;

    //-----------------------------------------------------------------
    // Address counters. Held in reset whenever the FSM is not in MMM,
    // so every start pulse begins a fresh sweep from (0,0).
    //
    // When the final term is issued, issuing drops. k_cnt returns to 0
    // but mac_clear is gated by issue, so the parked k_cnt = 0 cannot
    // produce a spurious clear that would wipe the last result before
    // it is read.
    //-----------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            m_cnt   <= '0;
            k_cnt   <= '0;
            issuing <= 1'b1;
        end else if (!run_mm) begin
            m_cnt   <= '0;
            k_cnt   <= '0;
            issuing <= 1'b1;
        end else if (issuing) begin
            if (last_k) begin
                k_cnt <= '0;
                if (last_m)
                    issuing <= 1'b0;
                else
                    m_cnt <= m_cnt + 1'b1;
            end else begin
                k_cnt <= k_cnt + 1'b1;
            end
        end
    end

    //-----------------------------------------------------------------
    // Shadow pipeline matching the datapath latency.
    //-----------------------------------------------------------------
    logic           v_d1, c_d1;
    logic           lastk_d1, lastk_d2, lastk_d3;
    logic [M_W-1:0] m_d1, m_d2, m_d3;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            v_d1     <= 1'b0;
            c_d1     <= 1'b0;
            lastk_d1 <= 1'b0;
            lastk_d2 <= 1'b0;
            lastk_d3 <= 1'b0;
            m_d1     <= '0;
            m_d2     <= '0;
            m_d3     <= '0;
        end else if (!run_mm) begin
            v_d1     <= 1'b0;
            c_d1     <= 1'b0;
            lastk_d1 <= 1'b0;
            lastk_d2 <= 1'b0;
            lastk_d3 <= 1'b0;
        end else begin
            v_d1     <= issue;
            c_d1     <= issue && first_k;
            lastk_d1 <= issue && last_k;
            lastk_d2 <= lastk_d1;
            lastk_d3 <= lastk_d2;
            m_d1     <= m_cnt;
            m_d2     <= m_d1;
            m_d3     <= m_d2;
        end
    end

    assign mac_valid = v_d1;
    assign mac_clear = c_d1;
    assign out_valid = lastk_d3;
    assign out_idx   = m_d3;

    // The FSM deasserts run_mm combinationally on mmm_done. out_valid is
    // a register, already high this cycle, so the final result is still
    // presented on the cycle the handshake completes.
    assign mmm_done  = lastk_d3 && (m_d3 == (M - 1));

endmodule
