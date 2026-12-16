# zeh

![Project Preview](images/cat.png)

**A terminal-based image and video player that turns pixels into ASCII art.**

`zeh` is a small command-line program written in Zig that renders images and videos directly in your terminal using ASCII characters and ANSI truecolor.

## Requirements

- [Zig](https://ziglang.org/) 0.17
- [FFmpeg](https://ffmpeg.org/)
- A terminal with ANSI truecolor support.
- An audio output backend supported by your FFmpeg installation (for audio playback).

## Installation

Clone the repository:

```bash
git clone https://github.com/Hu13er/zeh.git
cd zeh
```

Build:

```bash
zig build -Doptimize=ReleaseFast
```

The executable will be available at:

```bash
zig-out/bin/zeh
```

You can also run it directly:

```bash
zig build run -Doptimize=ReleaseFast -- input.mp4
```

## Usage

```bash
zeh [OPTIONS] <filename>
```

### Options

| Option | Description |
|---|---|
| `-a`, `--audio` | Enable audio playback |
| `--fps <N>` | Set playback FPS |
| `-f`, `--fragment <N>` | Set ASCII fragment value |
| `--charset <STR>` | Set a custom ASCII character set |
| `-h`, `--help` | Display help information |

### Examples

Play an image:

```bash
zeh image.jpg
```

Play a video:

```bash
zeh video.mp4
```

Enable audio:

```bash
zeh --audio video.mp4
```

Set playback FPS:

```bash
zeh --fps 30 video.mp4
```

Customize the ASCII character set:

```bash
zeh --charset " .'`^,:;+=*#@" image.jpg
```

## How it works

`zeh` uses FFmpeg and FFprobe to decode media.

The general pipeline looks like this:

```text
Image / Video
      |
      v
   FFmpeg
      |
      v
  RGB24 pixels
      |
      v
 Brightness calculation
      |
      v
 ASCII character mapping
      |
      v
 ANSI truecolor rendering
      |
      v
   Terminal
```

Video frames are read continuously through a pipe, without writing decoded frames to disk.

## Built with

- **Zig** — Main programming language.
- **FFmpeg** — Media decoding and audio playback.
- **FFprobe** — Media metadata extraction.


---

_to yas_
