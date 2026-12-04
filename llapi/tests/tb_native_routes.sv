// SPDX-License-Identifier: GPL-2.0-or-later
// These routes and the matrix logic are extracted from the actual native top.
`timescale 1ns/1ps
module tb_native_routes;
    reg clk_50=0,clk_core=0,reset=1;
    always #10 clk_50=!clk_50;
    always #35 clk_core=!clk_core;
    reg [31:0] status=0;
    reg [31:0] usb0=0,usb1=0,usb2=0,usb3=0;
    reg [15:0] la0=0,la1=0,la2=0,la3=0,ra0=0,ra1=0,ra2=0,ra3=0;
    reg [7:0] pd_0=128,pd_1=128,pd_2=128,pd_3=128;
    reg [10:0] ps2_key=0;
    reg [7:0] col_select=0;
    reg [3:0] pot_select=0;
    reg en216p=0;
    wire [6:0] user_out;
    wire [1:0] buttons,connected;
    wire [3:0] guide;
    wire [31:0] game0,game1,composed0,composed1;
    wire [7:0] dial0,dial1,dial2,dial3,pot,row_data;
    wire [15:0] mask;
    astrocade_native_routes dut(
        .CLK_50M(clk_50),.clk_sys(clk_core),.reset(reset),.OSD_STATUS(1'b0),.VBlank(1'b0),.en216p(en216p),
        .status(status),.joystick_0(usb0),.joystick_1(usb1),.joyc(usb2),.joyd(usb3),
        .joystick_la0(la0),.joystick_la1(la1),.joystick_la2(la2),.joystick_la3(la3),
        .joystick_ra0(ra0),.joystick_ra1(ra1),.joystick_ra2(ra2),.joystick_ra3(ra3),
        .pd_0(pd_0),.pd_1(pd_1),.pd_2(pd_2),.pd_3(pd_3),.ps2_key(ps2_key),
        .col_select(col_select),.pot_select(pot_select),.USER_IN(7'h7f),.USER_OUT(user_out),.BUTTONS(buttons),
        .game0(game0),.game1(game1),.composed0(composed0),.composed1(composed1),
        .dial0(dial0),.dial1(dial1),.dial2(dial2),.dial3(dial3),.pot_result(pot),.row_data(row_data),
        .connected_result(connected),.guide_result(guide),.menu_mask(mask));
    integer checks=0;
    integer cols[0:23],rows[0:23];
    reg [7:0] scans[0:17];
    integer keycols[0:17],keyrows[0:17];
    reg [7:0] wanted,w0,w1,w2,w3;
    task automatic tick;repeat(4)@(negedge clk_core);#1;endtask
    function automatic [7:0] axis_to_paddle(input [7:0] value);
        axis_to_paddle={value[7],~value[6:0]};
    endfunction
    task automatic set_usb(input integer player,input [31:0] value);
        usb0=0;usb1=0;usb2=0;usb3=0;
        case(player) 0:usb0=value;1:usb1=value;2:usb2=value;3:usb3=value;endcase
    endtask
    initial begin
        // Independent golden keypad layout for USB bits5..28.
        cols[0]=6;rows[0]=5;cols[1]=7;rows[1]=4;cols[2]=6;rows[2]=4;cols[3]=5;rows[3]=4;
        cols[4]=7;rows[4]=3;cols[5]=6;rows[5]=3;cols[6]=5;rows[6]=3;
        cols[7]=7;rows[7]=2;cols[8]=6;rows[8]=2;cols[9]=5;rows[9]=2;cols[10]=5;rows[10]=1;
        cols[11]=7;rows[11]=0;cols[12]=7;rows[12]=5;cols[13]=4;rows[13]=4;
        cols[14]=4;rows[14]=3;cols[15]=4;rows[15]=2;cols[16]=4;rows[16]=1;
        cols[17]=4;rows[17]=5;cols[18]=5;rows[18]=5;cols[19]=7;rows[19]=1;
        cols[20]=6;rows[20]=1;cols[21]=6;rows[21]=0;cols[22]=5;rows[22]=0;cols[23]=4;rows[23]=0;
        scans[0]='h16;scans[1]='h1e;scans[2]='h26;scans[3]='h25;scans[4]='h2e;scans[5]='h36;
        scans[6]='h3d;scans[7]='h3e;scans[8]='h46;scans[9]='h45;scans[10]='h79;scans[11]='h7b;
        scans[12]='h7c;scans[13]='h4a;scans[14]='h55;scans[15]='h29;scans[16]='h5a;scans[17]='h66;
        for(integer k=0;k<18;k=k+1) begin
            case(k)
            0,1,2,3,4,5,6,7,8: begin keycols[k]=cols[k+1];keyrows[k]=rows[k+1];end
            9:begin keycols[k]=6;keyrows[k]=5;end
            10,11,12,13,14:begin keycols[k]=cols[k+3];keyrows[k]=rows[k+3];end
            15:begin keycols[k]=5;keyrows[k]=1;end
            16:begin keycols[k]=7;keyrows[k]=0;end
            17:begin keycols[k]=7;keyrows[k]=5;end
            endcase
        end
        tick();reset=0;tick();
        if(!dut.llapi_selected || dut.llapi_input_0!==0 || dut.llapi_input_1!==0 || connected!==0 ||
           composed0!==0 || composed1!==0 || buttons!==0 || guide!==4'b0101 || mask!==16'h000a)
            $fatal(1,"Default-on profile or disconnected neutral state");
        if(dut.llapi_bridge.port[0].source_reset || dut.llapi_bridge.port[1].source_reset)
            $fatal(1,"Default status zero did not enable both engines");
        status[23:20]=4'hf;tick();
        if(user_out!==7'h7f || guide!==0 || dut.llapi_selected) $fatal(1,"Both USB selections do not release USER port");
        for(integer swap=0;swap<2;swap=swap+1) begin
            status[7]=swap;
            for(integer player=0;player<4;player=player+1)
            for(integer bitn=0;bitn<32;bitn=bitn+1) begin
                set_usb(player,32'b1<<bitn);
                for(integer column=0;column<8;column=column+1) begin
                    col_select=1<<column;tick();wanted=0;
                    if(bitn<5 && column==(player<2 ? player^swap : player)) wanted=1<<(bitn<4?3-bitn:4);
                    if(bitn>=5 && bitn<=28 && column==cols[bitn-5]) wanted=1<<rows[bitn-5];
                    if(row_data!==wanted) $fatal(1,"Native matrix swap%0d player%0d bit%0d col%0d got%h wanted%h",swap,player,bitn,column,row_data,wanted);
                    if(composed0!==usb0 || composed1!==usb1 || game0!==(swap?usb1:usb0) || game1!==(swap?usb0:usb1))
                        $fatal(1,"USB word truncated or native swap changed");
                    checks=checks+1;
                end
            end
        end
        set_usb(0,0);status[7]=0;
        for(integer key=0;key<18;key=key+1) begin
            ps2_key={1'b0,1'b1,1'b0,scans[key]};
            for(integer column=0;column<8;column=column+1) begin
                col_select=1<<column;tick();wanted=column==keycols[key] ? 1<<keyrows[key] : 0;
                if(row_data!==wanted) $fatal(1,"Native keyboard make key%0d col%0d",key,column);
                checks=checks+1;
            end
            ps2_key[9]=0;col_select=8'hff;tick();
            if(row_data!==0) $fatal(1,"Native keyboard break");
        end
        ps2_key=0;
        // All5 upstream paddle choices and both swap values, continuous range.
        for(integer mode=0;mode<5;mode=mode+1)
        for(integer value=0;value<256;value=value+1)
        for(integer swap=0;swap<2;swap=swap+1) begin
            status[19:17]=mode;status[7]=swap;
            pd_0=value;pd_1=255-value;pd_2=value^8'h55;pd_3=value^8'haa;
            la0={pd_1,pd_0};la1={pd_2,pd_1};la2={pd_3,pd_2};la3={pd_0,pd_3};
            ra0={pd_3,pd_2};ra1={pd_0,pd_3};ra2={pd_1,pd_0};ra3={pd_2,pd_1};
            case(mode)
                0:begin w0=pd_0;w1=pd_1;w2=pd_2;w3=pd_3;end
                1:begin w0=axis_to_paddle(la0[7:0]);w1=axis_to_paddle(la1[7:0]);w2=axis_to_paddle(la2[7:0]);w3=axis_to_paddle(la3[7:0]);end
                2:begin w0=axis_to_paddle(la0[15:8]);w1=axis_to_paddle(la1[15:8]);w2=axis_to_paddle(la2[15:8]);w3=axis_to_paddle(la3[15:8]);end
                3:begin w0=axis_to_paddle(ra0[7:0]);w1=axis_to_paddle(ra1[7:0]);w2=axis_to_paddle(ra2[7:0]);w3=axis_to_paddle(ra3[7:0]);end
                4:begin w0=axis_to_paddle(ra0[15:8]);w1=axis_to_paddle(ra1[15:8]);w2=axis_to_paddle(ra2[15:8]);w3=axis_to_paddle(ra3[15:8]);end
            endcase
            #1;
            if(dial0!==(swap?w1:w0) || dial1!==(swap?w0:w1) || dial2!==w2 || dial3!==w3) $fatal(1,"Native continuous paddles/swap");
            for(integer selected=0;selected<16;selected=selected+1) begin
                pot_select=selected;#1;
                wanted=(selected[0]?dial0:8'hff)&(selected[1]?dial1:8'hff)&(selected[2]?dial2:8'hff)&(selected[3]?dial3:8'hff);
                if(pot!==wanted) $fatal(1,"Native four-way wired AND pot selection");
                checks=checks+1;
            end
        end
        en216p=1;#1;if(mask!==16'h0001) $fatal(1,"Native crop menu mask bit changed");
        $display("PASS native routes: %0d checks; status0 defaultLLAPI,4USB players/all32bits,swap,18keyboardkeys,5continuouspaddlemodes,16potselects",checks);
        $finish;
    end
endmodule
