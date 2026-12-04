// FPGA Videopac
//-----------------------------------------------------------------------------
//
// Copyright (c) 2007, Arnim Laeuger (arnim.laeuger@gmx.net)
//
// All rights reserved
//
// Redistribution and use in source and synthezised forms, with or without
// modification, are permitted provided that the following conditions are met:
//
// Redistributions of source code must retain the above copyright notice,
// this list of conditions and the following disclaimer.
//
// Redistributions in synthesized form must reproduce the above copyright
// notice, this list of conditions and the following disclaimer in the
// documentation and/or other materials provided with the distribution.
//
// Neither the name of the author nor the names of other contributors may
// be used to endorse or promote products derived from this software without
// specific prior written permission.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
// AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO,
// THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR
// PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE AUTHOR OR CONTRIBUTORS BE
// LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
// CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
// SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
// INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN
// CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
// ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
// POSSIBILITY OF SUCH DAMAGE.
//
// Please report bugs to the author, but before you do so, please
// make sure that this is not a derivative work and that
// you have the latest version of this file.
//
// Based off MiST port by wsoltys in 2014.
//
// Adapted for MiSTer by Kitrinx in 2018

module emu
(
	`include "sys/emu_ports.vh"
);

assign ADC_BUS  = 'Z;
wire [6:0] llapi_user_out;
wire [1:0] llapi_input_0 = status[21:20];
wire [1:0] llapi_input_1 = status[23:22];
wire llapi_selected = llapi_input_0 != 2'd3 || llapi_input_1 != 2'd3;
wire llapi_osd;
wire [1:0] llapi_connected;
wire [3:0] llapi_guide_state;
assign USER_OUT = llapi_selected ? llapi_user_out : 7'h7f;
assign {UART_RTS, UART_TXD, UART_DTR} = 0;
assign {SD_SCK, SD_MOSI, SD_CS} = 'Z;
assign {SDRAM_DQ, SDRAM_A, SDRAM_BA, SDRAM_CKE, SDRAM_CLK, SDRAM_DQML, SDRAM_DQMH, SDRAM_nWE, SDRAM_nCAS, SDRAM_nRAS, SDRAM_nCS} = 'Z;
assign {DDRAM_CLK, DDRAM_BURSTCNT, DDRAM_ADDR, DDRAM_DIN, DDRAM_BE, DDRAM_RD, DDRAM_WE} = 0;
assign {SD_SCK, SD_MOSI, SD_CS} = 'Z;

assign AUDIO_S   = 0;
assign AUDIO_MIX = 0;

assign LED_USER  = ioctl_download;
assign LED_DISK  = 0;
assign LED_POWER = 0;
assign BUTTONS   = {1'b0, llapi_osd};
assign VGA_SCALER= 0;
assign VGA_DISABLE = 0;
assign HDMI_FREEZE = 0;
assign HDMI_BLACKOUT = 0;
assign HDMI_BOB_DEINT = 0;

reg en216p;
always @(posedge CLK_VIDEO) begin
	en216p <= ((HDMI_WIDTH == 1920) && (HDMI_HEIGHT == 1080) && !forced_scandoubler && !scale);
end

wire [1:0] ar = status[13:12];
wire vcrop_en = status[16];
wire vga_de;
video_freak video_freak
(
	.*,
	.VGA_DE_IN(vga_de),

	.ARX((!ar) ? 12'd4 : (ar - 1'd1)),
	.ARY((!ar) ? 12'd3 : 12'd0),
	.CROP_SIZE((en216p & vcrop_en) ? 10'd216 : 10'd0),
	.CROP_OFF(-5'd8),
	.SCALE(status[15:14])
);


////////////////////////////  HPS I/O  //////////////////////////////////


`include "build_id.v"
parameter CONF_STR = {
	"Astrocade;;",
	"-,LLAPI 1.2 - Default On;",
	"P1,Controller Inputs;",
	"P1O[21:20],P1 Input,Bally LLAPI,Analog raw LLAPI,Digital raw LLAPI,USB;",
	"P1O[23:22],P2 Input,Bally LLAPI,Analog raw LLAPI,Digital raw LLAPI,USB;",
	"P1-,Select the connected controller;",
	"P1-,Detection does not select a profile;",
	"P2,Controller Guide;",
	"P2-,Sampled before OSD opened:;",
	"H1H2P2-,P1: USB selected;",
	"h1H2P2-,P1: No LLAPI report;",
	"H1h2P2-,P1: Bally ID42;",
	"h1h2P2-,P1: Other LLAPI;",
	"H3H4P2-,P2: USB selected;",
	"h3H4P2-,P2: No LLAPI report;",
	"H3h4P2-,P2: Bally ID42;",
	"h3h4P2-,P2: Other LLAPI;",
	"P2-,Profiles are selected manually;",
	"P2-,Bally dial uses its native channel;",
	"P2-,Analog raw maps main X to dial;",
	"P2-,Digital raw keeps USB paddle;",
	"P2-,USB keyboard opens the menu;",
	"-;",
	"F,BIN;",
	"-;",
	"OCD,Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"O9B,Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"-;",
	"d0OG,Vertical Crop,No,Yes;",
	"OEF,Scale,Normal,V-Integer,Narrower HV-Integer,Wider HV-Integer;",
	"-;",
	"OHJ,Paddle,Native Paddle,Left Stick X,Left Stick Y,Right Stick X,Right Stick Y;",
	"O7,Swap Joysticks,No,Yes;",
	"-;",
	"R0,Reset;",
	"J1,Fire,0,1,2,3,4,5,6,7,8,9,CH,C,CE,Plus,Minus,Mul,Div,=,.,MR,MS,Prev,Next,%;",
	"V,v",`BUILD_DATE
};

wire  [1:0] buttons;
wire [31:0] status;
wire        forced_scandoubler;
wire [21:0] gamma_bus;

wire        ioctl_download;
wire [24:0] ioctl_addr;
wire  [7:0] ioctl_dout;
wire        ioctl_wr;

wire [31:0] joystick_0,joystick_1,joyc,joyd;
wire [15:0] joystick_la0,joystick_la1,joystick_la2,joystick_la3;
wire [15:0] joystick_ra0,joystick_ra1,joystick_ra2,joystick_ra3;
wire  [7:0] pd_0,pd_1,pd_2,pd_3;
wire [24:0] ps2_mouse;
wire  [7:0] ioctl_index;

hps_io #(.CONF_STR(CONF_STR)) hps_io
(
	.clk_sys(clk_sys),
	.HPS_BUS(HPS_BUS),

	.ioctl_download(ioctl_download),
	.ioctl_wr(ioctl_wr),
	.ioctl_addr(ioctl_addr),
	.ioctl_dout(ioctl_dout),
	.ioctl_index(ioctl_index),

	.forced_scandoubler(forced_scandoubler),
	.gamma_bus(gamma_bus),

	.buttons(buttons),
	.status(status),
	.status_menumask({11'd0, llapi_guide_state, en216p}),

	.joystick_0(joystick_0),
	.joystick_1(joystick_1),
	.joystick_2(joyc),
	.joystick_3(joyd),
	
	.joystick_l_analog_0(joystick_la0),
	.joystick_l_analog_1(joystick_la1),
	.joystick_l_analog_2(joystick_la2),
	.joystick_l_analog_3(joystick_la3),
	
	.joystick_r_analog_0(joystick_ra0),
	.joystick_r_analog_1(joystick_ra1),
	.joystick_r_analog_2(joystick_ra2),
	.joystick_r_analog_3(joystick_ra3),

	.paddle_0(pd_0),
	.paddle_1(pd_1),
	.paddle_2(pd_2),
	.paddle_3(pd_3),

	.ps2_key(ps2_key)
);

///////////////////////  LLAPI INPUTS  //////////////////////////////////
wire [31:0] llapi_joystick0, llapi_joystick1;
wire [7:0] llapi_dial0, llapi_dial1;
astrocade_llapi_bridge llapi_bridge (
    .clk_50(CLK_50M), .clk_core(clk_sys), .reset(reset),
    .osd_open(OSD_STATUS), .vblank(VBlank),
    .profile_0(llapi_input_0), .profile_1(llapi_input_1),
    .user_in(USER_IN), .user_out(llapi_user_out),
    .usb0(joystick_0), .usb1(joystick_1), .usb_dial0(pd0), .usb_dial1(pd1),
    .joystick0(llapi_joystick0), .joystick1(llapi_joystick1),
    .dial0(llapi_dial0), .dial1(llapi_dial1),
    .osd_chord(llapi_osd), .connected(llapi_connected), .guide_state(llapi_guide_state)
);

wire       joy_swap = status[7];

wire [31:0] joya = joy_swap ? llapi_joystick1 : llapi_joystick0;
wire [31:0] joyb = joy_swap ? llapi_joystick0 : llapi_joystick1;

wire  [7:0] pd0,pd1,pd2,pd3;

always_comb begin
	case(status[19:17])
		1: begin
			pd0 = {joystick_la0[7], ~joystick_la0[6:0]};
			pd1 = {joystick_la1[7], ~joystick_la1[6:0]};
			pd2 = {joystick_la2[7], ~joystick_la2[6:0]};
			pd3 = {joystick_la3[7], ~joystick_la3[6:0]};
		end
	
		2: begin
			pd0 = {joystick_la0[15], ~joystick_la0[14:8]};
			pd1 = {joystick_la1[15], ~joystick_la1[14:8]};
			pd2 = {joystick_la2[15], ~joystick_la2[14:8]};
			pd3 = {joystick_la3[15], ~joystick_la3[14:8]};
		end

		3: begin
			pd0 = {joystick_ra0[7], ~joystick_ra0[6:0]};
			pd1 = {joystick_ra1[7], ~joystick_ra1[6:0]};
			pd2 = {joystick_ra2[7], ~joystick_ra2[6:0]};
			pd3 = {joystick_ra3[7], ~joystick_ra3[6:0]};
		end
	
		4: begin
			pd0 = {joystick_ra0[15], ~joystick_ra0[14:8]};
			pd1 = {joystick_ra1[15], ~joystick_ra1[14:8]};
			pd2 = {joystick_ra2[15], ~joystick_ra2[14:8]};
			pd3 = {joystick_ra3[15], ~joystick_ra3[14:8]};
		end

		default: begin
			pd0 = pd_0;
			pd1 = pd_1;
			pd2 = pd_2;
			pd3 = pd_3;
		end
	endcase
end

wire  [7:0] pda  = joy_swap ? llapi_dial1 : llapi_dial0;
wire  [7:0] pdb  = joy_swap ? llapi_dial0 : llapi_dial1;
wire  [7:0] pdc  = pd2;
wire  [7:0] pdd  = pd3;

///////////////////////  CLOCK/RESET  ///////////////////////////////////

// The original uses a 7.159090 MHz clock
// give us 14.2857MHz (7.1428)

wire clk_sys;

pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),
	.outclk_1(CLK_VIDEO)
);

reg [1:0] clk_cpu_ct;

always @(posedge clk_sys or posedge reset) begin
	if (reset)
		clk_cpu_ct <= 2'd0;
	else
		clk_cpu_ct <= clk_cpu_ct + 2'd1;
end

wire clk_cpu_en = clk_cpu_ct[0];

wire reset = RESET | buttons[1] | status[0] | ioctl_download;

////////////////////////////  SYSTEM  ///////////////////////////////////

BALLY bally
(
	// Audio
	.O_AUDIO        (audio), //    : out   std_logic_vector(7 downto 0);

	// Video
	.O_VIDEO_R      (R), //    : out   std_logic_vector(3 downto 0);
	.O_VIDEO_G      (G), //    : out   std_logic_vector(3 downto 0);
	.O_VIDEO_B      (B), //    : out   std_logic_vector(3 downto 0);
	.O_CE_PIX       (),
	.O_HBLANK_V     (),
	.O_VBLANK_V     (),
	.O_HSYNC        (hs), //    : out   std_logic;
	.O_VSYNC        (vs), //    : out   std_logic;
	.O_COMP_SYNC_L  (), //    : out   std_logic;
	.O_FPSYNC       (), //    : out   std_logic;

	// Cart
	.O_CAS_ADDR     (cart_addr), //    : out   std_logic_vector(12 downto 0);
	.O_CAS_DATA     (cart_di), //    : out   std_logic_vector( 7 downto 0);
	.I_CAS_DATA     (cart_do), //    : in    std_logic_vector( 7 downto 0);
	.O_CAS_CS_L     (cart_rd), //    : out   std_logic;

	// BIOS
	.O_BIOS_ADDR    (bios_addr),
	.O_BIOS_CS_L    (bios_rd),
	.I_BIOS_DATA    (bios_do),

	// Expansion cart
	.O_EXP_ADDR     (), //    : out   std_logic_vector(15 downto 0);
	.O_EXP_DATA     (8'hFF), //    : out   std_logic_vector( 7 downto 0);
	.I_EXP_DATA     (), //    : in    std_logic_vector( 7 downto 0);
	.I_EXP_OE_L     (1'b1), //    : in    std_logic; -- expansion slot driving data bus
	.O_EXP_M1_L     (), //    : out   std_logic;
	.O_EXP_MREQ_L   (), //    : out   std_logic;
	.O_EXP_IORQ_L   (), //    : out   std_logic;
	.O_EXP_WR_L     (), //    : out   std_logic;
	.O_EXP_RD_L     (), //    : out   std_logic;

	// Input
	.O_SWITCH_COL   (col_select), //    : out   std_logic_vector(7 downto 0);
	.I_SWITCH_ROW   (row_data), //    : in    std_logic_vector(7 downto 0);
	.O_POT          (pot_select),
	.I_POT          (pot_data),

	// System
	.I_RESET_L      (~reset), //    : in    std_logic;
	.ENA            (clk_cpu_en), //    : in    std_logic;
	.CLK            (clk_sys) //    : in    std_logic
);


////////////////////////////  SOUND  ////////////////////////////////////

wire [7:0] audio;
wire cart_wr_n;
wire [7:0] cart_di;

wire [15:0] audio_out = {audio, audio};

assign AUDIO_L = audio_out;
assign AUDIO_R = audio_out;


////////////////////////////  VIDEO  ////////////////////////////////////


wire [3:0] R, G, B;
wire hs,vs;

reg  HSync;
reg  VSync;
wire VBlank = ((vsync_ct < 25) || (vsync_ct > 254));
wire HBlank = ((hsync_ct >= 214) || (hsync_ct < 34));

assign VGA_SL = sl[1:0];
assign VGA_F1 = 0;

//actual: 0-225, 0-238
//quoted: 160/320, 102/204
wire [2:0] scale = status[11:9];
wire [2:0] sl = scale ? scale - 1'd1 : 3'd0;

reg [15:0] vsync_ct;
reg [15:0] hsync_ct;

reg ce_pix;
always @(posedge CLK_VIDEO) begin
	reg [3:0] pix;
	
	pix <= pix + 1'd1;

	ce_pix <= 0;
	if(&pix) begin
		hsync_ct <= hsync_ct + 1'd1;
		ce_pix <= 1;

		HSync <= hs;
		if (~HSync & hs) begin
			vsync_ct <= vsync_ct + 1'd1;
			hsync_ct <= 0;
			VSync <= vs;
			if (~VSync & vs) vsync_ct <= 0;
		end
	end
end


video_mixer #(455, 1, 1) video_mixer
(
	.*,
	.freeze_sync(),
	.scandoubler(scale || forced_scandoubler),
	.hq2x(scale==1),
	.VGA_DE(vga_de)
);


////////////////////////////  INPUT  ////////////////////////////////////

wire [10:0] ps2_key;
wire  [7:0] col_select;
wire  [7:0] row_data;
wire  [3:0] pot_select;

wire [7:0] pot_data = 
   (pot_select[0] ? pda : 8'hFF) & 
   (pot_select[1] ? pdb : 8'hFF) & 
   (pot_select[2] ? pdc : 8'hFF) & 
   (pot_select[3] ? pdd : 8'hFF);

bally_input bally_input (.*);

////////////////////////////  MEMORY  ///////////////////////////////////


wire [12:0] cart_addr;
wire [7:0] cart_do;
wire cart_rd;

wire [12:0] bios_addr;
wire [7:0] bios_do;
wire bios_rd;

wire cart_bank_0;
wire cart_bank_1;
wire cart_rd_n;
reg [15:0] cart_size;

dpram #(13) rom
(
	.clock(clk_sys),
	.address_a(ioctl_download ? ioctl_addr[12:0] : cart_addr),
	.data_a(ioctl_dout),
	.wren_a(ioctl_wr && (ioctl_index == 8'd1)),
	.q_a(cart_do)
);

dpram #(13) bios
(
	.clock(clk_sys),
	.address_a(ioctl_download ? ioctl_addr[12:0] : bios_addr),
	.data_a(ioctl_dout),
	.wren_a(ioctl_wr && (ioctl_index == 8'd0)),
	.q_a(bios_do)
);


endmodule