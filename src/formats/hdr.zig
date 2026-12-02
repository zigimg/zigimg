const std = @import("std");
const color = @import("../color.zig");
const FormatInterface = @import("../FormatInterface.zig");
const Image = @import("../Image.zig");
const io = @import("../io.zig");

const MAX_HEADER_LINES = 256;
const MAX_LINE_LEN = 1024;
const MIN_RLE_WIDTH = 8;
const MAX_RLE_WIDTH = 0x7fff;

pub const Header = struct {
    width: usize = 0,
    height: usize = 0,
    exposure: f32 = 1.0,
    flip_y: bool = false,
    flip_x: bool = false,
};

pub const HDR = struct {
    header: Header = .{},

    pub const EncoderOptions = struct {
        /// Whether to use Radiance adaptive RLE scanline encoding when width is in [8, 32767].
        rle: bool = true,
    };

    pub fn formatInterface() FormatInterface {
        return FormatInterface{
            .formatDetect = formatDetect,
            .readImage = readImage,
            .writeImage = writeImage,
        };
    }

    pub fn formatDetect(read_stream: *io.ReadStream) Image.ReadError!bool {
        const reader = read_stream.reader();
        const prefix = reader.peek(6) catch |err| switch (err) {
            error.EndOfStream => return false,
            else => return err,
        };

        if (std.mem.eql(u8, prefix, "#?RGBE")) {
            const with_nl = reader.peek(7) catch |err| switch (err) {
                error.EndOfStream => return false,
                else => return err,
            };
            return with_nl[6] == '\n' or with_nl[6] == '\r';
        }

        if (std.mem.eql(u8, prefix, "#?RADI")) {
            const magic = reader.peek(10) catch |err| switch (err) {
                error.EndOfStream => return false,
                else => return err,
            };
            if (!std.mem.eql(u8, magic, "#?RADIANCE")) return false;
            const with_nl = reader.peek(11) catch |err| switch (err) {
                error.EndOfStream => return false,
                else => return err,
            };
            return with_nl[10] == '\n' or with_nl[10] == '\r';
        }

        return false;
    }

    pub fn readImage(allocator: std.mem.Allocator, read_stream: *io.ReadStream) Image.ReadError!Image {
        var result: Image = .{};
        errdefer result.deinit(allocator);

        var hdr: HDR = .{};
        result.pixels = try hdr.read(allocator, read_stream);
        result.width = hdr.header.width;
        result.height = hdr.header.height;
        return result;
    }

    pub fn writeImage(allocator: std.mem.Allocator, write_stream: *io.WriteStream, image: Image, encoder_options: Image.EncoderOptions) Image.WriteError!void {
        const hdr_options = switch (encoder_options) {
            .hdr => |opts| opts,
            else => EncoderOptions{},
        };

        const hdr: HDR = .{
            .header = .{
                .width = image.width,
                .height = image.height,
            },
        };

        try hdr.write(allocator, write_stream, image.pixels, hdr_options);
    }

    fn readLine(reader: *std.Io.Reader, buf: []u8) Image.ReadError![]const u8 {
        var len: usize = 0;
        while (true) {
            const b = reader.takeByte() catch return Image.ReadError.InvalidData;
            if (b == '\n') {
                if (len > 0 and buf[len - 1] == '\r') {
                    len -= 1;
                }
                return buf[0..len];
            }
            if (len >= buf.len) {
                return Image.ReadError.InvalidData;
            }
            buf[len] = b;
            len += 1;
        }
    }

    fn parseResolutionLine(self: *HDR, line: []const u8) Image.ReadError!void {
        var it = std.mem.tokenizeScalar(u8, line, ' ');
        const y_axis = it.next() orelse return Image.ReadError.InvalidData;
        const y_val_str = it.next() orelse return Image.ReadError.InvalidData;
        const x_axis = it.next() orelse return Image.ReadError.InvalidData;
        const x_val_str = it.next() orelse return Image.ReadError.InvalidData;
        if (it.next() != null) return Image.ReadError.InvalidData;

        if (std.mem.eql(u8, y_axis, "-Y")) {
            self.header.flip_y = false;
        } else if (std.mem.eql(u8, y_axis, "+Y")) {
            self.header.flip_y = true;
        } else {
            return Image.ReadError.Unsupported;
        }

        if (std.mem.eql(u8, x_axis, "+X")) {
            self.header.flip_x = false;
        } else if (std.mem.eql(u8, x_axis, "-X")) {
            self.header.flip_x = true;
        } else {
            return Image.ReadError.Unsupported;
        }

        const height = std.fmt.parseInt(usize, y_val_str, 10) catch return Image.ReadError.InvalidData;
        const width = std.fmt.parseInt(usize, x_val_str, 10) catch return Image.ReadError.InvalidData;
        if (width == 0 or height == 0) {
            return Image.ReadError.InvalidData;
        }

        self.header.width = width;
        self.header.height = height;
    }

    pub fn rgbeToColorf32(rgbe: [4]u8) color.Colorf32 {
        if (rgbe[3] == 0) {
            return color.Colorf32.from.rgb(0.0, 0.0, 0.0);
        }
        const scale = std.math.ldexp(@as(f32, 1.0), @as(i32, rgbe[3]) - (128 + 8));
        return color.Colorf32.from.rgb(
            @as(f32, @floatFromInt(rgbe[0])) * scale,
            @as(f32, @floatFromInt(rgbe[1])) * scale,
            @as(f32, @floatFromInt(rgbe[2])) * scale,
        );
    }

    pub fn colorf32ToRgbe(px: color.Colorf32) [4]u8 {
        const r = @max(px.r, 0.0);
        const g = @max(px.g, 0.0);
        const b = @max(px.b, 0.0);
        const max_val = @max(r, @max(g, b));

        if (!std.math.isFinite(max_val) or max_val < 1e-32) {
            return .{ 0, 0, 0, 0 };
        }

        const decomposed = std.math.frexp(max_val);
        const exp_i32 = decomposed.exponent + 128;
        if (exp_i32 <= 0) {
            return .{ 0, 0, 0, 0 };
        }
        if (exp_i32 > 255) {
            return .{ 255, 255, 255, 255 };
        }

        const scale = (decomposed.significand * 256.0) / max_val;
        return .{
            @intFromFloat(std.math.clamp(r * scale, 0.0, 255.0)),
            @intFromFloat(std.math.clamp(g * scale, 0.0, 255.0)),
            @intFromFloat(std.math.clamp(b * scale, 0.0, 255.0)),
            @intCast(exp_i32),
        };
    }

    pub fn read(self: *HDR, allocator: std.mem.Allocator, read_stream: *io.ReadStream) Image.ReadError!color.PixelStorage {
        const reader = read_stream.reader();
        var line_buf: [MAX_LINE_LEN]u8 = undefined;

        const first_line = try readLine(reader, &line_buf);
        if (!std.mem.eql(u8, first_line, "#?RADIANCE") and !std.mem.eql(u8, first_line, "#?RGBE")) {
            return Image.ReadError.InvalidData;
        }

        var found_format = false;
        var header_lines: usize = 0;
        while (true) {
            if (header_lines >= MAX_HEADER_LINES) {
                return Image.ReadError.InvalidData;
            }
            header_lines += 1;

            const line = try readLine(reader, &line_buf);
            if (line.len == 0) break;

            if (std.mem.startsWith(u8, line, "FORMAT=")) {
                const fmt_val = std.mem.trim(u8, line["FORMAT=".len..], " \t");
                if (std.mem.eql(u8, fmt_val, "32-bit_rle_rgbe")) {
                    found_format = true;
                } else {
                    return Image.ReadError.Unsupported;
                }
            } else if (std.mem.startsWith(u8, line, "EXPOSURE=")) {
                const exp_str = std.mem.trim(u8, line["EXPOSURE=".len..], " \t");
                if (std.fmt.parseFloat(f32, exp_str)) |exp_val| {
                    if (std.math.isFinite(exp_val) and exp_val > 0.0) {
                        self.header.exposure *= exp_val;
                    }
                } else |_| {}
            }
        }

        if (!found_format) {
            return Image.ReadError.InvalidData;
        }

        const res_line = try readLine(reader, &line_buf);
        try self.parseResolutionLine(res_line);

        const width = self.header.width;
        const height = self.header.height;
        const pixel_count = std.math.mul(usize, width, height) catch return Image.ReadError.InvalidData;

        const pixels = try color.PixelStorage.init(allocator, .float32, pixel_count);
        errdefer pixels.deinit(allocator);

        const scanline_bytes = std.math.mul(usize, width, 4) catch return Image.ReadError.InvalidData;
        const scanline_buf = try allocator.alloc(u8, scanline_bytes);
        defer allocator.free(scanline_buf);

        for (0..height) |y| {
            const dest_y = if (self.header.flip_y) (height - 1 - y) else y;
            const row_offset = dest_y * width;

            const first4 = reader.takeArray(4) catch return Image.ReadError.InvalidData;

            const is_new_rle = width >= MIN_RLE_WIDTH and
                width <= MAX_RLE_WIDTH and
                first4[0] == 2 and
                first4[1] == 2 and
                (first4[2] & 0x80) == 0;

            if (is_new_rle) {
                const encoded_width = (@as(usize, first4[2]) << 8) | @as(usize, first4[3]);
                if (encoded_width != width) {
                    return Image.ReadError.InvalidData;
                }

                for (0..4) |channel| {
                    const plane = scanline_buf[channel * width .. (channel + 1) * width];
                    var x: usize = 0;
                    while (x < width) {
                        const code = reader.takeByte() catch return Image.ReadError.InvalidData;
                        if (code == 0) {
                            return Image.ReadError.InvalidData;
                        } else if (code > 128) {
                            const run_len: usize = code - 128;
                            if (x + run_len > width) {
                                return Image.ReadError.InvalidData;
                            }
                            const value = reader.takeByte() catch return Image.ReadError.InvalidData;
                            @memset(plane[x .. x + run_len], value);
                            x += run_len;
                        } else {
                            const lit_len: usize = code;
                            if (x + lit_len > width) {
                                return Image.ReadError.InvalidData;
                            }
                            reader.readSliceAll(plane[x .. x + lit_len]) catch return Image.ReadError.InvalidData;
                            x += lit_len;
                        }
                    }
                }

                for (0..width) |x| {
                    const dest_x = if (self.header.flip_x) (width - 1 - x) else x;
                    const rgbe = [4]u8{
                        scanline_buf[x],
                        scanline_buf[width + x],
                        scanline_buf[2 * width + x],
                        scanline_buf[3 * width + x],
                    };
                    pixels.float32[row_offset + dest_x] = rgbeToColorf32(rgbe);
                }
            } else {
                // Uncompressed or old-style Radiance RLE scanline
                var x: usize = 0;
                var rshift: u5 = 0;
                var prev_pixel = color.Colorf32.from.rgb(0.0, 0.0, 0.0);

                // Process the first 4 bytes already read
                if (first4[0] == 1 and first4[1] == 1 and first4[2] == 1) {
                    return Image.ReadError.InvalidData;
                }
                prev_pixel = rgbeToColorf32(first4.*);
                const first_dest_x = if (self.header.flip_x) (width - 1) else 0;
                pixels.float32[row_offset + first_dest_x] = prev_pixel;
                x = 1;

                while (x < width) {
                    const rgbe = (reader.takeArray(4) catch return Image.ReadError.InvalidData).*;
                    if (rgbe[0] == 1 and rgbe[1] == 1 and rgbe[2] == 1) {
                        if (rshift >= 24) return Image.ReadError.InvalidData;
                        const count = @as(usize, rgbe[3]) << rshift;
                        if (x + count > width) return Image.ReadError.InvalidData;
                        for (0..count) |_| {
                            const dest_x = if (self.header.flip_x) (width - 1 - x) else x;
                            pixels.float32[row_offset + dest_x] = prev_pixel;
                            x += 1;
                        }
                        rshift += 8;
                    } else {
                        prev_pixel = rgbeToColorf32(rgbe);
                        const dest_x = if (self.header.flip_x) (width - 1 - x) else x;
                        pixels.float32[row_offset + dest_x] = prev_pixel;
                        x += 1;
                        rshift = 0;
                    }
                }
            }
        }

        return pixels;
    }

    fn writeRleChannel(writer: *std.Io.Writer, plane: []const u8) Image.WriteError!void {
        var i: usize = 0;
        while (i < plane.len) {
            // Look ahead for a run of >= 4 identical bytes
            var run_len: usize = 1;
            while (i + run_len < plane.len and run_len < 127 and plane[i + run_len] == plane[i]) {
                run_len += 1;
            }

            if (run_len >= 4) {
                try writer.writeByte(@intCast(128 + run_len));
                try writer.writeByte(plane[i]);
                i += run_len;
            } else {
                // Accumulate non-run literal bytes up to 128
                const start = i;
                while (i < plane.len and (i - start) < 128) {
                    var ahead: usize = 1;
                    while (i + ahead < plane.len and ahead < 4 and plane[i + ahead] == plane[i]) {
                        ahead += 1;
                    }
                    if (ahead >= 4) break;
                    i += 1;
                }
                const lit_len = i - start;
                try writer.writeByte(@intCast(lit_len));
                try writer.writeAll(plane[start..i]);
            }
        }
    }

    pub fn write(self: HDR, allocator: std.mem.Allocator, write_stream: *io.WriteStream, pixels: color.PixelStorage, options: EncoderOptions) Image.WriteError!void {
        if (pixels != .float32) {
            return Image.WriteError.Unsupported;
        }
        if (self.header.width == 0 or self.header.height == 0) {
            return Image.WriteError.InvalidData;
        }

        const writer = write_stream.writer();
        try writer.print("#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y {d} +X {d}\n", .{ self.header.height, self.header.width });

        const width = self.header.width;
        const height = self.header.height;
        const use_rle = options.rle and width >= MIN_RLE_WIDTH and width <= MAX_RLE_WIDTH;

        if (use_rle) {
            const scanline_buf = try allocator.alloc(u8, width * 4);
            defer allocator.free(scanline_buf);

            for (0..height) |y| {
                const row = pixels.float32[y * width .. (y + 1) * width];
                for (row, 0..) |px, x| {
                    const rgbe = colorf32ToRgbe(px);
                    scanline_buf[x] = rgbe[0];
                    scanline_buf[width + x] = rgbe[1];
                    scanline_buf[2 * width + x] = rgbe[2];
                    scanline_buf[3 * width + x] = rgbe[3];
                }

                try writer.writeAll(&[_]u8{
                    2,
                    2,
                    @intCast((width >> 8) & 0xFF),
                    @intCast(width & 0xFF),
                });

                for (0..4) |channel| {
                    try writeRleChannel(writer, scanline_buf[channel * width .. (channel + 1) * width]);
                }
            }
        } else {
            for (0..height) |y| {
                const row = pixels.float32[y * width .. (y + 1) * width];
                for (row) |px| {
                    const rgbe = colorf32ToRgbe(px);
                    try writer.writeAll(&rgbe);
                }
            }
        }

        try write_stream.flush();
    }
};
