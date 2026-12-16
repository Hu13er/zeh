const std = @import("std");
const mem = std.mem;


const media = @import("media.zig");
const RGB = @import("root.zig").RGB;

pub const Window = struct {
    row: u32,
    col: u32,

    const Self = @This();

    pub fn index(self: Self, i: u32, j: u32) usize {
        return @intCast(i + self.col * j);
    }
};

pub const Ascii = struct {
    char: u8,
    rgb: RGB,
};

pub const AsciiBuffer = struct {
    pixels: []Ascii,

    const Self = @This();

    pub fn init(gpa: mem.Allocator, window: Window) !Self {
        const pixels = try gpa.alloc(Ascii, window.col * window.row);
        return .{ .pixels = pixels };
    }

    pub fn deinit(self: *const @This(), gpa: mem.Allocator) void {
        gpa.free(self.pixels);
    }
};

pub const AsciiRenderer = struct {
    window: Window,
    meta: media.Metadata,
    charset: []const u8,

    const Self = @This();

    pub fn render(self: *const Self, buffer: *AsciiBuffer, frame: media.FrameBuffer) !void {
        const box_width = self.meta.width / self.window.col;
        const box_height = self.meta.height / self.window.row;

        for (0..self.window.col) |i| {
            for (0..self.window.row) |j| {
                var sum: struct {
                    r: u32 = 0,
                    g: u32 = 0,
                    b: u32 = 0,
                    gray: u32 = 0,
                    count: u32 = 0
                } = .{};
                for (i*box_width..(i+1)*box_width) |x| {
                    for (j*box_height..(j+1)*box_height) |y| {
                        const idx = self.meta.index(@intCast(x), @intCast(y));
                        const v = frame.pixels[idx];
                        sum.r += v.r;
                        sum.g += v.g;
                        sum.b += v.b;
                        sum.gray += blk: {
                            var g: f32 = 0;
                            g += @as(f32, @floatFromInt(v.r)) * 0.299;
                            g += @as(f32, @floatFromInt(v.g)) * 0.587;
                            g += @as(f32, @floatFromInt(v.b)) * 0.114;
                            break :blk @intFromFloat(g);
                        };
                        sum.count += 1;
                    }
                }
                if (sum.count == 0)
                    break;
                const idx = self.window.index(@intCast(i), @intCast(j));
                buffer.pixels[idx].char = self.inkAscii(sum.gray / sum.count);
                buffer.pixels[idx].rgb = .{
                    .r = @intCast(sum.r / sum.count),
                    .g = @intCast(sum.g / sum.count),
                    .b = @intCast(sum.b / sum.count),
                };
            }
        }
    }

    fn inkAscii(self: *const Self, avg: u32) u8 {
        std.debug.assert(avg <= 255);
        const p = @as(f32, @floatFromInt(avg)) / 255.0;
        const idx = @as(usize, @intFromFloat(p * @as(f32, @floatFromInt(self.charset.len-1))));
        return self.charset[idx];
    }
};

