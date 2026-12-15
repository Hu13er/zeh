const std = @import("std");
const Io = std.Io;

const zeh = @import("zeh");

pub fn main(init: std.process.Init) !void {
    const arena = init.arena.allocator();
    const gpa = init.gpa;

    // parse args
    const args = try init.minimal.args.toSlice(arena);
    if (args.len != 2) {
        usage();
        std.process.exit(1);
    }
    const path: []const u8 = @ptrCast(args[1]);

    // read metadata
    const meta = try zeh.media.readMetadata(gpa, init.io, path);
    defer meta.deinit(gpa);
    std.debug.print("codec: {s}\n", .{meta.codec_name});
    std.debug.print("width: {}\n", .{meta.width});
    std.debug.print("height: {}\n", .{meta.height});

    // read frame
    var frame_reader = try zeh.media.FrameReader.spawn(init.io, meta, path);
    defer frame_reader.kill();

    var frame = try frame_reader.readFrame(gpa);
    defer frame.deinit(gpa);

    std.log.debug("read {} pixels.\n", .{frame.pixels.len});
}

fn usage() void {
    std.debug.print("no file input.\n", .{});
    std.debug.print("usage: zeh <filename>\n", .{});
}
