const std = @import("std");
const helpers = @import("../helpers.zig");
const png = zigimg.formats.png;
const zigimg = @import("zigimg");

const test_io = std.testing.io;

const valid_header_data = png.magic_header ++ "\x00\x00\x00\x0d" ++ png.Chunks.IHDR.name ++
    "\x00\x00\x00\xff\x00\x00\x00\x75\x08\x06\x00\x00\x01\xf6\x24\x07\xe2";

test "png: Should error on non PNG images" {
    const file = try helpers.testOpenFile(test_io, helpers.fixtures_path ++ "bmp/simple_v4.bmp");
    defer file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, file, read_buffer[0..]);

    const invalidFile = png.PNG.readImage(helpers.zigimg_test_allocator, &read_stream);

    try helpers.expectError(invalidFile, zigimg.Image.ReadError.InvalidData);
}

test "png: loadHeader valid" {
    var read_stream = zigimg.io.ReadStream.initMemory(valid_header_data);

    const header = try png.loadHeader(&read_stream);

    try helpers.expectEq(header.width, @as(u32, 0xff));
    try helpers.expectEq(header.height, @as(u32, 0x75));
    try helpers.expectEq(header.bit_depth, @as(u8, 8));
    try helpers.expectEq(header.color_type, png.ColorType.rgba_color);
    try helpers.expectEq(header.compression_method, png.CompressionMethod.deflate);
    try helpers.expectEq(header.filter_method, png.FilterMethod.adaptive);
    try helpers.expectEq(header.interlace_method, png.InterlaceMethod.adam7);
}

test "png: loadHeader() should error when data is empty" {
    var buffer: [0]u8 = undefined;

    var read_stream = zigimg.io.ReadStream.initMemory(buffer[0..]);

    try helpers.expectError(png.loadHeader(&read_stream), zigimg.Image.ReadError.EndOfStream);
}

test "png: loadHeader() should error when header signature is invalid" {
    const buffer = "asdsdasdasdsads";

    var read_stream = zigimg.io.ReadStream.initMemory(buffer[0..]);

    try helpers.expectError(png.loadHeader(&read_stream), zigimg.Image.ReadError.InvalidData);
}

test "png: loadHeader() should error on bad header chunk" {
    const buffer = (png.magic_header ++ "\x00\x00\x01\x0d" ++ png.Chunks.IHDR.name ++ "asad").*;

    var read_stream = zigimg.io.ReadStream.initMemory(buffer[0..]);

    try helpers.expectError(png.loadHeader(&read_stream), zigimg.Image.ReadError.InvalidData);
}

test "png: loadHeader() should error when header is too short" {
    const buffer = (png.magic_header ++ "\x00\x00\x00\x0d" ++ png.Chunks.IHDR.name ++ "asad").*;

    var read_stream = zigimg.io.ReadStream.initMemory(buffer[0..]);

    try helpers.expectError(png.loadHeader(&read_stream), zigimg.Image.ReadError.EndOfStream);
}

test "png: loadHeader() should error on invalid data in header" {
    var buffer = valid_header_data.*;
    var position = png.magic_header.len + @sizeOf(png.ChunkHeader);

    try testHeaderWithInvalidValue(buffer[0..], position, 0xf0); // width highest bit is 1
    position += 3;
    try testHeaderWithInvalidValue(buffer[0..], position, 0x00); // width is 0
    position += 1;
    try testHeaderWithInvalidValue(buffer[0..], position, 0xf0); // height highest bit is 1
    position += 3;
    try testHeaderWithInvalidValue(buffer[0..], position, 0x00); // height is 0

    position += 1;
    try testHeaderWithInvalidValue(buffer[0..], position, 0x00); // invalid bit depth
    try testHeaderWithInvalidValue(buffer[0..], position, 0x07); // invalid bit depth
    try testHeaderWithInvalidValue(buffer[0..], position, 0x03); // invalid bit depth
    try testHeaderWithInvalidValue(buffer[0..], position, 0x04); // invalid bit depth for rgba color type
    try testHeaderWithInvalidValue(buffer[0..], position, 0x02); // invalid bit depth for rgba color type
    try testHeaderWithInvalidValue(buffer[0..], position, 0x01); // invalid bit depth for rgba color type
    position += 1;
    try testHeaderWithInvalidValue(buffer[0..], position, 0x01); // invalid color type
    try testHeaderWithInvalidValue(buffer[0..], position, 0x05);
    try testHeaderWithInvalidValue(buffer[0..], position, 0x07);
    position += 1;
    try testHeaderWithInvalidValue(buffer[0..], position, 0x01); // invalid compression method
    position += 1;
    try testHeaderWithInvalidValue(buffer[0..], position, 0x01); // invalid filter method
    position += 1;
    try testHeaderWithInvalidValue(buffer[0..], position, 0x02); // invalid interlace method
}

fn testHeaderWithInvalidValue(buffer: []u8, position: usize, val: u8) !void {
    const origin = buffer[position];

    buffer[position] = val;

    var read_stream = zigimg.io.ReadStream.initMemory(buffer[0..]);

    try helpers.expectError(png.loadHeader(&read_stream), zigimg.Image.ReadError.InvalidData);

    buffer[position] = origin;
}

