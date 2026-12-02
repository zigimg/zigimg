const color = @import("color.zig");
const FormatInterface = @import("FormatInterface.zig");
const formats = @import("formats.zig");
const io = @import("io.zig");
const PixelFormat = @import("pixel_format.zig").PixelFormat;
const PixelFormatConverter = @import("PixelFormatConverter.zig");
const std = @import("std");
const utils = @import("utils.zig");
const enabled_formats = @import("enabled_formats");

width: usize = 0,
height: usize = 0,
pixels: color.PixelStorage = .{ .invalid = {} },
animation: Animation = .{},

const Image = @This();

const SupportedFormats = struct {
    pub const bmp = if (enabled_formats.bmp) formats.bmp.BMP else {};
    pub const farbfeld = if (enabled_formats.farbfeld) formats.farbfeld.Farbfeld else {};
    pub const gif = if (enabled_formats.gif) formats.gif.GIF else {};
    pub const iff = if (enabled_formats.iff) formats.iff.IFF else {};
    pub const jpeg = if (enabled_formats.jpeg) formats.jpeg.JPEG else {};
    pub const pam = if (enabled_formats.pam) formats.pam.PAM else {};
    pub const pbm = if (enabled_formats.pbm) formats.netpbm.PBM else {};
    pub const pcx = if (enabled_formats.pcx) formats.pcx.PCX else {};
    pub const pgm = if (enabled_formats.pgm) formats.netpbm.PGM else {};
    pub const png = if (enabled_formats.png) formats.png.PNG else {};
    pub const ppm = if (enabled_formats.ppm) formats.netpbm.PPM else {};
    pub const qoi = if (enabled_formats.qoi) formats.qoi.QOI else {};
    pub const ras = if (enabled_formats.ras) formats.ras.RAS else {};
    pub const sgi = if (enabled_formats.sgi) formats.sgi.SGI else {};
    pub const tga = if (enabled_formats.tga) formats.tga.TGA else {};
    pub const tiff = if (enabled_formats.tiff) formats.tiff.TIFF else {};
    pub const xbm = if (enabled_formats.xbm) formats.xbm.XBM else {};
};

pub const Editor = @import("Image/Editor.zig");
pub const Managed = @import("Image/Managed.zig");
pub const Format = std.meta.DeclEnum(SupportedFormats);

pub const EncoderOptions = union(Format) {
    bmp: if (enabled_formats.bmp) SupportedFormats.bmp.EncoderOptions else void,
    farbfeld: void,
    gif: if (enabled_formats.gif) SupportedFormats.gif.EncoderOptions else void,
    iff: void,
    jpeg: if (enabled_formats.jpeg) SupportedFormats.jpeg.EncoderOptions else void,
    pam: if (enabled_formats.pam) SupportedFormats.pam.EncoderOptions else void,
    pbm: if (enabled_formats.pbm) SupportedFormats.pbm.EncoderOptions else void,
    pcx: if (enabled_formats.pcx) SupportedFormats.pcx.EncoderOptions else void,
    pgm: if (enabled_formats.pgm) SupportedFormats.pgm.EncoderOptions else void,
    png: if (enabled_formats.png) SupportedFormats.png.EncoderOptions else void,
    ppm: if (enabled_formats.ppm) SupportedFormats.ppm.EncoderOptions else void,
    qoi: if (enabled_formats.qoi) SupportedFormats.qoi.EncoderOptions else void,
    ras: void,
    sgi: void,
    tga: if (enabled_formats.tga) SupportedFormats.tga.EncoderOptions else void,
    tiff: void,
    xbm: void,
};

pub const Error = error{
    Unsupported,
};

pub const ReadError = Error ||
    std.mem.Allocator.Error ||
    io.ReadStream.Error ||
    error{ EndOfStream, StreamTooLong, InvalidData };

pub const FileReadError = ReadError || std.Io.File.OpenError;

pub const RawPixelsError = Error || std.mem.Allocator.Error;

pub const WriteError = Error ||
    std.mem.Allocator.Error ||
    io.ReadStream.Error ||
    io.WriteStream.Error ||
    std.Io.File.OpenError ||
    error{ EndOfStream, InvalidData, UnfinishedBits };

