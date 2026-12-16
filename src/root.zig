const std = @import("std");
const Io = std.Io;

pub const media = @import("media.zig");
pub const ascii = @import("ascii.zig");

pub const RGB = extern struct {
    r: u8,
    g: u8,
    b: u8,
};