test "png: Indexed PNG with transparency (Aseprite output)" {
    // mlarouche: While the full test suite already test this image, I like having a smaller test that I can verify
    // some specific info myself
    const io = std.testing.io;
    const file = try helpers.testOpenFile(io, helpers.fixtures_path ++ "png/aseprite_indexed_transparent.png");
    defer file.close(io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(io, file, read_buffer[0..]);

    var png_image = try png.PNG.readImage(helpers.zigimg_test_allocator, &read_stream);
    defer png_image.deinit(helpers.zigimg_test_allocator);

    try std.testing.expect(png_image.pixels == .indexed8);

    const pixels8_indexed = png_image.pixels.indexed8;

    try helpers.expectEq(pixels8_indexed.palette.len, 32);

    try helpers.expectEq(pixels8_indexed.palette[0].r, 0);
    try helpers.expectEq(pixels8_indexed.palette[0].g, 0);
    try helpers.expectEq(pixels8_indexed.palette[0].b, 0);
    try helpers.expectEq(pixels8_indexed.palette[0].a, 0);

    try helpers.expectEq(pixels8_indexed.palette[1].r, 0x22);
    try helpers.expectEq(pixels8_indexed.palette[1].g, 0x20);
    try helpers.expectEq(pixels8_indexed.palette[1].b, 0x34);
    try helpers.expectEq(pixels8_indexed.palette[1].a, 255);
}

pub const CheckTrnsPresentProcessor = struct {
    const Self = @This();

    present: bool = false,
    trns_processor: png.TrnsProcessor = .{},

    pub fn processor(self: *Self) png.ReaderProcessor {
        return png.ReaderProcessor.init(
            png.Chunks.tRNS.id,
            self,
            processChunk,
            processPalette,
            processDataRow,
        );
    }

    pub fn processChunk(self: *Self, data: *png.ChunkProcessData) zigimg.Image.ReadError!zigimg.PixelFormat {
        self.present = true;
        return self.trns_processor.processChunk(data);
    }

    pub fn processPalette(self: *Self, data: *png.PaletteProcessData) zigimg.Image.ReadError!void {
        return self.trns_processor.processPalette(data);
    }

    pub fn processDataRow(self: *Self, data: *png.RowProcessData) zigimg.Image.ReadError!zigimg.PixelFormat {
        return self.trns_processor.processDataRow(data);
    }
};

test "png: Don't write tRNS chunk in indexed format when there is no alpha" {
    const io = std.testing.io;
    var source_image = try zigimg.Image.create(helpers.zigimg_test_allocator, 8, 1, .indexed8);
    defer source_image.deinit(helpers.zigimg_test_allocator);

    source_image.pixels.indexed8.palette[0] = .{ .r = 0, .g = 0, .b = 0, .a = 255 };
    source_image.pixels.indexed8.palette[1] = .{ .r = 255, .g = 255, .b = 255, .a = 255 };

    source_image.pixels.indexed8.indices[0] = 0;
    for (1..source_image.width) |index| {
        source_image.pixels.indexed8.indices[index] = 1;
    }

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    const image_file_name = "zigimg_png_indexed_no_trns.png";
    try source_image.writeToFilePath(helpers.zigimg_test_allocator, io, image_file_name, write_buffer[0..], zigimg.Image.EncoderOptions{
        .png = .{},
    });
    defer {
        std.Io.Dir.cwd().deleteFile(io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(io, image_file_name);
    defer read_file.close(io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(io, read_file, read_buffer[0..]);

    var check_trns_processor: CheckTrnsPresentProcessor = .{};

    var processors: [1]png.ReaderProcessor = undefined;
    processors[0] = check_trns_processor.processor();

    const png_reader_options = png.ReaderOptions.initWithProcessors(helpers.zigimg_test_allocator, processors[0..]);

    var read_image = try png.load(&read_stream, helpers.zigimg_test_allocator, png_reader_options);
    defer read_image.deinit(helpers.zigimg_test_allocator);

    try std.testing.expect(!check_trns_processor.present);
}

test "png: Write tRNS chunk in indexed format only when alpha is present" {
    var source_image = try zigimg.Image.create(helpers.zigimg_test_allocator, 8, 1, .indexed8);
    defer source_image.deinit(helpers.zigimg_test_allocator);

    source_image.pixels.indexed8.palette[0] = .{ .r = 0, .g = 0, .b = 0, .a = 0 };
    source_image.pixels.indexed8.palette[1] = .{ .r = 255, .g = 255, .b = 255, .a = 255 };

    source_image.pixels.indexed8.indices[0] = 0;
    for (1..source_image.width) |index| {
        source_image.pixels.indexed8.indices[index] = 1;
    }

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    const image_file_name = "zigimg_png_indexed_trns.png";
    try source_image.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], zigimg.Image.EncoderOptions{
        .png = .{},
    });
    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var check_trns_processor: CheckTrnsPresentProcessor = .{};

    var processors: [1]png.ReaderProcessor = undefined;
    processors[0] = check_trns_processor.processor();

    const png_reader_options = png.ReaderOptions.initWithProcessors(helpers.zigimg_test_allocator, processors[0..]);

    var read_image = try png.load(&read_stream, helpers.zigimg_test_allocator, png_reader_options);
    defer read_image.deinit(helpers.zigimg_test_allocator);

    try std.testing.expect(check_trns_processor.present);
}

test "png: Write indexed1 format" {
    const SOURCE_WIDTH = 477;
    const SOURCE_HEIGHT = 512;

    var source_image = try zigimg.Image.create(helpers.zigimg_test_allocator, SOURCE_WIDTH, SOURCE_HEIGHT, .indexed1);
    defer source_image.deinit(helpers.zigimg_test_allocator);

    for (0..2) |palette_index| {
        source_image.pixels.indexed1.palette[palette_index] = .{
            .r = @truncate(palette_index % 2),
            .g = @truncate(palette_index % 1),
            .b = 1,
            .a = 255,
        };
    }

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        source_image.pixels.indexed1.indices[index] = @truncate(index % 2);
    }

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    const image_file_name = "zigimg_png_indexed1.png";
    try source_image.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{ .png = .{} });
    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var options = png.DefaultOptions.init(.{});

    var read_image = try png.load(&read_stream, helpers.zigimg_test_allocator, options.get());
    defer read_image.deinit(helpers.zigimg_test_allocator);

    try std.testing.expect(read_image.pixels == .indexed1);
    try helpers.expectEq(read_image.width, SOURCE_WIDTH);
    try helpers.expectEq(read_image.height, SOURCE_HEIGHT);

    for (0..2) |palette_index| {
        try helpers.expectEq(read_image.pixels.indexed1.palette[palette_index].r, @as(u8, @truncate(palette_index % 2)));
        try helpers.expectEq(read_image.pixels.indexed1.palette[palette_index].g, @as(u8, @truncate(palette_index % 1)));
        try helpers.expectEq(read_image.pixels.indexed1.palette[palette_index].b, 1);
        try helpers.expectEq(read_image.pixels.indexed1.palette[palette_index].a, 255);
    }

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        try helpers.expectEq(read_image.pixels.indexed1.indices[index], @as(u1, @truncate(index % 2)));
    }
}