pub const ConvertError = Error ||
    std.mem.Allocator.Error ||
    error{ NoConversionAvailable, NoConversionNeeded, QuantizeError };

pub const AnimationLoopInfinite = -1;

pub const AnimationFrame = struct {
    pixels: color.PixelStorage,
    duration: f32,
    /// Frame disposal method (format-specific, 0 = none/unspecified)
    /// For GIF: 0=none, 1=do_not_dispose, 2=restore_background, 3=restore_previous
    disposal: u8 = 0,
    /// Frame position and size within the canvas (for formats like GIF with sub-frames)
    /// When all zeros, frame covers the entire canvas
    left: u16 = 0,
    top: u16 = 0,
    frame_width: u16 = 0,
    frame_height: u16 = 0,
    /// Transparent color index (null = no transparency, 0-255 = palette index)
    transparent_index: ?u8 = null,

    pub fn deinit(self: AnimationFrame, allocator: std.mem.Allocator) void {
        self.pixels.deinit(allocator);
    }
};

pub const Animation = struct {
    frames: FrameList = .empty,
    loop_count: i32 = AnimationLoopInfinite,

    pub const FrameList = std.ArrayList(AnimationFrame);

    pub fn deinit(self: *Animation, allocator: std.mem.Allocator) void {
        // Animation share its first frame with the pixels in Image, we don't want to free it twice
        if (self.frames.items.len >= 2) {
            for (self.frames.items[1..]) |frame| {
                frame.pixels.deinit(allocator);
            }
        }

        self.frames.deinit(allocator);
    }
};

const FormatInteraceFnType = *const fn () FormatInterface;

const all_interface_funcs = blk: {
    const all_formats_delcs = std.meta.declarations(SupportedFormats);
    var result: []const FormatInteraceFnType = &[0]FormatInteraceFnType{};
    for (all_formats_delcs) |decl_name| {
        const decl_value = @field(SupportedFormats, decl_name);
        const entry_type = @TypeOf(decl_value);
        if (entry_type == type) {
            const entry_type_info = @typeInfo(decl_value);
            if (entry_type_info == .@"struct") {
                for (entry_type_info.@"struct".decl_names) |struct_entry_name| {
                    if (std.mem.eql(u8, struct_entry_name, "formatInterface")) {
                        result = result ++ [_]FormatInteraceFnType{
                            @field(decl_value, struct_entry_name),
                        };
                        break;
                    }
                }
            }
        }
    }
    break :blk result[0..];
};

/// Deinit the image
pub fn deinit(self: *Image, allocator: std.mem.Allocator) void {
    self.pixels.deinit(allocator);
    self.animation.deinit(allocator);
}

/// Detect which image format is used by the file path
pub fn detectFormatFromFilePath(io_instance: std.Io, file_path: []const u8, read_buffer: []u8) FileReadError!Format {
    var file = try std.Io.Dir.cwd().openFile(io_instance, file_path, .{});
    defer file.close(io_instance);

    return detectFormatFromFile(io_instance, file, read_buffer);
}

/// Detect which image format is used by the file
pub fn detectFormatFromFile(io_instance: std.Io, file: std.Io.File, read_buffer: []u8) ReadError!Format {
    var read_stream = io.ReadStream.initFile(io_instance, file, read_buffer);
    return internalDetectFormat(&read_stream);
}

/// Detect which image format is used by the memory buffer
pub fn detectFormatFromMemory(buffer: []const u8) ReadError!Format {
    var read_stream = io.ReadStream.initMemory(buffer);
    return internalDetectFormat(&read_stream);
}

/// Load an image from a file path
pub fn fromFilePath(allocator: std.mem.Allocator, io_instance: std.Io, file_path: []const u8, read_buffer: []u8) FileReadError!Image {
    var file = try std.Io.Dir.cwd().openFile(io_instance, file_path, .{});
    defer file.close(io_instance);

    return fromFile(allocator, io_instance, file, read_buffer);
}

/// Load an image from a standard library std.fs.File
pub fn fromFile(allocator: std.mem.Allocator, io_instance: std.Io, file: std.Io.File, read_buffer: []u8) ReadError!Image {
    var read_stream = io.ReadStream.initFile(io_instance, file, read_buffer);
    return internalRead(allocator, &read_stream);
}

