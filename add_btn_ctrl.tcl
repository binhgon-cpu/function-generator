# ==============================================================================
# Script tu dong tich hop khoi nut bam chon song & tan so (btn_wave_ctrl)
# Cach chay: Copy dong lenh duoi day dan vao Tcl Console cua Vivado va nhan Enter:
#   source D:/Vivadoproject/function_generator/add_btn_ctrl.tcl
# ==============================================================================

set proj_dir [get_property DIRECTORY [current_project]]
set btn_file "$proj_dir/function_generator.srcs/sources_1/new/btn_wave_ctrl.v"

# 1. Them file btn_wave_ctrl.v vao project (neu chua co)
if {[llength [get_files -quiet *btn_wave_ctrl.v]] == 0} {
    add_files -norecurse $btn_file
}
update_compile_order -fileset sources_1

# 2. Mo Block Design design_1
set bd_file [get_files *design_1.bd]
open_bd_design $bd_file

# 3. Tao cac cong ngoai cho 4 nut bam (btn_0), cong tac (sw_0) va 4 den LED (led_0)
if {[llength [get_bd_ports -quiet btn_0]] == 0} {
    create_bd_port -dir I -from 3 -to 0 btn_0
}
if {[llength [get_bd_ports -quiet sw_0]] == 0} {
    create_bd_port -dir I sw_0
}
if {[llength [get_bd_ports -quiet led_0]] == 0} {
    create_bd_port -dir O -from 3 -to 0 led_0
}

# 4. Them (hoac lam moi) khoi btn_wave_ctrl_0
if {[llength [get_bd_cells -quiet btn_wave_ctrl_0]] > 0} {
    delete_bd_objs [get_bd_cells btn_wave_ctrl_0]
}
create_bd_cell -type module -reference btn_wave_ctrl btn_wave_ctrl_0

# 5. Ngat cac day cu tu VIO sang DDS/DAC/ILA de chen khoi MUX nut bam + VIO vao giua
foreach p {dds_core_0/rst i2c_mcp4725_0/rst dds_core_0/sel ila_0/probe0 dds_core_0/ftw} {
    set pin_obj [get_bd_pins -quiet $p]
    if {$pin_obj ne ""} {
        set net_obj [get_bd_nets -quiet -of_objects $pin_obj]
        if {$net_obj ne ""} {
            disconnect_bd_net $net_obj $pin_obj
        }
    }
}

# 6. Noi day cho khoi btn_wave_ctrl_0
connect_bd_net [get_bd_ports clk_0] [get_bd_pins btn_wave_ctrl_0/clk]
connect_bd_net [get_bd_ports btn_0] [get_bd_pins btn_wave_ctrl_0/btn]
connect_bd_net [get_bd_ports sw_0]  [get_bd_pins btn_wave_ctrl_0/sw_vio_mode]
connect_bd_net [get_bd_ports led_0] [get_bd_pins btn_wave_ctrl_0/led]

connect_bd_net [get_bd_pins vio_0/probe_out0] [get_bd_pins btn_wave_ctrl_0/vio_rst]
connect_bd_net [get_bd_pins vio_0/probe_out1] [get_bd_pins btn_wave_ctrl_0/vio_sel]
connect_bd_net [get_bd_pins vio_0/probe_out2] [get_bd_pins btn_wave_ctrl_0/vio_ftw]

connect_bd_net [get_bd_pins btn_wave_ctrl_0/rst_out] [get_bd_pins dds_core_0/rst]
connect_bd_net [get_bd_pins btn_wave_ctrl_0/rst_out] [get_bd_pins i2c_mcp4725_0/rst]
connect_bd_net [get_bd_pins btn_wave_ctrl_0/sel_out] [get_bd_pins dds_core_0/sel]
connect_bd_net [get_bd_pins btn_wave_ctrl_0/sel_out] [get_bd_pins ila_0/probe0]
connect_bd_net [get_bd_pins btn_wave_ctrl_0/ftw_out] [get_bd_pins dds_core_0/ftw]

# 7. Sap xep lai so do, kiem tra, luu Block Design va cap nhat Wrapper
regenerate_bd_layout
validate_bd_design
save_bd_design
generate_target all $bd_file
make_wrapper -files $bd_file -top

# 8. Khoi chay tong hop va tao Bitstream moi
reset_run synth_1
launch_runs impl_1 -to_step write_bitstream -jobs 6
puts "=== DA NOI XONG BLOCK DESIGN VA DANG CHAY GENERATE BITSTREAM! ==="