test "png: Write indexed2 format" {
    const SOURCE_WIDTH = 467;
    const SOURCE_HEIGHT = 524;

    var source_image = try zigimg.Image.create(helpers.zigimg_test_allocator, SOURCE_WIDTH, SOURCE_HEIGHT, .indexed2);
    defer source_image.deinit(helpers.zigimg_test_allocator);

    for (0..4) |palette_index| {
        source_image.pixels.indexed2.palette[palette_index] = .{
            .r = @truncate(palette_index % 4),
            .g = @truncate(palette_index % 2),
            .b = @truncate(palette_index % 1),
            .a = 255,
        };
    }

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        source_image.pixels.indexed2.indices[index] = @truncate(index % 4);
    }

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    const image_file_name = "zigimg_png_indexed2.png";
    try source_image.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{ .png = .{} });
    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var options = png.DefaultOptions.init(.{});

    var read_image = try png.load(&read_stream, helpers.zigimg_test_allocator, options.get());
    defer read_image.deinit(helpers.zigimg_test_allocator);

    try std.testing.expect(read_image.pixels == .indexed2);
    try helpers.expectEq(read_image.width, SOURCE_WIDTH);
    try helpers.expectEq(read_image.height, SOURCE_HEIGHT);

    for (0..4) |palette_index| {
        try helpers.expectEq(read_image.pixels.indexed2.palette[palette_index].r, @as(u8, @truncate(palette_index % 4)));
        try helpers.expectEq(read_image.pixels.indexed2.palette[palette_index].g, @as(u8, @truncate(palette_index % 2)));
        try helpers.expectEq(read_image.pixels.indexed2.palette[palette_index].b, @as(u8, @truncate(palette_index % 1)));
        try helpers.expectEq(read_image.pixels.indexed2.palette[palette_index].a, 255);
    }

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        try helpers.expectEq(read_image.pixels.indexed2.indices[index], @as(u2, @truncate(index % 4)));
    }
}

test "png: Write indexed4 format" {
    const SOURCE_WIDTH = 513;
    const SOURCE_HEIGHT = 486;

    var source_image = try zigimg.Image.create(helpers.zigimg_test_allocator, SOURCE_WIDTH, SOURCE_HEIGHT, .indexed4);
    defer source_image.deinit(helpers.zigimg_test_allocator);

    for (0..16) |palette_index| {
        source_image.pixels.indexed4.palette[palette_index] = .{
            .r = @truncate(palette_index % 16),
            .g = @truncate(palette_index % 8),
            .b = @truncate(palette_index % 4),
            .a = 255,
        };
    }

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        source_image.pixels.indexed4.indices[index] = @truncate(index % 16);
    }

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    const image_file_name = "zigimg_png_indexed4.png";
    try source_image.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{ .png = .{} });
    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var options = png.DefaultOptions.init(.{});

    var read_image = try png.load(&read_stream, helpers.zigimg_test_allocator, options.get());
    defer read_image.deinit(helpers.zigimg_test_allocator);

    try std.testing.expect(read_image.pixels == .indexed4);
    try helpers.expectEq(read_image.width, SOURCE_WIDTH);
    try helpers.expectEq(read_image.height, SOURCE_HEIGHT);

    for (0..16) |palette_index| {
        try helpers.expectEq(read_image.pixels.indexed4.palette[palette_index].r, @as(u8, @truncate(palette_index % 16)));
        try helpers.expectEq(read_image.pixels.indexed4.palette[palette_index].g, @as(u8, @truncate(palette_index % 8)));
        try helpers.expectEq(read_image.pixels.indexed4.palette[palette_index].b, @as(u8, @truncate(palette_index % 4)));
        try helpers.expectEq(read_image.pixels.indexed4.palette[palette_index].a, 255);
    }

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        try helpers.expectEq(read_image.pixels.indexed4.indices[index], @as(u4, @truncate(index % 16)));
    }
}

