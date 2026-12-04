// SPDX-License-Identifier: GPL-2.0-or-later
`timescale 1ns/1ps
module tb_profiles;
    reg [1:0] profile;
    reg [7:0] kind, main_x, native_dial;
    reg trigger, start_button;
    reg [3:0] directions;
    wire [4:0] joystick;
    wire [7:0] dial;
    wire dial_owned, supported, osd_chord;
    astrocade_llapi_profile dut(.profile(profile),.controller_type(kind),
        .trigger(trigger),.start_button(start_button),.directions(directions),
        .main_x(main_x),.native_dial(native_dial),.joystick(joystick),.dial(dial),
        .dial_owned(dial_owned),.supported(supported),.osd_chord(osd_chord));
    integer checks=0;
    reg wanted, chord;
    initial begin
        main_x=8'h32;native_dial=8'hc7;
        for(integer p=0;p<4;p=p+1)
        for(integer id=0;id<256;id=id+1)
        for(integer hat=0;hat<16;hat=hat+1)
        for(integer buttons=0;buttons<4;buttons=buttons+1) begin
            profile=p;kind=id;directions=hat;{start_button,trigger}=buttons;
            wanted=p==0 ? id==42 : ((p==1 || p==2) && id!=0 && id!=241 && id!=254 && id!=255);
            chord=wanted && (p==1 || p==2) && buttons==3 && (hat & 4)!=0;
            #1;
            if(supported!==wanted || osd_chord!==chord) $fatal(1,"Identity/profile/chord p%0d id%0d",p,id);
            if(joystick!==(wanted && !chord ? {trigger,directions}:5'd0)) $fatal(1,"Digital mapping");
            if(dial_owned!==(wanted && p<2)) $fatal(1,"Dial ownership");
            if(dial!==(wanted && p==0 ? native_dial : wanted && p==1 ? ~main_x : 8'h80)) $fatal(1,"Dial map");
            checks=checks+1;
        end
        kind=42;trigger=0;start_button=0;directions=0;
        for(integer value=0;value<256;value=value+1) begin
            profile=0;native_dial=value;main_x=255-value;#1;
            if(dial!==value[7:0] || !dial_owned || !supported) $fatal(1,"Native dial lost resolution");
            profile=1;#1;
            if(dial!==value[7:0]) $fatal(1,"Analog raw unsigned-to-native polarity");
            checks=checks+2;
        end
        $display("PASS profiles: %0d checks; all256 IDs,4manual profiles,16direction bitsets,2buttons,256native/analog dial values",checks);
        $finish;
    end
endmodule
