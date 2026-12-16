const std = @import("std");
const Io = std.Io;

const zeh = @import("zeh");

const fragment = 10;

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

    // setup terminal output
    const window = zeh.ascii.Window{
        .row = meta.height / fragment / 2,
        .col = meta.width / fragment,
    };
    const charset = " .'`^\",-:;~_!|ijlItfr()[]{}1?\\/<>+=" ++
    "vxczuynseaoJCLTYFZ7234567890OQGDBPHKMRNwmqpbhkd" ++
    "*#%&$@";

    // setup frame reader & renderer
    var frame_reader = try zeh.media.FrameReader.spawn(init.io, meta, path);
    defer frame_reader.kill();
    const renderer = zeh.ascii.AsciiRenderer{
        .window = window,
        .meta = meta,
        .charset = charset,
    };

    var frame = try zeh.media.FrameBuffer.init(gpa, meta.width, meta.height);
    defer frame.deinit(gpa);
    var art = try zeh.ascii.AsciiBuffer.init(gpa, window);
    defer art.deinit(gpa);
    while (true) {
        // read frame
        if (!try frame_reader.readFrame(&frame))
            break;

        // render ascii
        try renderer.render(&art, frame);

        // print art
        var stdout_buffer: [4096]u8 = undefined;
        var stdout_writer = std.Io.File.stdout().writer(init.io, &stdout_buffer);
        const stdout = &stdout_writer.interface;

        try stdout.writeAll("\x1b[H");
        for (art.pixels, 0..) |p, i| {
            try stdout.print(
                "\x1b[38;2;{d};{d};{d}m{c}",
                .{ p.rgb.r, p.rgb.g, p.rgb.b, p.char },
            );
            if ((i + 1) % window.col == 0)
                try stdout.writeAll("\x1b[0m\n");
        }
        try stdout.writeAll("\x1b[0m");
        try stdout.flush();
    }
}

fn usage() void {
    std.debug.print("no file input.\n", .{});
    std.debug.print("usage: zeh <filename>\n", .{});
}