test "png: Write indexed8 format" {
    const SOURCE_WIDTH = 513;
    const SOURCE_HEIGHT = 612;

    var source_image = try zigimg.Image.create(helpers.zigimg_test_allocator, SOURCE_WIDTH, SOURCE_HEIGHT, .indexed8);
    defer source_image.deinit(helpers.zigimg_test_allocator);

    for (0..256) |index| {
        source_image.pixels.indexed8.palette[index] = .{
            .r = @truncate(index % 256),
            .g = @truncate(index % 128),
            .b = @truncate(index % 64),
            .a = 255,
        };
    }

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        source_image.pixels.indexed8.indices[index] = @truncate(index % 256);
    }

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    const image_file_name = "zigimg_png_indexed8.png";
    try source_image.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{ .png = .{} });
    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var options = png.DefaultOptions.init(.{});

    var read_image = try png.load(&read_stream, helpers.zigimg_test_allocator, options.get());
    defer read_image.deinit(helpers.zigimg_test_allocator);

    try std.testing.expect(read_image.pixels == .indexed8);
    try helpers.expectEq(read_image.width, SOURCE_WIDTH);
    try helpers.expectEq(read_image.height, SOURCE_HEIGHT);

    for (0..256) |palette_index| {
        try helpers.expectEq(read_image.pixels.indexed8.palette[palette_index].r, @as(u8, @truncate(palette_index % 256)));
        try helpers.expectEq(read_image.pixels.indexed8.palette[palette_index].g, @as(u8, @truncate(palette_index % 128)));
        try helpers.expectEq(read_image.pixels.indexed8.palette[palette_index].b, @as(u8, @truncate(palette_index % 64)));
        try helpers.expectEq(read_image.pixels.indexed8.palette[palette_index].a, 255);
    }

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        try helpers.expectEq(read_image.pixels.indexed8.indices[index], @as(u8, @truncate(index % 256)));
    }
}

test "png: Write grayscale1 format" {
    const SOURCE_WIDTH = 479;
    const SOURCE_HEIGHT = 534;

    var source_image = try zigimg.Image.create(helpers.zigimg_test_allocator, SOURCE_WIDTH, SOURCE_HEIGHT, .grayscale1);
    defer source_image.deinit(helpers.zigimg_test_allocator);

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        source_image.pixels.grayscale1[index].value = @truncate(index % 2);
    }

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    const image_file_name = "zigimg_png_grayscale1.png";
    try source_image.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{ .png = .{} });
    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var options = png.DefaultOptions.init(.{});

    var read_image = try png.load(&read_stream, helpers.zigimg_test_allocator, options.get());
    defer read_image.deinit(helpers.zigimg_test_allocator);

    try std.testing.expect(read_image.pixels == .grayscale1);
    try helpers.expectEq(read_image.width, SOURCE_WIDTH);
    try helpers.expectEq(read_image.height, SOURCE_HEIGHT);

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        try helpers.expectEq(read_image.pixels.grayscale1[index].value, @as(u1, @truncate(index % 2)));
    }
}

test "png: Write grayscale2 format" {
    const SOURCE_WIDTH = 457;
    const SOURCE_HEIGHT = 568;

    var source_image = try zigimg.Image.create(helpers.zigimg_test_allocator, SOURCE_WIDTH, SOURCE_HEIGHT, .grayscale2);
    defer source_image.deinit(helpers.zigimg_test_allocator);

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        source_image.pixels.grayscale2[index].value = @truncate(index % 4);
    }

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    const image_file_name = "zigimg_png_grayscale2.png";
    try source_image.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{ .png = .{} });
    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var options = png.DefaultOptions.init(.{});

    var read_image = try png.load(&read_stream, helpers.zigimg_test_allocator, options.get());
    defer read_image.deinit(helpers.zigimg_test_allocator);

    try std.testing.expect(read_image.pixels == .grayscale2);
    try helpers.expectEq(read_image.width, SOURCE_WIDTH);
    try helpers.expectEq(read_image.height, SOURCE_HEIGHT);

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        try helpers.expectEq(read_image.pixels.grayscale2[index].value, @as(u2, @truncate(index % 4)));
    }
}

test "png: Write grayscale4 format" {
    const SOURCE_WIDTH = 457;
    const SOURCE_HEIGHT = 568;

    var source_image = try zigimg.Image.create(helpers.zigimg_test_allocator, SOURCE_WIDTH, SOURCE_HEIGHT, .grayscale4);
    defer source_image.deinit(helpers.zigimg_test_allocator);

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        source_image.pixels.grayscale4[index].value = @truncate(index % 16);
    }

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    const image_file_name = "zigimg_png_grayscale4.png";
    try source_image.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{ .png = .{} });
    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var options = png.DefaultOptions.init(.{});

    var read_image = try png.load(&read_stream, helpers.zigimg_test_allocator, options.get());
    defer read_image.deinit(helpers.zigimg_test_allocator);

    try std.testing.expect(read_image.pixels == .grayscale4);
    try helpers.expectEq(read_image.width, SOURCE_WIDTH);
    try helpers.expectEq(read_image.height, SOURCE_HEIGHT);

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        try helpers.expectEq(read_image.pixels.grayscale4[index].value, @as(u4, @truncate(index % 16)));
    }
}

