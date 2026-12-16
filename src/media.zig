
const std = @import("std");
const json = std.json;
const mem = std.mem;

const RGB = @import("root.zig").RGB;

pub const Metadata = struct {
    codec_name: []const u8 = "",
    width: u32 = 0,
    height: u32 = 0,

    const Self = @This();
    pub fn deinit(self: *const Self, allocator: mem.Allocator) void {
        allocator.free(self.codec_name);
    }

    pub fn index(self: Self, x: u32, y: u32) usize {
        return @intCast(x + self.width * y);
    }
};

pub const ReadMetadataError = error {
    FFProbeError,
    FFProbeJsonError,
};

pub fn readMetadata(gpa: mem.Allocator, io: std.Io, path: []const u8) !Metadata {
    const result = try std.process.run(gpa, io, .{
        .argv = &.{
            "ffprobe",
            "-v", "error",
            "-select_streams", "v:0",
            "-show_entries", "stream=width,height,codec_name",
            "-of", "json",
            path,
        },
    });
    defer gpa.free(result.stdout);
    defer gpa.free(result.stderr);

    if (result.term.exited != 0)
        return ReadMetadataError.FFProbeError;


    const parsed = try json.parseFromSlice(json.Value, gpa, result.stdout, .{});
    defer parsed.deinit();


    const streams = parsed.value.object.get("streams") orelse
        return ReadMetadataError.FFProbeJsonError;

    if (streams.array.items.len == 0)
        return ReadMetadataError.FFProbeJsonError;

    const meta_value = streams.array.items[0];
    const meta_parsed = try json.parseFromValue(Metadata, gpa, meta_value, .{});
    defer meta_parsed.deinit();

    var meta_owned = meta_parsed.value;
    meta_owned.codec_name = try gpa.dupe(u8, meta_parsed.value.codec_name);

    return meta_owned;
}

pub const ReadFrameError = error{
    TruncatedFrame,
};

pub const FrameBuffer = struct {
    pixels: []RGB,

    pub fn init(gpa: mem.Allocator, width: u32, height: u32) !FrameBuffer {
        const pixels = try gpa.alloc(RGB, @intCast(width * height));
        return .{ .pixels = pixels };
    }

    pub fn deinit(self: *const @This(), gpa: mem.Allocator) void {
        gpa.free(self.pixels);
    }

};

pub const FFmpeg = struct {
    metadata: Metadata,
    child: std.process.Child,
    io: std.Io,

    const Self = @This();

    pub const Options = struct {
        fps: u8 = 20,
        audio: bool = false,
    };

    pub fn spawn(io: std.Io, metadata: Metadata, path: []const u8, opts: Options) !Self {
        var args_buffer: [32][]const u8 = undefined;
        var args = std.ArrayList([]const u8).initBuffer(&args_buffer);

        var fps_buffer: [32]u8 = undefined;
        const fps = std.mem.print(&fps_buffer, "fps={d}", .{opts.fps}) catch unreachable;

        args.appendSliceAssumeCapacity(&.{
                    "ffmpeg",
                    "-hide_banner",
                    "-loglevel", "error",
                    "-re",
                    "-i", path,
                    "-map", "0:v:0",
                    "-an",
                    "-vf", fps,
                    "-pix_fmt", "rgb24",
                    "-f", "rawvideo",
                    "pipe:1",
        });
        if (opts.audio) {
            args.appendSliceAssumeCapacity(&.{
                "-map", "0:a:0",
                "-f", "alsa", "default",
            });
        }

        return .{
            .metadata = metadata,
            .child = try std.process.spawn(io, .{
                .argv = args.items,
                .stdout = .pipe,
                .stderr = .inherit,
            }),
            .io = io,
        };
    }

    pub fn readFrame(self: *Self, frame: *FrameBuffer) !bool {
        const buffer = std.mem.sliceAsBytes(frame.pixels);
        var pipe_buffer: [4096]u8 = undefined;
        var reader = self.child.stdout.?.readerStreaming(
            self.io,
            &pipe_buffer,
        );
        const stream = &reader.interface;
        // try stream.readSliceAll(buffer);
        const n = try stream.readSliceShort(buffer);
        if (n == 0)
            return false;
        if (n < buffer.len)
            return ReadFrameError.TruncatedFrame;
        return true;
    }

    pub fn kill(self: *Self) void {
        self.child.kill(self.io);
    }
};
