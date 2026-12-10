yosys -import

set lib    $::env(LIB)
set memlib $::env(MEM_LIB)
set top    $::env(TOP)
set out    $::env(OUT)

read_liberty -lib $lib
read_liberty -lib $memlib
read_verilog $out/rtl.v
hierarchy -check -top $top -chparam ResetVector $::env(RESET_VECTOR)
synth -top $top -flatten
dfflibmap -liberty $lib
abc -liberty $lib -script syn/abc.script
hilomap -singleton -hicell LOGIC1_X1 Z -locell LOGIC0_X1 Z
opt_clean -purge
tee -o $out/area.txt stat -liberty $lib
tee -q -o $out/area.json stat -json -liberty $lib
write_verilog -noattr -noexpr -nohex -nodec $out/netlist.v
