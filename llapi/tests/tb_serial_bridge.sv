// SPDX-License-Identifier: GPL-2.0-or-later
// Exercise actual serial pins, atomic CDC and the extracted production routing.
`timescale 1ps/1ps
module tb_serial_bridge #(parameter integer CORE_HALF_PS=35000);
    reg clk_50=0,clk_core=0,reset=1,osd_open=0,vblank=0;
    always #10000 clk_50=!clk_50;
    always #(CORE_HALF_PS) clk_core=!clk_core;
    reg [31:0] status=0;
    reg [31:0] usb0=32'hf15055bf,usb1=32'ha02aaabf,usb2=32'h0000001b,usb3=32'h00000014;
    reg [7:0] usb_dial0=8'h31,usb_dial1=8'hd2;
    reg [10:0] ps2_key=0;
    reg [7:0] col_select=0;
    wire [6:0] user_out,user_in;
    wire p0_latch,p0_data,p1_latch,p1_data;
    assign user_in=user_out & {1'b1,p1_data,p1_latch,2'b11,p0_data,p0_latch};
    wire [31:0] joystick0,joystick1,game0,game1;
    wire [7:0] dial0,dial1,dial2,dial3,row_data;
    wire [1:0] buttons,connected;
    wire [3:0] guide;
    wire [15:0] menu_mask;
    astrocade_native_routes dut(
        .CLK_50M(clk_50),.clk_sys(clk_core),.reset(reset),.OSD_STATUS(osd_open),.VBlank(vblank),.en216p(1'b0),
        .status(status),.joystick_0(usb0),.joystick_1(usb1),.joyc(usb2),.joyd(usb3),
        .joystick_la0(16'h0000),.joystick_la1(16'h0000),.joystick_la2(16'h0000),.joystick_la3(16'h0000),
        .joystick_ra0(16'h0000),.joystick_ra1(16'h0000),.joystick_ra2(16'h0000),.joystick_ra3(16'h0000),
        .pd_0(usb_dial0),.pd_1(usb_dial1),.pd_2(8'h17),.pd_3(8'he8),.ps2_key(ps2_key),
        .col_select(col_select),.pot_select(4'b0000),.USER_IN(user_in),.USER_OUT(user_out),.BUTTONS(buttons),
        .game0(game0),.game1(game1),.composed0(joystick0),.composed1(joystick1),
        .dial0(dial0),.dial1(dial1),.dial2(dial2),.dial3(dial3),.pot_result(),.row_data(row_data),
        .connected_result(connected),.guide_result(guide),.menu_mask(menu_mask));
    llapi_test_peer peer0(.clk(clk_50),.host_latch(user_out[0]),.host_data(user_out[1]),
        .release_latch(p0_latch),.release_data(p0_data));
    llapi_test_peer peer1(.clk(clk_50),.host_latch(user_out[4]),.host_data(user_out[5]),
        .release_latch(p1_latch),.release_data(p1_data));
    reg [31:0] previous0,previous1,next0,next1;
    reg [7:0] previous_dial0,previous_dial1,next_dial0,next_dial1;
    reg [29:0] old_raw0=0,old_raw1=0,next_raw0=0,next_raw1=0;
    reg pending0=0,pending1=0,monitor=0,allow_osd=0;
    integer atomic_checks=0,completed_reports=0;
    function automatic [103:0] frame(input [7:0] id,input [23:0] keys,
        input [7:0] x,input [7:0] dial,input [7:0] hat);
        frame={hat,dial,48'h808080808080,x,keys,id};
    endfunction
    function automatic [3:0] hat_bits(input [7:0] hat);
        case(hat)
            0:hat_bits=8;1:hat_bits=9;2:hat_bits=1;3:hat_bits=5;
            4:hat_bits=4;5:hat_bits=6;6:hat_bits=2;7:hat_bits=10;
            default:hat_bits=0;
        endcase
    endfunction
    function automatic [29:0] raw_snapshot(input [103:0] payload);
        raw_snapshot={payload[7:0],payload[8],payload[13],hat_bits(payload[103:96]),payload[39:32],payload[95:88]};
    endfunction
    function automatic bit invalid_id(input [7:0] id);
        invalid_id=(id==0 || id==241 || id==254 || id==255);
    endfunction
    function automatic [1:0] expected_guide(input [7:0] id);
        expected_guide=invalid_id(id)?1:id==42?2:3;
    endfunction
    always @(negedge clk_core) begin
        if(monitor && !reset && !osd_open) begin
            if(joystick0!==previous0 && joystick0!==usb0 && !(pending0 && joystick0===next0)) $fatal(1,"P1 torn joystick");
            if(joystick1!==previous1 && joystick1!==usb1 && !(pending1 && joystick1===next1)) $fatal(1,"P2 torn joystick");
            if(dut.llapi_bridge.port[0].core_valid && dut.llapi_bridge.port[0].core_sample!==old_raw0 &&
               !(pending0 && dut.llapi_bridge.port[0].core_sample===next_raw0)) $fatal(1,"P1 torn raw30 report");
            if(dut.llapi_bridge.port[1].core_valid && dut.llapi_bridge.port[1].core_sample!==old_raw1 &&
               !(pending1 && dut.llapi_bridge.port[1].core_sample===next_raw1)) $fatal(1,"P2 torn raw30 report");
            if(status[7]===0) begin
                if({joystick0,dial0}!=={previous0,previous_dial0} && {joystick0,dial0}!=={usb0,usb_dial0} &&
                   !(pending0 && {joystick0,dial0}==={next0,next_dial0})) $fatal(1,"P1 dial/digital not atomic");
                if({joystick1,dial1}!=={previous1,previous_dial1} && {joystick1,dial1}!=={usb1,usb_dial1} &&
                   !(pending1 && {joystick1,dial1}==={next1,next_dial1})) $fatal(1,"P2 dial/digital not atomic");
            end
            if(buttons[0] && !allow_osd) $fatal(1,"Unexpected OSD chord");
            if(joystick0[31:5]!==usb0[31:5] || joystick1[31:5]!==usb1[31:5]) $fatal(1,"Native keypad/operator bits lost");
            if(dial2!==8'h17 || dial3!==8'he8) $fatal(1,"P3/P4 paddle changed");
            atomic_checks=atomic_checks+6;
        end
    end
    task automatic ticks(input integer n);repeat(n)@(negedge clk_50);#1;endtask
    task automatic choose(input [1:0] p0,input [1:0] p1);
        monitor=0;osd_open=1;ticks(12);
        status[21:20]=p0;status[23:22]=p1;status[7]=0;ticks(12);
        if(connected!==0 || buttons!==0) $fatal(1,"OSD did not invalidate reports");
        previous0=usb0;previous1=usb1;previous_dial0=usb_dial0;previous_dial1=usb_dial1;
        old_raw0=0;old_raw1=0;next0=usb0;next1=usb1;pending0=0;pending1=0;
        next_dial0=usb_dial0;next_dial1=usb_dial1;osd_open=0;monitor=1;
    endtask
    task automatic report0(input [103:0] payload,input bit owns,input [4:0] golden,input [7:0] golden_dial);
        next0=owns?{usb0[31:5],golden}:usb0;next_dial0=golden_dial;next_raw0=raw_snapshot(payload);pending0=1;
        peer0.exchange(payload);#1;
        if(joystick0!==next0 || dial0!==next_dial0) $fatal(1,"P1 id%0d got%h/%h expected%h/%h",payload[7:0],joystick0,dial0,next0,next_dial0);
        if(invalid_id(payload[7:0])) begin
            if(dut.llapi_bridge.port[0].report_valid || connected[0]) $fatal(1,"P1 invalid report retained ownership");
        end else if(!dut.llapi_bridge.port[0].report_valid || dut.llapi_bridge.port[0].core_sample!==next_raw0 ||
             dut.llapi_bridge.port[0].raw_analog!==payload[103:32]) $fatal(1,"P1 raw payload/atomic sample differs");
        if(guide[1:0]!==expected_guide(payload[7:0])) $fatal(1,"P1 informative Guide differs");
        previous0=next0;previous_dial0=next_dial0;old_raw0=next_raw0;pending0=0;completed_reports=completed_reports+1;
    endtask
    task automatic report1(input [103:0] payload,input bit owns,input [4:0] golden,input [7:0] golden_dial);
        next1=owns?{usb1[31:5],golden}:usb1;next_dial1=golden_dial;next_raw1=raw_snapshot(payload);pending1=1;
        peer1.exchange(payload);#1;
        if(joystick1!==next1 || dial1!==next_dial1) $fatal(1,"P2 id%0d got%h/%h expected%h/%h",payload[7:0],joystick1,dial1,next1,next_dial1);
        if(invalid_id(payload[7:0])) begin
            if(dut.llapi_bridge.port[1].report_valid || connected[1]) $fatal(1,"P2 invalid report retained ownership");
        end else if(!dut.llapi_bridge.port[1].report_valid || dut.llapi_bridge.port[1].core_sample!==next_raw1 ||
             dut.llapi_bridge.port[1].raw_analog!==payload[103:32]) $fatal(1,"P2 raw payload/atomic sample differs");
        if(guide[3:2]!==expected_guide(payload[7:0])) $fatal(1,"P2 informative Guide differs");
        previous1=next1;previous_dial1=next_dial1;old_raw1=next_raw1;pending1=0;completed_reports=completed_reports+1;
    endtask
    initial begin
        previous0=usb0;previous1=usb1;previous_dial0=usb_dial0;previous_dial1=usb_dial1;
        ticks(12);reset=0;monitor=1;
        // No menu action: reset's all-zero status already polls native Bally.
        fork report0(frame(42,24'h1,128,0,1),1,25,0);
             report1(frame(42,24'h1,128,255,5),1,22,255); join
        if(connected!==3 || status!==0 || guide!==4'ha) $fatal(1,"Native default-on detection changed profile");
        monitor=0;status[7]=1;ticks(8);
        if(game0!==joystick1 || game1!==joystick0 || dial0!==255 || dial1!==0) $fatal(1,"Digital and dial did not swap together");
        status[7]=0;monitor=1;
        for(integer hat=0;hat<8;hat=hat+1)
            report0(frame(42,24'h1,hat,8'h20+hat,hat),1,{1'b1,hat_bits(hat)},8'h20+hat);
        report0(frame(42,24'h1,128,127,8'h80),1,16,127);
        // Wrong ID is visible, but it cannot take native-profile ownership.
        report0(frame(83,24'hffffff,0,0,0),0,0,usb_dial0);
        if(status[21:20]!==0 || connected[0] || guide[1:0]!==3) $fatal(1,"Detection selected an alternative automatically");
        choose(1,2);
        fork report0(frame(83,24'h1,8'h12,255,7),1,26,8'hed);
             report1(frame(27,24'h1,0,0,2),1,17,usb_dial1); join
        fork report0(frame(42,24'h0,8'hc8,17,8),1,0,8'h37);
             report1(frame(20,24'h0,255,255,8),1,0,usb_dial1); join
        if(status[23:20]!==4'b1001) $fatal(1,"Identity changed manually selected raw map");
        fork report0(frame(0,24'hffffff,0,0,4),0,0,usb_dial0);
             report1(frame(255,24'hffffff,0,0,4),0,0,usb_dial1); join
        fork report0(frame(241,24'hffffff,0,0,4),0,0,usb_dial0);
             report1(frame(254,24'hffffff,0,0,4),0,0,usb_dial1); join
        choose(0,0);
        fork report0(frame(42,24'h1,0,83,2),1,17,83);
             report1(frame(42,24'h1,255,192,6),1,18,192); join
        // Native keypad remains independently usable under valid LLAPI ownership.
        monitor=0;usb0=32'h00000040;usb1=0;col_select=8'h80;ticks(20);
        if(row_data!==8'h10 || joystick0[4:0]!==17) $fatal(1,"USB keypad not retained under LLAPI");
        usb0=0;ps2_key=11'h216;ticks(20);
        if(row_data!==8'h10) $fatal(1,"Native keyboard not retained under LLAPI");
        ps2_key=11'h016;ticks(20);col_select=8'h04;ticks(20);
        if(row_data!==8'h1d) $fatal(1,"USB player3 matrix changed under LLAPI");
        col_select=8'h08;ticks(20);if(row_data!==8'h12) $fatal(1,"USB player4 matrix changed under LLAPI");
        col_select=0;usb0=32'hf15055bf;usb1=32'ha02aaabf;
        previous0={usb0[31:5],5'd17};previous1={usb1[31:5],5'd18};monitor=1;
        peer1.prepare_status();peer1.status_bytes(frame(83,24'hffffff,0,0,0),2);ticks(60000);
        if(joystick1!==usb1 || dial1!==usb_dial1 || dut.llapi_bridge.port[1].report_valid) $fatal(1,"Partial frame retained held controls");
        previous1=usb1;previous_dial1=usb_dial1;
        ticks(900000);
        if(joystick0!==usb0 || joystick1!==usb1 || connected!==0 || guide!==4'h5) $fatal(1,"Disconnect did not clear ownership and Guide");
        previous0=usb0;previous_dial0=usb_dial0;
        // Reconnect in parallel until both independent poll phases have a report.
        fork : reconnect
            begin forever report0(frame(42,0,128,64,8),1,0,64); end
            begin forever report1(frame(42,0,128,191,8),1,0,191); end
            begin
                wait(connected===3 && guide===4'ha && joystick0[4:0]===0 && joystick1[4:0]===0);
                monitor=0;osd_open=1;disable reconnect;
            end
        join
        peer0.release_latch=1;peer0.release_data=1;peer1.release_latch=1;peer1.release_data=1;
        ticks(12);
        if(connected!==0 || guide!==4'ha || menu_mask!==16'h14 || user_out!==7'h7f) $fatal(1,"Pre-OSD Guide not retained or link not released");
        choose(3,0);
        report1(frame(42,24'h1,128,33,4),1,20,33);
        if(user_out[1:0]!==3 || guide[1:0]!==0 || connected!==2) $fatal(1,"USB P1 selection interfered with independent P2");
        choose(0,0);reset=1;ticks(12);
        if(connected!==0 || joystick0!==usb0 || joystick1!==usb1) $fatal(1,"Native reset kept stale report");
        reset=0;
        fork report0(frame(42,24'h21,128,44,4),1,20,44);
             report1(frame(42,0,128,55,8),1,0,55); join
        if(buttons!==0) $fatal(1,"Native Bally must not invent an OSD combo");
        vblank=1;ticks(12);
        if(!dut.llapi_bridge.port[0].vblank_sync || !dut.llapi_bridge.port[1].vblank_sync) $fatal(1,"Vblank did not cross to50MHz");
        vblank=0;choose(1,3);allow_osd=1;
        report0(frame(83,24'h21,0,0,4),1,0,255);
        if(!buttons[0]) $fatal(1,"Explicit raw profile OSD chord missing");
        choose(3,3);allow_osd=0;ticks(12);
        if(user_out!==7'h7f || connected!==0 || guide!==0 || buttons!==0) $fatal(1,"Both USB did not release pins");
        if(completed_reports<26 || atomic_checks<10000) $fatal(1,"Vacuous serial fixture");
        $display("PASS serial half%0dps: %0d reports, %0d atomic checks; default/native42/fullDial/raw/manual/USB3+4/keypad/keyboard/swap/Guide/partial/timeout/OSD/reset",CORE_HALF_PS,completed_reports,atomic_checks);
        $finish;
    end
    initial begin #250000000000;$fatal(1,"Serial fixture timeout");end
endmodule