test "png: Write grayscale8 format" {
    const SOURCE_WIDTH = 502;
    const SOURCE_HEIGHT = 457;

    var source_image = try zigimg.Image.create(helpers.zigimg_test_allocator, SOURCE_WIDTH, SOURCE_HEIGHT, .grayscale8);
    defer source_image.deinit(helpers.zigimg_test_allocator);

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        source_image.pixels.grayscale8[index].value = @truncate(index % 256);
    }

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    const image_file_name = "zigimg_png_grayscale8.png";
    try source_image.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{ .png = .{} });
    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var options = png.DefaultOptions.init(.{});

    var read_image = try png.load(&read_stream, helpers.zigimg_test_allocator, options.get());
    defer read_image.deinit(helpers.zigimg_test_allocator);

    try std.testing.expect(read_image.pixels == .grayscale8);
    try helpers.expectEq(read_image.width, SOURCE_WIDTH);
    try helpers.expectEq(read_image.height, SOURCE_HEIGHT);

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        try helpers.expectEq(read_image.pixels.grayscale8[index].value, @as(u8, @truncate(index % 256)));
    }
}

test "png: Write grayscale8Alpha format" {
    const SOURCE_WIDTH = 567;
    const SOURCE_HEIGHT = 612;

    var source_image = try zigimg.Image.create(helpers.zigimg_test_allocator, SOURCE_WIDTH, SOURCE_HEIGHT, .grayscale8Alpha);
    defer source_image.deinit(helpers.zigimg_test_allocator);

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        source_image.pixels.grayscale8Alpha[index].value = @truncate(index % 256);
        source_image.pixels.grayscale8Alpha[index].alpha = @truncate(index % 256);
    }

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    const image_file_name = "zigimg_png_grayscale8Alpha.png";
    try source_image.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{ .png = .{} });
    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var options = png.DefaultOptions.init(.{});

    var read_image = try png.load(&read_stream, helpers.zigimg_test_allocator, options.get());
    defer read_image.deinit(helpers.zigimg_test_allocator);

    try std.testing.expect(read_image.pixels == .grayscale8Alpha);
    try helpers.expectEq(read_image.width, SOURCE_WIDTH);
    try helpers.expectEq(read_image.height, SOURCE_HEIGHT);

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        try helpers.expectEq(read_image.pixels.grayscale8Alpha[index].value, @as(u8, @truncate(index % 256)));
        try helpers.expectEq(read_image.pixels.grayscale8Alpha[index].alpha, @as(u8, @truncate(index % 256)));
    }
}

test "png: Write grayscale16 format" {
    const SOURCE_WIDTH = 534;
    const SOURCE_HEIGHT = 567;

    var source_image = try zigimg.Image.create(helpers.zigimg_test_allocator, SOURCE_WIDTH, SOURCE_HEIGHT, .grayscale16);
    defer source_image.deinit(helpers.zigimg_test_allocator);

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        source_image.pixels.grayscale16[index].value = @truncate(index % 65535);
    }

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    const image_file_name = "zigimg_png_grayscale16.png";
    try source_image.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{ .png = .{} });
    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var options = png.DefaultOptions.init(.{});

    var read_image = try png.load(&read_stream, helpers.zigimg_test_allocator, options.get());
    defer read_image.deinit(helpers.zigimg_test_allocator);

    try std.testing.expect(read_image.pixels == .grayscale16);
    try helpers.expectEq(read_image.width, SOURCE_WIDTH);
    try helpers.expectEq(read_image.height, SOURCE_HEIGHT);

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        try helpers.expectEq(read_image.pixels.grayscale16[index].value, @as(u16, @truncate(index % 65535)));
    }
}

test "png: Write grayscale16Alpha format" {
    const SOURCE_WIDTH = 467;
    const SOURCE_HEIGHT = 658;

    var source_image = try zigimg.Image.create(helpers.zigimg_test_allocator, SOURCE_WIDTH, SOURCE_HEIGHT, .grayscale16Alpha);
    defer source_image.deinit(helpers.zigimg_test_allocator);

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        source_image.pixels.grayscale16Alpha[index].value = @truncate(index % 65535);
        source_image.pixels.grayscale16Alpha[index].alpha = @truncate(index % 65535);
    }

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    const image_file_name = "zigimg_png_grayscale16Alpha.png";
    try source_image.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{ .png = .{} });
    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var options = png.DefaultOptions.init(.{});

    var read_image = try png.load(&read_stream, helpers.zigimg_test_allocator, options.get());
    defer read_image.deinit(helpers.zigimg_test_allocator);

    try std.testing.expect(read_image.pixels == .grayscale16Alpha);
    try helpers.expectEq(read_image.width, SOURCE_WIDTH);
    try helpers.expectEq(read_image.height, SOURCE_HEIGHT);

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        try helpers.expectEq(read_image.pixels.grayscale16Alpha[index].value, @as(u16, @truncate(index % 65535)));
        try helpers.expectEq(read_image.pixels.grayscale16Alpha[index].alpha, @as(u16, @truncate(index % 65535)));
    }
}

test "png: Write rgb24 format" {
    const SOURCE_WIDTH = 512;
    const SOURCE_HEIGHT = 512;

    var source_image = try zigimg.Image.create(helpers.zigimg_test_allocator, SOURCE_WIDTH, SOURCE_HEIGHT, .rgb24);
    defer source_image.deinit(helpers.zigimg_test_allocator);

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        source_image.pixels.rgb24[index].r = @truncate(index % 256);
        source_image.pixels.rgb24[index].g = @truncate(index % 128);
        source_image.pixels.rgb24[index].b = @truncate(index % 64);
    }

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    const image_file_name = "zigimg_png_rgb24.png";
    try source_image.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{ .png = .{} });
    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var options = png.DefaultOptions.init(.{});

    var read_image = try png.load(&read_stream, helpers.zigimg_test_allocator, options.get());
    defer read_image.deinit(helpers.zigimg_test_allocator);

    try std.testing.expect(read_image.pixels == .rgb24);
    try helpers.expectEq(read_image.width, SOURCE_WIDTH);
    try helpers.expectEq(read_image.height, SOURCE_HEIGHT);

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        try helpers.expectEq(read_image.pixels.rgb24[index].r, @as(u8, @truncate(index % 256)));
        try helpers.expectEq(read_image.pixels.rgb24[index].g, @as(u8, @truncate(index % 128)));
        try helpers.expectEq(read_image.pixels.rgb24[index].b, @as(u8, @truncate(index % 64)));
    }
}