/// Load an image from a memory buffer
pub fn fromMemory(allocator: std.mem.Allocator, buffer: []const u8) ReadError!Image {
    var read_stream = io.ReadStream.initMemory(buffer);
    return internalRead(allocator, &read_stream);
}

/// Create an Image from a raw memory stream.
/// The resulting Image will take ownership of the pixel data because it will be a wrapper
/// around the raw bytes.
///
/// Use fromRawPixels() to take a copy of the pixel data.
pub fn fromRawPixelsOwned(width: usize, height: usize, pixels: []const u8, pixel_format: PixelFormat) Error!Image {
    return .{
        .width = width,
        .height = height,
        .pixels = try color.PixelStorage.initRawPixels(pixels, pixel_format),
    };
}

/// Create an Image from a raw memory stream and create a copy of it.
/// The resulting Image will own the pixel data.
pub fn fromRawPixels(allocator: std.mem.Allocator, width: usize, height: usize, pixels: []const u8, pixel_format: PixelFormat) RawPixelsError!Image {
    return .{
        .width = width,
        .height = height,
        .pixels = try color.PixelStorage.initRawPixels(try allocator.dupe(u8, pixels), pixel_format),
    };
}

/// Create a pixel surface from scratch
pub fn create(allocator: std.mem.Allocator, width: usize, height: usize, pixel_format: PixelFormat) std.mem.Allocator.Error!Image {
    const result = Image{
        .width = width,
        .height = height,
        .pixels = try color.PixelStorage.init(allocator, pixel_format, width * height),
    };

    return result;
}

/// Return a duplicate copy of the current image
pub fn dupe(self: Image, allocator: std.mem.Allocator) std.mem.Allocator.Error!Image {
    var result: Image = .{
        .width = self.width,
        .height = self.height,
        .pixels = try color.PixelStorage.init(allocator, std.meta.activeTag(self.pixels), self.width * self.height),
    };

    @memcpy(result.pixels.asBytes(), self.pixels.asConstBytes());

    result.animation.frames = try .initCapacity(allocator, self.animation.frames.items.len);
    result.animation.loop_count = self.animation.loop_count;

    for (self.animation.frames.items, 0..) |self_frame, index| {
        var dupe_frame = self_frame;
        if (index == 0) {
            dupe_frame.pixels = result.pixels;
        } else {
            dupe_frame.pixels = try color.PixelStorage.init(allocator, std.meta.activeTag(self_frame.pixels), result.pixels.len());
            @memcpy(dupe_frame.pixels.asBytes(), self_frame.pixels.asConstBytes());
        }

        try result.animation.frames.append(allocator, dupe_frame);
    }

    return result;
}

/// Return the pixel format of the image
pub fn pixelFormat(self: Image) PixelFormat {
    return std.meta.activeTag(self.pixels);
}

/// Return the pixel data as a const byte slice. In case of an animation, it return the pixel data of the first frame.
pub fn rawBytes(self: Image) []const u8 {
    return self.pixels.asBytes();
}

/// Return the byte size of a row in the image
pub fn rowByteSize(self: Image) usize {
    return self.imageByteSize() / self.height;
}

/// Return the byte size of the whole image
pub fn imageByteSize(self: Image) usize {
    return self.rawBytes().len;
}

/// Is this image is an animation?
pub fn isAnimation(self: Image) bool {
    return self.animation.frames.items.len > 0;
}

/// Convert to managed Image
pub fn toManaged(self: Image, allocator: std.mem.Allocator) Managed {
    return .{
        .allocator = allocator,
        .width = self.width,
        .height = self.height,
        .pixels = self.pixels,
        .animation = self.animation,
    };
}

/// Write the image to an image format to the specified path
pub fn writeToFilePath(self: Image, allocator: std.mem.Allocator, io_instance: std.Io, file_path: []const u8, write_buffer: []u8, encoder_options: EncoderOptions) WriteError!void {
    var file = try std.Io.Dir.cwd().createFile(io_instance, file_path, .{});
    defer file.close(io_instance);

    try self.writeToFile(allocator, io_instance, file, write_buffer, encoder_options);
}

