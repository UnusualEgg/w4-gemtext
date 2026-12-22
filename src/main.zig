const std = @import("std");
const w4 = @import("wasm4.zig");
const gemtext = @import("gemtext");
const file = @embedFile("hello.gemtext");

const smiley = [8]u8{
    0b11000011,
    0b10000001,
    0b00100100,
    0b00100100,
    0b00000000,
    0b00100100,
    0b10011001,
    0b11000011,
};
var buf: [2048]u8 = undefined;
var fba = std.heap.FixedBufferAllocator.init(&buf);
var global_err: ?anyerror = null;
var doc: gemtext.Document = undefined;
var y_off: i32 = 0;
var x_off: i32 = 0;
export fn start() void {
    const alloc = fba.allocator();
    var reader = std.Io.Reader.fixed(file);
    doc = gemtext.Document.parse(alloc, &reader) catch |e| {
        global_err = e;
        return;
    };
}

export fn update() void {
    if (global_err) |err| {
        w4.DRAW_COLORS.* = 4;
        w4.text(@errorName(err), 0, 0);
        return;
    }
    if (w4.GAMEPAD1.* & w4.BUTTON_DOWN != 0) y_off -= 1;
    if (w4.GAMEPAD1.* & w4.BUTTON_UP != 0) y_off += 1;
    if (w4.GAMEPAD1.* & w4.BUTTON_RIGHT != 0) x_off -= 1;
    if (w4.GAMEPAD1.* & w4.BUTTON_LEFT != 0) {
        x_off += 1;
        if (x_off > 0) x_off = 0;
    }
    w4.DRAW_COLORS.* = 2;

    var y: i32 = 0;
    for (doc.fragments.items) |frag| {
        var y_level = y + y_off;
        switch (frag) {
            .empty => {},
            .heading => |heading| {
                w4.text(@tagName(heading.level), 0 + x_off, y_level);
                w4.text(heading.text, @as(i32, @intCast(2 * w4.FONT_SIZE)) + x_off, y_level);
                y += w4.FONT_SIZE;
            },
            .paragraph => |para| {
                w4.text(para, 0 + x_off, y_level);
                y += w4.FONT_SIZE;
            },
            .list => |list| {
                for (list.lines) |line| {
                    const r = w4.FONT_SIZE / 4;
                    w4.oval(@as(i32, @intCast(r)) + x_off, y_level + r, r * 2, r * 2);
                    // w4.text("• ", 0, y_level);
                    w4.text(line, @as(i32, @intCast(2 * w4.FONT_SIZE)) + x_off, y_level);
                    y += w4.FONT_SIZE;
                    y_level = y + y_off;
                }
            },
            .link => |link| {
                const text = if (link.title) |title| title else link.href;
                w4.DRAW_COLORS.* = 4;
                w4.text(text, 0 + x_off, y_level);
                const line_height = y_level + w4.FONT_SIZE - 1;
                w4.line(0 + x_off, line_height, @as(i32, @intCast(text.len)) * w4.FONT_SIZE + x_off, line_height);
                w4.DRAW_COLORS.* = 2;
                y += w4.FONT_SIZE;
            },
            .preformatted => |pref| {
                w4.DRAW_COLORS.* = 0x23;
                for (pref.text.lines) |line| {
                    w4.text(line, 0 + x_off, y_level);
                    y += w4.FONT_SIZE;
                    y_level = y + y_off;
                }
                w4.DRAW_COLORS.* = 2;
            },
            .quote => |quote| {
                w4.DRAW_COLORS.* = 0x43;
                for (quote.lines) |line| {
                    w4.text(line, 0 + x_off, y_level);
                    y += w4.FONT_SIZE;
                    y_level = y + y_off;
                }
                w4.DRAW_COLORS.* = 2;
            },
        }
    }
}