test "png: Write rgba32 format" {
    const SOURCE_WIDTH = 470;
    const SOURCE_HEIGHT = 327;

    var source_image = try zigimg.Image.create(helpers.zigimg_test_allocator, SOURCE_WIDTH, SOURCE_HEIGHT, .rgba32);
    defer source_image.deinit(helpers.zigimg_test_allocator);

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        source_image.pixels.rgba32[index].r = @truncate(index % 256);
        source_image.pixels.rgba32[index].g = @truncate(index % 128);
        source_image.pixels.rgba32[index].b = @truncate(index % 64);
        source_image.pixels.rgba32[index].a = @truncate(index % 256);
    }

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    const image_file_name = "zigimg_png_rgba32.png";
    try source_image.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{ .png = .{} });
    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var options = png.DefaultOptions.init(.{});

    var read_image = try png.load(&read_stream, helpers.zigimg_test_allocator, options.get());
    defer read_image.deinit(helpers.zigimg_test_allocator);

    try std.testing.expect(read_image.pixels == .rgba32);
    try helpers.expectEq(read_image.width, SOURCE_WIDTH);
    try helpers.expectEq(read_image.height, SOURCE_HEIGHT);

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        try helpers.expectEq(read_image.pixels.rgba32[index].r, @as(u8, @truncate(index % 256)));
        try helpers.expectEq(read_image.pixels.rgba32[index].g, @as(u8, @truncate(index % 128)));
        try helpers.expectEq(read_image.pixels.rgba32[index].b, @as(u8, @truncate(index % 64)));
        try helpers.expectEq(read_image.pixels.rgba32[index].a, @as(u8, @truncate(index % 256)));
    }
}

test "png: Write rgb48 format" {
    const SOURCE_WIDTH = 453;
    const SOURCE_HEIGHT = 217;

    var source_image = try zigimg.Image.create(helpers.zigimg_test_allocator, SOURCE_WIDTH, SOURCE_HEIGHT, .rgb48);
    defer source_image.deinit(helpers.zigimg_test_allocator);

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        source_image.pixels.rgb48[index].r = @truncate(index % 65535);
        source_image.pixels.rgb48[index].g = @truncate(index % 32767);
        source_image.pixels.rgb48[index].b = @truncate(index % 21845);
    }

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    const image_file_name = "zigimg_png_rgb48.png";
    try source_image.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{ .png = .{} });
    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var options = png.DefaultOptions.init(.{});

    var read_image = try png.load(&read_stream, helpers.zigimg_test_allocator, options.get());
    defer read_image.deinit(helpers.zigimg_test_allocator);

    try std.testing.expect(read_image.pixels == .rgb48);
    try helpers.expectEq(read_image.width, SOURCE_WIDTH);
    try helpers.expectEq(read_image.height, SOURCE_HEIGHT);

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        try helpers.expectEq(read_image.pixels.rgb48[index].r, @as(u16, @truncate(index % 65535)));
        try helpers.expectEq(read_image.pixels.rgb48[index].g, @as(u16, @truncate(index % 32767)));
        try helpers.expectEq(read_image.pixels.rgb48[index].b, @as(u16, @truncate(index % 21845)));
    }
}

test "png: Write rgba64 format" {
    const SOURCE_WIDTH = 556;
    const SOURCE_HEIGHT = 464;

    var source_image = try zigimg.Image.create(helpers.zigimg_test_allocator, SOURCE_WIDTH, SOURCE_HEIGHT, .rgba64);
    defer source_image.deinit(helpers.zigimg_test_allocator);

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        source_image.pixels.rgba64[index].r = @truncate(index % 65535);
        source_image.pixels.rgba64[index].g = @truncate(index % 32767);
        source_image.pixels.rgba64[index].b = @truncate(index % 21845);
        source_image.pixels.rgba64[index].a = @truncate(index % 65535);
    }

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    const image_file_name = "zigimg_png_rgba64.png";
    try source_image.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{ .png = .{} });
    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var options = png.DefaultOptions.init(.{});

    var read_image = try png.load(&read_stream, helpers.zigimg_test_allocator, options.get());
    defer read_image.deinit(helpers.zigimg_test_allocator);

    try std.testing.expect(read_image.pixels == .rgba64);
    try helpers.expectEq(read_image.width, SOURCE_WIDTH);
    try helpers.expectEq(read_image.height, SOURCE_HEIGHT);

    for (0..(SOURCE_WIDTH * SOURCE_HEIGHT)) |index| {
        try helpers.expectEq(read_image.pixels.rgba64[index].r, @as(u16, @truncate(index % 65535)));
        try helpers.expectEq(read_image.pixels.rgba64[index].g, @as(u16, @truncate(index % 32767)));
        try helpers.expectEq(read_image.pixels.rgba64[index].b, @as(u16, @truncate(index % 21845)));
        try helpers.expectEq(read_image.pixels.rgba64[index].a, @as(u16, @truncate(index % 65535)));
    }
}

