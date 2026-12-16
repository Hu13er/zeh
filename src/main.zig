const std = @import("std");
const Io = std.Io;

const zeh = @import("zeh");

const Config = struct {
    input: []const u8 = "",
    fragment: u8 = 10,
    fps: u8 = 24,
    audio: bool = false,
    charset: []const u8 =
        " .'`^\",-:;~_!|ijlItfr()[]{}1?\\/<>+=" ++
        "vxczuynseaoJCLTYFZ7234567890OQGDBPHKMRNwmqpbhkd" ++
        "*#%&$@",
    help: bool = false,
};

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;

    // parse args
    var config: Config = .{};
    try parseArgs(init, &config);
    if (config.help) {
        usage();
        std.process.exit(0);
    }
    if (config.input.len == 0) {
        usage();
        std.process.exit(1);
    }


    // read metadata
    const meta = try zeh.media.readMetadata(gpa, init.io, config.input);
    defer meta.deinit(gpa);

    // setup terminal output
    const window = zeh.ascii.Window{
        .row = meta.height / config.fragment / 2,
        .col = meta.width / config.fragment,
    };

    // setup frame reader & renderer
    var ffmpeg = try zeh.media.FFmpeg.spawn(
        init.io,
        meta,
        config.input,
        .{ .audio = config.audio, .fps = config.fps },
    );
    defer ffmpeg.kill();
    const renderer = zeh.ascii.AsciiRenderer{
        .window = window,

        .meta = meta,

        .charset = config.charset,

    };

    var frame = try zeh.media.FrameBuffer.init(gpa,
        meta.width,
        meta.height);
    defer frame.deinit(gpa);
    var art = try zeh.ascii.AsciiBuffer.init(gpa,
        window);
    defer art.deinit(gpa);
    while (true) {
        // read frame
        if (!try ffmpeg.readFrame(&frame))
            break;

        // render ascii
        try renderer.render(&art,
            frame);

        // print art
        var stdout_buffer: [4096]u8 = undefined;
        var stdout_writer = std.Io.File.stdout().writer(init.io,
            &stdout_buffer);
        const stdout = &stdout_writer.interface;

        try stdout.writeAll("\x1b[H");
        for (art.pixels,
            0..) |p,
 i| {
     try stdout.print(
         "\x1b[38;2;{d};{d};{d}m{c}",

         .{ p.rgb.r,
             p.rgb.g,
             p.rgb.b,
             p.char },

     );
     if ((i + 1) % window.col == 0)
         try stdout.writeAll("\x1b[0m\n");
 }
        try stdout.writeAll("\x1b[0m");
        try stdout.flush();
    }
}

const ParseError = error{
    UnknownArg,
    InvalidFps,
};

fn parseArgs(init: std.process.Init ,config: *Config) !void {
    var it = init.minimal.args.iterate();

    // skip executable name
    _ = it.next();

    while (it.next()) |arg| {
        if (std.mem.eql(u8, arg, "--audio") or std.mem.eql(u8, arg, "-a")) {
            config.audio = true;
        } else if (std.mem.eql(u8, arg, "--fps")) {
            const fps = it.next() orelse return ParseError.InvalidFps;
            config.fps = std.fmt.parseInt(u8, fps, 10) catch return ParseError.InvalidFps;
        } else if (std.mem.eql(u8, arg, "--fragment") or std.mem.eql(u8, arg, "-f")) {
            const fragment = it.next() orelse return ParseError.InvalidFps;
            config.fragment = std.fmt.parseInt(u8, fragment, 10) catch return ParseError.InvalidFps;
        } else if (std.mem.eql(u8, arg, "--charset")) {
            config.charset = arg;
        } else if (std.mem.eql(u8, arg, "--help") or std.mem.eql(u8, arg, "-h")) {
            config.help = true;
            break;
        } else {
            config.input = arg;
            break;
        }
    }

    std.debug.print("BOOO: {s}\n", .{config.input});
}

fn usage() void {
    std.debug.print(
        \\Usage: zeh [OPTIONS] <filename>
        \\
        \\Options:
        \\  -a, --audio          Enable audio playback
        \\      --fps <N>        Set playback FPS
        \\  -f, --fragment <N>   Set fragment value
        \\      --charset <STR>  Set custom ASCII character set
        \\  -h, --help           Show this help message
        \\
        \\Examples:
        \\  zeh input.mp4
        \\  zeh --audio input.mp4
        \\  zeh --fps 30 --audio input.mp4
        \\  zeh --charset " .'`^,:;+=*#@" input.jpg
        \\
    , .{});
}
