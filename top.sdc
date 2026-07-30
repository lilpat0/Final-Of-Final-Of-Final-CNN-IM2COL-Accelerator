# ==============================================================================
# Synopsys Design Constraints (SDC) for CNN Accelerator Top Module
# Target PDK: SkyWater 130nm (sky130_fd_sc_hd)
# Target Frequency: 100 MHz (10.0 ns Period)
#
# Change from previous revision: the reset constraint referenced
# [get_ports rst]. There is no such port; it is rst_n. It was also
# redundant with the all_inputs delay on line 17. Since rst_n is an
# asynchronous reset, it is now declared as a false path instead, which
# is the conventional treatment and keeps it off the critical path
# reports.
# ==============================================================================

# 1. Primary Clock Definition
create_clock -name clk -period 10.000 [get_ports clk]

# 2. Clock Uncertainty, Jitter & Transition
set_clock_uncertainty 0.250 [get_clocks clk]
set_clock_transition  0.150 [get_clocks clk]

# 3. Input Delays
# Assume external driving logic uses ~20% of the clock period (2.0ns)
set_input_delay -clock clk 2.000 [all_inputs -no_clocks]

# 4. Output Delays
# Budget ~20% of the clock period (2.0ns) for downstream setup
set_output_delay -clock clk 2.000 [all_outputs]

# 5. Driving Cell Definition
set_driving_cell -lib_cell sky130_fd_sc_hd__buf_2 [all_inputs -no_clocks]

# 6. Output Load Definition
set_load 0.033 [all_outputs]

# 7. Asynchronous Reset
# rst_n is asynchronously asserted and released well before any clocked
# activity, so it is not timed against the clock.
set_false_path -from [get_ports rst_n]

# 8. Max Fanout
# MAX_FANOUT_CONSTRAINT in config.yaml is only emitted into OpenLane's
# default SDC, which PNR_SDC_FILE / SIGNOFF_SDC_FILE replace. Declaring
# it here is what actually reaches STA and the resizer.
set_max_fanout 20 [current_design]