/// Write the image to an image format to the specified std.Io.File
pub fn writeToFile(self: Image, allocator: std.mem.Allocator, io_instance: std.Io, file: std.Io.File, write_buffer: []u8, encoder_options: EncoderOptions) WriteError!void {
    var write_stream = io.WriteStream.initFile(io_instance, file, write_buffer);

    try self.internalWrite(allocator, &write_stream, encoder_options);
}

/// Write the image to an image format in a memory buffer. The memory buffer is not grown
/// for you so make sure you pass a large enough buffer.
pub fn writeToMemory(self: Image, allocator: std.mem.Allocator, write_buffer: []u8, encoder_options: EncoderOptions) WriteError![]u8 {
    var write_stream = io.WriteStream.initMemory(write_buffer);

    try self.internalWrite(allocator, &write_stream, encoder_options);

    return write_stream.memory.buffered();
}

/// Convert the pixel format of the Image into another format.
/// It will allocate another pixel storage for the destination and free the old one
///
/// For the conversion to the indexed formats, no dithering is done.
pub fn convert(self: *Image, allocator: std.mem.Allocator, destination_format: PixelFormat) ConvertError!void {
    // Do nothing if the format is the same
    if (std.meta.activeTag(self.pixels) == destination_format) {
        return;
    }

    const new_pixels = try PixelFormatConverter.convert(allocator, &self.pixels, destination_format);
    errdefer new_pixels.deinit(allocator);

    self.pixels.deinit(allocator);

    self.pixels = new_pixels;
}

/// Convert the pixel format of the Image into another format.
/// It will allocate another pixel storage for the destination and not free the old one.
/// Ths is in the case the image does not own the pixel data.
///
/// For the conversion to the indexed formats, no dithering is done.
pub fn convertNoFree(self: *Image, allocator: std.mem.Allocator, destination_format: PixelFormat) ConvertError!void {
    // Do nothing if the format is the same
    if (std.meta.activeTag(self.pixels) == destination_format) {
        return;
    }

    const new_pixels = try PixelFormatConverter.convert(allocator, &self.pixels, destination_format);
    errdefer new_pixels.deinit(allocator);

    self.pixels = new_pixels;
}

/// Flip the image vertically, along the X axis.
pub fn flipVertically(self: *const Image, allocator: std.mem.Allocator) Editor.Error!void {
    try Editor.flipVertically(&self.pixels, self.height, allocator);
}

/// Create and allocate a cropped subsection of this image.
pub fn crop(self: *const Image, allocator: std.mem.Allocator, area: Editor.Box) Editor.Error!Image {
    return Editor.crop(self, allocator, area);
}

/// Iterate the pixel in pixel-format agnostic way. In the case of an animation, it returns an iterator for the first frame. The iterator is read-only.
pub fn iterator(self: *const Image) color.PixelStorageIterator {
    return color.PixelStorageIterator.init(&self.pixels);
}

fn internalDetectFormat(read_stream: *io.ReadStream) ReadError!Format {
    for (all_interface_funcs, 0..) |intefaceFn, format_index| {
        const formatInterface = intefaceFn();

        const found = try formatInterface.formatDetect(read_stream);
        if (found) {
            return @fromBackingInt(@intCast(format_index));
        }
    }

    return Error.Unsupported;
}

fn internalRead(allocator: std.mem.Allocator, read_stream: *io.ReadStream) ReadError!Image {
    const format_interface = try findImageInterfaceFromStream(read_stream);

    return try format_interface.readImage(allocator, read_stream);
}

fn internalWrite(self: Image, allocator: std.mem.Allocator, write_stream: *io.WriteStream, encoder_options: EncoderOptions) WriteError!void {
    const image_format = std.meta.activeTag(encoder_options);

    const format_interface = findImageInterfaceFromImageFormat(image_format);

    try format_interface.writeImage(allocator, write_stream, self, encoder_options);
}

fn findImageInterfaceFromStream(read_stream: *io.ReadStream) ReadError!FormatInterface {
    for (all_interface_funcs) |intefaceFn| {
        const formatInterface = intefaceFn();

        const found = try formatInterface.formatDetect(read_stream);
        if (found) {
            return formatInterface;
        }
    }

    return Error.Unsupported;
}

fn findImageInterfaceFromImageFormat(image_format: Format) FormatInterface {
    return all_interface_funcs[@backingInt(image_format)]();
}
