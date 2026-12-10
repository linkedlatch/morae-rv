set out    $::env(OUT)
set period $::env(PERIOD)

read_liberty $::env(LIB)
read_liberty $::env(MEM_LIB)
read_verilog $out/netlist.v
link_design $::env(TOP)

create_clock -name clk -period $period [get_ports clk_i]
set_input_delay 0 -clock clk [delete_from_list [all_inputs] [get_ports clk_i]]
set_output_delay 0 -clock clk [all_outputs]

report_checks -path_delay max -group_path_count 1 -digits 3 > $out/timing.txt

proc point_name {pin} {
  set inst [get_cells -quiet -of_objects $pin]
  if {$inst == ""} { return [get_full_name $pin] }
  set q [get_pins -quiet [get_full_name $inst]/Q]
  if {$q == ""} { return [get_full_name $pin] }
  return [get_full_name [get_nets -of_objects $q]]
}

set path  [lindex [find_timing_paths -path_delay max -sort_by_slack] 0]
set slack [get_property $path slack]
set delay [expr {$period - $slack}]

set f [open $out/timing.json w]
puts $f [format {{"period_ns": %.3f, "slack_ns": %.3f, "delay_ns": %.3f, "fmax_mhz": %.1f, "startpoint": "%s", "endpoint": "%s"}} \
  $period $slack $delay [expr {1000.0 / $delay}] \
  [point_name [get_property $path startpoint]] [point_name [get_property $path endpoint]]]
close $f