test "png: read an interlaced image taller than 248 pixels" {
    const width = 8;
    const height = 300;
    const start_x = [7]usize{ 0, 4, 0, 2, 0, 1, 0 };
    const start_y = [7]usize{ 0, 0, 4, 0, 2, 0, 1 };
    const x_increment = [7]usize{ 8, 8, 4, 4, 2, 2, 1 };
    const y_increment = [7]usize{ 8, 8, 8, 4, 4, 2, 2 };

    // Every row of a pass is prefixed by its filter type
    var raw_data: std.ArrayList(u8) = .empty;
    defer raw_data.deinit(helpers.zigimg_test_allocator);
    for (0..7) |pass| {
        var y = start_y[pass];
        while (y < height) : (y += y_increment[pass]) {
            try raw_data.append(helpers.zigimg_test_allocator, 0);

            var x = start_x[pass];
            while (x < width) : (x += x_increment[pass]) {
                try raw_data.append(helpers.zigimg_test_allocator, @truncate(y * 3 + x));
            }
        }
    }

    var file_data = std.Io.Writer.Allocating.init(helpers.zigimg_test_allocator);
    defer file_data.deinit();
    const writer = &file_data.writer;

    try writer.writeAll("\x89PNG\r\n\x1a\n");
    // 8-bit grayscale, Adam7 interlacing
    try writePngChunk(writer, "IHDR", &.{ 0, 0, 0, width, 0, 0, height >> 8, height & 0xff, 8, 0, 0, 0, 1 });

    // zlib stream with a single stored block
    const length: u16 = @intCast(raw_data.items.len);
    var zlib_data: std.ArrayList(u8) = .empty;
    defer zlib_data.deinit(helpers.zigimg_test_allocator);
    try zlib_data.appendSlice(helpers.zigimg_test_allocator, &.{ 0x78, 0x01, 0x01 });
    try zlib_data.appendSlice(helpers.zigimg_test_allocator, &std.mem.toBytes(std.mem.nativeToLittle(u16, length)));
    try zlib_data.appendSlice(helpers.zigimg_test_allocator, &std.mem.toBytes(std.mem.nativeToLittle(u16, ~length)));
    try zlib_data.appendSlice(helpers.zigimg_test_allocator, raw_data.items);
    try zlib_data.appendSlice(helpers.zigimg_test_allocator, &std.mem.toBytes(std.mem.nativeToBig(u32, std.hash.Adler32.hash(raw_data.items))));
    try writePngChunk(writer, "IDAT", zlib_data.items);
    try writePngChunk(writer, "IEND", "");

    var read_stream = zigimg.io.ReadStream.initMemory(file_data.written());

    var default_options = png.DefaultOptions.init(.{});
    var image = try png.load(&read_stream, helpers.zigimg_test_allocator, default_options.get());
    defer image.deinit(helpers.zigimg_test_allocator);

    try helpers.expectEq(image.height, height);
    for (0..height) |y| {
        for (0..width) |x| {
            try helpers.expectEq(image.pixels.grayscale8[y * width + x].value, @as(u8, @truncate(y * 3 + x)));
        }
    }
}

fn writePngChunk(writer: *std.Io.Writer, name: *const [4]u8, data: []const u8) !void {
    try writer.writeInt(u32, @intCast(data.len), .big);
    try writer.writeAll(name);
    try writer.writeAll(data);

    var crc = std.hash.Crc32.init();
    crc.update(name);
    crc.update(data);
    try writer.writeInt(u32, crc.final(), .big);
}

test "png: Official Test Suite" {
    try testWithDir(helpers.fixtures_path ++ "png/", true);
}

