# Repair reported M2/M3 pad-to-via-stack landings at the horizontal M5 core-ring edge.
# A small same-net overlap is safer than deleting a power connection. Only VDD
# points on an existing VDD/M5 RING edge qualify; other PG problems remain visible.
namespace eval mynpu_pg_ring {
    proc repair {report_path} {
        set f [open $report_path r]
        set text [read $f]
        close $f
        set patched 0
        set seen [dict create]
        foreach line [split $text \n] {
            if {![regexp {^Net VDD: dangling Wire at \(([-0-9.]+), ([-0-9.]+)\).*on layer: (METAL[23])$} $line -> x y layer]} {continue}
            set key "$x,$y"
            if {[dict exists $seen $key]} {continue}
            dict set seen $key 1
            set area [list [expr {$x-0.01}] [expr {$y-0.01}] [expr {$x+0.01}] [expr {$y+0.01}]]
            set on_edge false
            foreach obj [dbQuery -areas [list $area] -objType sWire] {
                if {$obj eq "0x0"} {continue}
                if {[lindex [dbGet $obj.net.name] 0] ne "VDD" || [lindex [dbGet $obj.layer.name] 0] ne "METAL5" || [dbGet $obj.shape] ne "ring"} {continue}
                set box [dbGet $obj.box]
                if {[llength $box] == 1} {set box [lindex $box 0]}
                lassign $box x0 y0 x1 y1
                if {$x1-$x0 > 100.0 && $y1-$y0 <= 2.1 && $x >= $x0 && $x <= $x1 && (abs($y-$y0) < 0.001 || abs($y-$y1) < 0.001)} {
                    set on_edge true
                    break
                }
            }
            if {!$on_edge} {puts "PG_RING_CONTACT_NOT_PATCHED $key (not a validated ring edge)";continue}
            add_shape -net VDD -layer $layer -shape IOWIRE -status ROUTED -user_class MCMM_PG_JOIN -rect [list [expr {$x-0.28}] [expr {$y-0.28}] [expr {$x+0.28}] [expr {$y+0.28}]]
            puts "PG_RING_CONTACT_PATCHED $key"
            incr patched
        }
        puts "PG_RING_CONTACT_PATCH_COUNT $patched"
        return $patched
    }
}
