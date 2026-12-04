// SPDX-License-Identifier: GPL-2.0-or-later
// Two LLAPI ports; native USB players3/4 and keyboard/keypad never enter here.
// A complete raw report crosses atomically and is decoded in the core domain.
module astrocade_llapi_bridge (
    input wire clk_50, clk_core,
    input wire reset, osd_open, vblank,
    input wire [1:0] profile_0, profile_1,
    input wire [6:0] user_in,
    output wire [6:0] user_out,
    input wire [31:0] usb0, usb1,
    input wire [7:0] usb_dial0, usb_dial1,
    output wire [31:0] joystick0, joystick1,
    output wire [7:0] dial0, dial1,
    output wire osd_chord,
    output wire [1:0] connected,
    output wire [3:0] guide_state
);
    wire [1:0] latch_out, data_out, core_osd;
    wire [31:0] composed [0:1];
    wire [7:0] composed_dial [0:1];
    // The sole top-level mux releases all pins when both selections are USB.
    assign user_out = {1'b1, data_out[1], latch_out[1], 1'b1,
                       osd_open, data_out[0], latch_out[0]};
    assign joystick0 = composed[0];
    assign joystick1 = composed[1];
    assign dial0 = composed_dial[0];
    assign dial1 = composed_dial[1];
    assign osd_chord = |core_osd;

    genvar p;
    generate for (p = 0; p < 2; p = p + 1) begin : port
        wire [1:0] selection = p == 0 ? profile_0 : profile_1;
        wire selected = selection != 2'd3;
        wire reset_request = reset || osd_open || !selected;
        (* async_reg = "true" *) reg [1:0] source_reset = 2'b11;
        (* async_reg = "true" *) reg [1:0] core_reset = 2'b11;
        always @(posedge clk_50 or posedge reset_request)
            if (reset_request) source_reset <= 2'b11;
            else source_reset <= {source_reset[0], 1'b0};
        always @(posedge clk_core or posedge reset_request)
            if (reset_request) core_reset <= 2'b11;
            else core_reset <= {core_reset[0], 1'b0};

        (* async_reg = "true" *) reg vblank_meta, vblank_sync;
        always @(posedge clk_50 or posedge source_reset[1])
            if (source_reset[1]) begin vblank_meta <= 0; vblank_sync <= 0; end
            else begin vblank_meta <= vblank; vblank_sync <= vblank_meta; end

        wire [31:0] raw_buttons;
        wire [71:0] raw_analog;
        wire [7:0] raw_type;
        wire report_valid, report_update, core_valid, supported;
        wire [29:0] core_sample;
        wire [4:0] mapped;
        wire [7:0] mapped_dial;
        wire mapped_osd, dial_owned;
        wire [31:0] usb = p == 0 ? usb0 : usb1;
        wire [7:0] usb_dial = p == 0 ? usb_dial0 : usb_dial1;
        llapi_controller_port #(.EXTENDED_POLL_ACK(p == 0)) driver (
            .CLK_50M(clk_50), .ENABLE(!source_reset[1]), .LLAPI_SYNC(vblank_sync),
            .IO_LATCH_IN(user_in[p*4]), .IO_LATCH_OUT(latch_out[p]),
            .IO_DATA_IN(user_in[p*4+1]), .IO_DATA_OUT(data_out[p]),
            .LLAPI_BUTTONS(raw_buttons), .LLAPI_ANALOG(raw_analog),
            .LLAPI_TYPE(raw_type), .LLAPI_EN(), .LLAPI_MODES(),
            .LLAPI_VALID(report_valid), .LLAPI_UPDATE(report_update)
        );
        // Exactly30 consumed bits: ID8, trigger1, Start1, HAT4, mainX8, dial8.
        llapi_snapshot_cdc #(.WIDTH(30)) mailbox (
            .src_clk(clk_50), .src_reset(source_reset[1]),
            .src_valid(report_valid), .src_update(report_update),
            .src_data({raw_type, raw_buttons[0], raw_buttons[5],
                       raw_buttons[27:24], raw_analog[7:0], raw_analog[63:56]}),
            .dst_clk(clk_core), .dst_reset(core_reset[1]),
            .dst_valid(core_valid), .dst_update(), .dst_data(core_sample)
        );
        astrocade_llapi_profile profile (
            .profile(selection), .controller_type(core_sample[29:22]),
            .trigger(core_sample[21]), .start_button(core_sample[20]),
            .directions(core_sample[19:16]), .main_x(core_sample[15:8]),
            .native_dial(core_sample[7:0]), .joystick(mapped), .dial(mapped_dial),
            .dial_owned(dial_owned), .supported(supported), .osd_chord(mapped_osd)
        );
        assign connected[p] = core_valid && !core_reset[1] && supported;
        // Keypad/operator bits5..31 always come from the unchanged USB path.
        // Missing, mismatched or disconnected reports restore the full USB word.
        assign composed[p] = connected[p] ? {usb[31:5], mapped} : usb;
        assign composed_dial[p] = connected[p] && dial_owned ? mapped_dial : usb_dial;
        assign core_osd[p] = connected[p] && mapped_osd;

        // Freeze the last observation before OSD disables the serial engines.
        // The Guide observes identity; it does not write the manual profile.
        reg [1:0] last_report_kind = 2'd1;
        always @(posedge clk_core or posedge reset)
            if (reset) last_report_kind <= 2'd1;
            else if (!selected) last_report_kind <= 2'd1;
            else if (!osd_open) last_report_kind <= core_valid && !core_reset[1]
                ? (core_sample[29:22] == 8'd42 ? 2'd2 : 2'd3) : 2'd1;
        assign guide_state[p*2 +: 2] = selected ? last_report_kind : 2'd0;
    end endgenerate
endmodule