// Useful to quickly test everything on full dir of images
pub fn testWithDir(directory: []const u8, test_md5_signature: bool) !void {
    var test_dir_opt = std.Io.Dir.cwd().openDir(test_io, directory, .{ .access_sub_paths = false, .follow_symlinks = false, .iterate = true }) catch null;
    if (test_dir_opt) |*test_dir| {
        defer test_dir.close(test_io);

        var it = test_dir.iterate();
        if (test_md5_signature) {
            std.debug.print("\n", .{});
        }
        while (try it.next(test_io)) |entry| {
            if (entry.kind != .file or !std.mem.eql(u8, std.fs.path.extension(entry.name), ".png")) {
                continue;
            }

            if (test_md5_signature) {
                std.debug.print("Testing file {s} ... ", .{entry.name});
            }

            var test_file = try test_dir.openFile(test_io, entry.name, .{ .mode = .read_only });
            defer test_file.close(test_io);

            var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
            var read_stream = zigimg.io.ReadStream.initFile(test_io, test_file, read_buffer[0..]);

            if (entry.name[0] == 'x' and entry.name[2] != 't' and entry.name[2] != 's') {
                try std.testing.expectError(zigimg.Image.ReadError.InvalidData, png.loadHeader(&read_stream));
                if (test_md5_signature) {
                    std.debug.print("OK\n", .{});
                }
                continue;
            }

            var default_options = png.DefaultOptions.init(.{});
            var header = try png.loadHeader(&read_stream);
            if (entry.name[0] == 'x') {
                const error_result = png.loadWithHeader(&read_stream, &header, std.testing.allocator, default_options.get());
                try std.testing.expectError(zigimg.Image.ReadError.InvalidData, error_result);
                if (test_md5_signature) {
                    std.debug.print("OK\n", .{});
                }
                continue;
            }

            var result = try png.loadWithHeader(&read_stream, &header, std.testing.allocator, default_options.get());
            defer result.deinit(std.testing.allocator);

            if (!test_md5_signature) {
                continue;
            }

            const result_bytes = result.asBytes();
            var md5_val: [16]u8 = undefined;
            std.crypto.hash.Md5.hash(result_bytes, &md5_val, .{});

            const len = entry.name.len;
            var test_data_name: [200]u8 = undefined;
            @memcpy(test_data_name[0 .. len - 3], entry.name[0 .. len - 3]);
            @memcpy(test_data_name[len - 3 .. len], "tsd");

            // Read test data and check with it
            if (test_dir.openFile(test_io, test_data_name[0..len], .{ .mode = .read_only })) |test_data_file| {
                defer test_data_file.close(test_io);

                var test_read_buffer: [512]u8 = undefined;
                var test_file_reader = test_data_file.reader(test_io, test_read_buffer[0..]);
                var test_reader = &test_file_reader.interface;

                var expected_md5: [16]u8 = undefined;

                const str_format = try test_reader.takeDelimiterExclusive('\n');
                const expected_pixel_format = std.meta.stringToEnum(zigimg.PixelFormat, str_format).?;
                _ = try test_reader.discardAll(1); // we can safely discard the '\n'
                const str_md5 = try test_reader.takeDelimiterExclusive('\n');
                _ = try std.fmt.hexToBytes(expected_md5[0..], str_md5);
                try std.testing.expectEqual(expected_pixel_format, std.meta.activeTag(result));
                try std.testing.expectEqualSlices(u8, expected_md5[0..], md5_val[0..]); // catch std.debug.print("MD5 Expected: {s} Got {s}\n", .{std.fmt.fmtSliceHexUpper(expected_md5[0..]), std.fmt.fmtSliceHexUpper(md5_val[0..])});
            } else |_| {
                // If there is no test data assume test is correct and write it out
                try writeTestData(test_dir, test_data_name[0..len], &result, md5_val[0..]);
            }

            if (test_md5_signature) {
                std.debug.print("OK\n", .{});
            }

            // Write Raw bytes
            // std.mem.copyForwards(u8, tst_data_name[len - 3 .. len + 1], "data");
            // var rawoutput = try idir.createFile(tst_data_name[0 .. len + 1], .{});
            // defer rawoutput.close();
            // try rawoutput.writeAll(result_bytes);
        }
    }
}

fn writeTestData(dir: *std.Io.Dir, test_data_name: []const u8, result: *zigimg.color.PixelStorage, md5_value: []const u8) !void {
    const test_output = try dir.createFile(test_io, test_data_name, .{});
    defer test_output.close(test_io);

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var file_writer = test_output.writer(test_io, write_buffer[0..]);
    var writer = &file_writer.interface;

    try writer.print("{s}\n{X}", .{ @tagName(result.*), md5_value });

    try writer.flush();
}

test "png: InfoProcessor on Png Test suite" {
    const directory = helpers.fixtures_path ++ "png/";

    const test_dir_opt = std.Io.Dir.cwd().openDir(test_io, directory, .{ .access_sub_paths = false, .follow_symlinks = false, .iterate = true }) catch null;
    if (test_dir_opt) |*test_dir| {
        defer test_dir.close(test_io);
        var it = test_dir.iterate();

        var info_buffer: [16384]u8 = undefined;

        while (try it.next(test_io)) |entry| {
            if (entry.kind != .file or !std.mem.eql(u8, std.fs.path.extension(entry.name), ".png")) {
                continue;
            }

            var info_stream = zigimg.io.WriteStream.initMemory(info_buffer[0..]);
            var options = png.InfoProcessor.PngInfoOptions.init(png.InfoProcessor.init(info_stream.writer()));

            var test_file = try test_dir.openFile(test_io, entry.name, .{ .mode = .read_only });
            defer test_file.close(test_io);

            var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
            var read_stream = zigimg.io.ReadStream.initFile(test_io, test_file, read_buffer[0..]);
            if (entry.name[0] == 'x') {
                continue;
            }

            var result = try png.load(&read_stream, std.testing.allocator, options.get());
            defer result.deinit(helpers.zigimg_test_allocator);

            const len = entry.name.len + 1;
            var test_data_name: [50]u8 = undefined;
            @memcpy(test_data_name[0 .. len - 4], entry.name[0 .. len - 4]);
            @memcpy(test_data_name[len - 4 .. len], "info");

            // Read test data and check with it
            if (test_dir.openFile(test_io, test_data_name[0..len], .{ .mode = .read_only })) |test_data_file| {
                defer test_data_file.close(test_io);

                var expected_data_buffer: [16384]u8 = undefined;

                var test_read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
                var file_reader = test_data_file.reader(test_io, test_read_buffer[0..]);
                var reader = &file_reader.interface;

                const loaded = try reader.readSliceShort(expected_data_buffer[0..]);

                try std.testing.expectEqualSlices(u8, expected_data_buffer[0..loaded], info_buffer[0..loaded]);
            } else |_| {
                // If there is no test data assume test is correct and write it out
                var test_output_file = try test_dir.createFile(test_io, test_data_name[0..len], .{});
                defer test_output_file.close(test_io);

                var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
                var file_writer = test_output_file.writer(test_io, write_buffer[0..]);
                var writer = &file_writer.interface;

                try writer.writeAll(info_buffer[0..@intCast(info_stream.getPos())]);
            }
        }
    }
}
