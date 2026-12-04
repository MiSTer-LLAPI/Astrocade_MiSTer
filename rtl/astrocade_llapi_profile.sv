// SPDX-License-Identifier: GPL-2.0-or-later
// Manual profiles. IDs validate a native map; they never choose a profile.
// Bally42: trigger=button0, dial=report byte11, directions=report byte12 HAT.
// Sources and the USB/LLAPI byte offset are recorded in llapi/CONTROLLER-MAP.json.
module astrocade_llapi_profile (
    input wire [1:0] profile,
    input wire [7:0] controller_type,
    input wire trigger, start_button,
    input wire [3:0] directions, // U,D,L,R (adapter bits27..24)
    input wire [7:0] main_x, native_dial,
    output reg [4:0] joystick,
    output reg [7:0] dial,
    output reg dial_owned, supported, osd_chord
);
    wire valid_kind = controller_type != 8'h00 && controller_type != 8'hf1 &&
                      controller_type != 8'hfe && controller_type != 8'hff;
    always @* begin
        joystick = 0;
        dial = 8'h80;
        dial_owned = 0;
        supported = 0;
        osd_chord = 0;
        case (profile)
            2'd0: begin // Default-on native Bally profile; retain the full dial range.
                supported = controller_type == 8'd42;
                dial_owned = 1;
                dial = native_dial;
            end
            2'd1: begin // Explicit raw alternative, main X instead of the native dial.
                supported = valid_kind;
                dial_owned = 1;
                // Match upstream Left Stick X after unsigned-to-signed conversion.
                dial = ~main_x;
                osd_chord = trigger && start_button && directions[2];
            end
            2'd2: begin // Digital alternative leaves the native USB paddle route intact.
                supported = valid_kind;
                osd_chord = trigger && start_button && directions[2];
            end
            default: begin end // Explicit USB selection.
        endcase
        if (supported && !osd_chord) joystick = {trigger, directions};
        if (!supported) begin
            joystick = 0;
            dial = 8'h80;
            dial_owned = 0;
            osd_chord = 0;
        end
    end
endmodule
