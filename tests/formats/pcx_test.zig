const helpers = @import("../helpers.zig");
const pcx = zigimg.formats.pcx;
const std = @import("std");
const zigimg = @import("zigimg");

const test_io = std.testing.io;
const toU8 = zigimg.color.ScaleValue(u8);

test "PCX indexed1 (linear)" {
    const file = try helpers.testOpenFile(test_io, helpers.fixtures_path ++ "pcx/test-bpp1.pcx");
    defer file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, file, read_buffer[0..]);

    var pcx_file = pcx.PCX{};

    const pixels = try pcx_file.read(helpers.zigimg_test_allocator, &read_stream);
    defer pixels.deinit(helpers.zigimg_test_allocator);

    try helpers.expectEq(pcx_file.width(), 27);
    try helpers.expectEq(pcx_file.height(), 27);
    try helpers.expectEq(try pcx_file.pixelFormat(), .indexed1);

    try std.testing.expect(pixels == .indexed1);

    try helpers.expectEq(pixels.indexed1.indices[0], 0);
    try helpers.expectEq(pixels.indexed1.indices[15], 1);
    try helpers.expectEq(pixels.indexed1.indices[18], 1);
    try helpers.expectEq(pixels.indexed1.indices[19], 1);
    try helpers.expectEq(pixels.indexed1.indices[20], 1);
    try helpers.expectEq(pixels.indexed1.indices[22 * 27 + 11], 1);

    const palette0 = pixels.indexed1.palette[0];

    try helpers.expectEq(palette0.r, 102);
    try helpers.expectEq(palette0.g, 90);
    try helpers.expectEq(palette0.b, 155);

    const palette1 = pixels.indexed1.palette[1];

    try helpers.expectEq(palette1.r, 115);
    try helpers.expectEq(palette1.g, 137);
    try helpers.expectEq(palette1.b, 106);
}

test "PCX indexed4 (linear)" {
    const file = try helpers.testOpenFile(test_io, helpers.fixtures_path ++ "pcx/test-bpp4.pcx");
    defer file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, file, read_buffer[0..]);

    var pcx_file = pcx.PCX{};

    const pixels = try pcx_file.read(helpers.zigimg_test_allocator, &read_stream);
    defer pixels.deinit(helpers.zigimg_test_allocator);

    try helpers.expectEq(pcx_file.width(), 27);
    try helpers.expectEq(pcx_file.height(), 27);
    try helpers.expectEq(try pcx_file.pixelFormat(), .indexed4);

    try std.testing.expect(pixels == .indexed4);

    try helpers.expectEq(pixels.indexed4.indices[0], 1);
    try helpers.expectEq(pixels.indexed4.indices[1], 9);
    try helpers.expectEq(pixels.indexed4.indices[2], 0);
    try helpers.expectEq(pixels.indexed4.indices[3], 0);
    try helpers.expectEq(pixels.indexed4.indices[4], 4);
    try helpers.expectEq(pixels.indexed4.indices[14 * 27 + 9], 6);
    try helpers.expectEq(pixels.indexed4.indices[25 * 27 + 25], 7);

    const palette0 = pixels.indexed4.palette[0];

    try helpers.expectEq(palette0.r, 0x5e);
    try helpers.expectEq(palette0.g, 0x37);
    try helpers.expectEq(palette0.b, 0x97);

    const palette15 = pixels.indexed4.palette[15];

    try helpers.expectEq(palette15.r, 0x60);
    try helpers.expectEq(palette15.g, 0xb5);
    try helpers.expectEq(palette15.b, 0x68);
}

test "PCX indexed8 (linear)" {
    const file = try helpers.testOpenFile(test_io, helpers.fixtures_path ++ "pcx/test-bpp8.pcx");
    defer file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, file, read_buffer[0..]);

    var pcx_file = pcx.PCX{};

    const pixels = try pcx_file.read(helpers.zigimg_test_allocator, &read_stream);
    defer pixels.deinit(helpers.zigimg_test_allocator);

    try helpers.expectEq(pcx_file.width(), 27);
    try helpers.expectEq(pcx_file.height(), 27);
    try helpers.expectEq(try pcx_file.pixelFormat(), .indexed8);

    try std.testing.expect(pixels == .indexed8);

    try helpers.expectEq(pixels.indexed8.indices[0], 37);
    try helpers.expectEq(pixels.indexed8.indices[3 * 27 + 15], 60);
    try helpers.expectEq(pixels.indexed8.indices[26 * 27 + 26], 254);

    const palette0 = pixels.indexed8.palette[0];

    try helpers.expectEq(palette0.r, 0x46);
    try helpers.expectEq(palette0.g, 0x1c);
    try helpers.expectEq(palette0.b, 0x71);

    const palette15 = pixels.indexed8.palette[15];

    try helpers.expectEq(palette15.r, 0x41);
    try helpers.expectEq(palette15.g, 0x49);
    try helpers.expectEq(palette15.b, 0x30);

    const palette219 = pixels.indexed8.palette[219];

    try helpers.expectEq(palette219.r, 0x61);
    try helpers.expectEq(palette219.g, 0x8e);
    try helpers.expectEq(palette219.b, 0xc3);
}

test "PCX indexed24 (planar)" {
    const file = try helpers.testOpenFile(test_io, helpers.fixtures_path ++ "pcx/test-bpp24.pcx");
    defer file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, file, read_buffer[0..]);

    var pcx_file = pcx.PCX{};

    const pixels = try pcx_file.read(helpers.zigimg_test_allocator, &read_stream);
    defer pixels.deinit(helpers.zigimg_test_allocator);

    try helpers.expectEq(pcx_file.header.planes, 3);
    try helpers.expectEq(pcx_file.header.bpp, 8);

    try helpers.expectEq(pcx_file.width(), 27);
    try helpers.expectEq(pcx_file.height(), 27);
    try helpers.expectEq(try pcx_file.pixelFormat(), .rgb24);

    try std.testing.expect(pixels == .rgb24);

    try helpers.expectEq(pixels.rgb24[0].r, 0x34);
    try helpers.expectEq(pixels.rgb24[0].g, 0x53);
    try helpers.expectEq(pixels.rgb24[0].b, 0x9f);

    try helpers.expectEq(pixels.rgb24[1].r, 0x32);
    try helpers.expectEq(pixels.rgb24[1].g, 0x5b);
    try helpers.expectEq(pixels.rgb24[1].b, 0x96);

    try helpers.expectEq(pixels.rgb24[26].r, 0xa8);
    try helpers.expectEq(pixels.rgb24[26].g, 0x5a);
    try helpers.expectEq(pixels.rgb24[26].b, 0x78);

    try helpers.expectEq(pixels.rgb24[27].r, 0x2e);
    try helpers.expectEq(pixels.rgb24[27].g, 0x54);
    try helpers.expectEq(pixels.rgb24[27].b, 0x99);

    try helpers.expectEq(pixels.rgb24[26 * 27 + 26].r, 0x88);
    try helpers.expectEq(pixels.rgb24[26 * 27 + 26].g, 0xb7);
    try helpers.expectEq(pixels.rgb24[26 * 27 + 26].b, 0x55);
}

test "Write PCX indexed1 (odd width)" {
    const image_file_name = "zigimg_pcx_indexed1_odd.pcx";

    var source_file = try helpers.testOpenFile(test_io, helpers.fixtures_path ++ "pcx/test-bpp1.pcx");
    defer source_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var source_image = try zigimg.Image.fromFile(helpers.zigimg_test_allocator, test_io, source_file, read_buffer[0..]);
    defer source_image.deinit(helpers.zigimg_test_allocator);

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    try source_image.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{
        .pcx = .{},
    });

    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var pcx_file = pcx.PCX{};

    const pixels = try pcx_file.read(helpers.zigimg_test_allocator, &read_stream);
    defer pixels.deinit(helpers.zigimg_test_allocator);

    try helpers.expectEq(pcx_file.width(), 27);
    try helpers.expectEq(pcx_file.height(), 27);
    try helpers.expectEq(try pcx_file.pixelFormat(), .indexed1);

    try std.testing.expect(pixels == .indexed1);

    const image_size = source_image.width * source_image.height;

    for (0..image_size) |index| {
        try helpers.expectEq(pixels.indexed1.indices[index], source_image.pixels.indexed1.indices[index]);
    }

    for (0..pixels.indexed1.palette.len) |index| {
        try helpers.expectEq(pixels.indexed1.palette[index].r, source_image.pixels.indexed1.palette[index].r);
        try helpers.expectEq(pixels.indexed1.palette[index].g, source_image.pixels.indexed1.palette[index].g);
        try helpers.expectEq(pixels.indexed1.palette[index].b, source_image.pixels.indexed1.palette[index].b);
        try helpers.expectEq(pixels.indexed1.palette[index].a, 255);
    }
}

test "Write PCX indexed 1 (even width)" {
    const image_width = 256;
    const image_height = 256;
    const checker_size = 32;

    var image_pattern = try zigimg.Image.create(helpers.zigimg_test_allocator, image_width, image_height, .indexed1);
    defer image_pattern.deinit(helpers.zigimg_test_allocator);

    // Generate palette
    image_pattern.pixels.indexed1.palette[0] = zigimg.color.Rgba32.from.rgb(0, 0, 0);
    image_pattern.pixels.indexed1.palette[1] = zigimg.color.Rgba32.from.rgb(255, 255, 255);

    // Generate pattern
    for (0..image_height) |y| {
        const stride = y * image_width;

        const y_pattern = (y / checker_size) & 0x1;

        for (0..image_width) |x| {
            const x_pattern = (x / checker_size) & 0x1;

            image_pattern.pixels.indexed1.indices[stride + x] = @truncate(~(y_pattern ^ x_pattern));
        }
    }

    const image_file_name = "zigimg_pcx_indexed1_even.pcx";

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    try image_pattern.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{
        .pcx = .{},
    });
    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var pcx_file = pcx.PCX{};

    const pixels = try pcx_file.read(helpers.zigimg_test_allocator, &read_stream);
    defer pixels.deinit(helpers.zigimg_test_allocator);

    try helpers.expectEq(pcx_file.width(), image_width);
    try helpers.expectEq(pcx_file.height(), image_height);
    try helpers.expectEq(try pcx_file.pixelFormat(), .indexed1);

    try std.testing.expect(pixels == .indexed1);

    // Check indices
    const image_size = image_pattern.width * image_pattern.height;
    for (0..image_size) |index| {
        try helpers.expectEq(pixels.indexed1.indices[index], image_pattern.pixels.indexed1.indices[index]);
    }

    // Check palette
    for (0..pixels.indexed1.palette.len) |index| {
        try helpers.expectEq(pixels.indexed1.palette[index].r, image_pattern.pixels.indexed1.palette[index].r);
        try helpers.expectEq(pixels.indexed1.palette[index].g, image_pattern.pixels.indexed1.palette[index].g);
        try helpers.expectEq(pixels.indexed1.palette[index].b, image_pattern.pixels.indexed1.palette[index].b);
        try helpers.expectEq(pixels.indexed1.palette[index].a, 255);
    }
}

test "Write PCX indexed4 (odd width)" {
    const image_file_name = "zigimg_pcx_indexed4_odd.pcx";

    var source_file = try helpers.testOpenFile(test_io, helpers.fixtures_path ++ "pcx/test-bpp4.pcx");
    defer source_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var source_image = try zigimg.Image.fromFile(helpers.zigimg_test_allocator, test_io, source_file, read_buffer[0..]);
    defer source_image.deinit(helpers.zigimg_test_allocator);

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    try source_image.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{
        .pcx = .{},
    });

    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var pcx_file = pcx.PCX{};

    const pixels = try pcx_file.read(helpers.zigimg_test_allocator, &read_stream);
    defer pixels.deinit(helpers.zigimg_test_allocator);

    try helpers.expectEq(pcx_file.width(), 27);
    try helpers.expectEq(pcx_file.height(), 27);
    try helpers.expectEq(try pcx_file.pixelFormat(), .indexed4);

    try std.testing.expect(pixels == .indexed4);

    const image_size = source_image.width * source_image.height;
    for (0..image_size) |index| {
        try helpers.expectEq(pixels.indexed4.indices[index], source_image.pixels.indexed4.indices[index]);
    }

    for (0..pixels.indexed4.palette.len) |index| {
        try helpers.expectEq(pixels.indexed4.palette[index].r, source_image.pixels.indexed4.palette[index].r);
        try helpers.expectEq(pixels.indexed4.palette[index].g, source_image.pixels.indexed4.palette[index].g);
        try helpers.expectEq(pixels.indexed4.palette[index].b, source_image.pixels.indexed4.palette[index].b);
        try helpers.expectEq(pixels.indexed4.palette[index].a, 255);
    }
}

test "Write PCX indexed 4 (even width)" {
    var rainbow_test = try zigimg.Image.create(helpers.zigimg_test_allocator, 16, 16, .indexed4);
    defer rainbow_test.deinit(helpers.zigimg_test_allocator);

    // Generate palette
    const colors_per_channel = 16 / 3;
    for (0..16) |index| {
        const current_step = index % colors_per_channel;
        const current_channel = index / colors_per_channel;
        const current_intensity = toU8(@as(f32, @floatFromInt(current_step)) / @as(f32, @floatFromInt(colors_per_channel)));
        rainbow_test.pixels.indexed4.palette[index].a = 255;
        switch (current_channel) {
            0 => rainbow_test.pixels.indexed4.palette[index].r = current_intensity,
            1 => rainbow_test.pixels.indexed4.palette[index].g = current_intensity,
            2, 3 => rainbow_test.pixels.indexed4.palette[index].b = current_intensity,
            else => {},
        }
    }

    // Generate pattern
    for (0..16) |y| {
        const stride = y * 16;
        for (0..16) |x| {
            rainbow_test.pixels.indexed4.indices[stride + x] = @truncate(y);
        }
    }

    const image_file_name = "zigimg_pcx_indexed4_even.pcx";

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    try rainbow_test.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{
        .pcx = .{},
    });
    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var pcx_file = pcx.PCX{};

    const pixels = try pcx_file.read(helpers.zigimg_test_allocator, &read_stream);
    defer pixels.deinit(helpers.zigimg_test_allocator);

    try helpers.expectEq(pcx_file.width(), 16);
    try helpers.expectEq(pcx_file.height(), 16);
    try helpers.expectEq(try pcx_file.pixelFormat(), .indexed4);

    try std.testing.expect(pixels == .indexed4);

    const image_size = rainbow_test.width * rainbow_test.height;
    for (0..image_size) |index| {
        try helpers.expectEq(pixels.indexed4.indices[index], rainbow_test.pixels.indexed4.indices[index]);
    }

    for (0..pixels.indexed4.palette.len) |index| {
        try helpers.expectEq(pixels.indexed4.palette[index].r, rainbow_test.pixels.indexed4.palette[index].r);
        try helpers.expectEq(pixels.indexed4.palette[index].g, rainbow_test.pixels.indexed4.palette[index].g);
        try helpers.expectEq(pixels.indexed4.palette[index].b, rainbow_test.pixels.indexed4.palette[index].b);
        try helpers.expectEq(pixels.indexed4.palette[index].a, 255);
    }
}

test "Write PCX indexed8 (odd width)" {
    const image_file_name = "zigimg_pcx_indexed8_odd.pcx";

    var source_file = try helpers.testOpenFile(test_io, helpers.fixtures_path ++ "pcx/test-bpp8.pcx");
    defer source_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var source_image = try zigimg.Image.fromFile(helpers.zigimg_test_allocator, test_io, source_file, read_buffer[0..]);
    defer source_image.deinit(helpers.zigimg_test_allocator);

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    try source_image.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{
        .pcx = .{},
    });

    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var pcx_file = pcx.PCX{};

    const pixels = try pcx_file.read(helpers.zigimg_test_allocator, &read_stream);
    defer pixels.deinit(helpers.zigimg_test_allocator);

    const image_size = source_image.width * source_image.height;
    for (0..image_size) |index| {
        try helpers.expectEq(pixels.indexed8.indices[index], source_image.pixels.indexed8.indices[index]);
    }

    for (0..pixels.indexed8.palette.len) |index| {
        try helpers.expectEq(pixels.indexed8.palette[index].r, source_image.pixels.indexed8.palette[index].r);
        try helpers.expectEq(pixels.indexed8.palette[index].g, source_image.pixels.indexed8.palette[index].g);
        try helpers.expectEq(pixels.indexed8.palette[index].b, source_image.pixels.indexed8.palette[index].b);
        try helpers.expectEq(pixels.indexed8.palette[index].a, 255);
    }
}

test "Write PCX indexed 8 (even width)" {
    var rainbow_test = try zigimg.Image.create(helpers.zigimg_test_allocator, 256, 256, .indexed8);
    defer rainbow_test.deinit(helpers.zigimg_test_allocator);

    // Generate palette
    const colors_per_channel = 256 / 3;
    for (0..255) |index| {
        const current_step = index % colors_per_channel;
        const current_channel = index / colors_per_channel;
        const current_intensity = toU8(@as(f32, @floatFromInt(current_step)) / @as(f32, colors_per_channel));

        rainbow_test.pixels.indexed8.palette[index].r = 0;
        rainbow_test.pixels.indexed8.palette[index].g = 0;
        rainbow_test.pixels.indexed8.palette[index].b = 0;
        rainbow_test.pixels.indexed8.palette[index].a = 255;
        switch (current_channel) {
            0 => rainbow_test.pixels.indexed8.palette[index].r = current_intensity,
            1 => rainbow_test.pixels.indexed8.palette[index].g = current_intensity,
            2, 3 => rainbow_test.pixels.indexed8.palette[index].b = current_intensity,
            else => {},
        }
    }

    // Generate pattern
    for (0..255) |y| {
        const stride = y * 256;
        for (0..255) |x| {
            rainbow_test.pixels.indexed8.indices[stride + x] = @truncate(y);
        }
    }

    const image_file_name = "zigimg_pcx_indexed8_even.pcx";

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    try rainbow_test.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{
        .pcx = .{},
    });
    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var pcx_file = pcx.PCX{};

    const pixels = try pcx_file.read(helpers.zigimg_test_allocator, &read_stream);
    defer pixels.deinit(helpers.zigimg_test_allocator);

    try helpers.expectEq(pcx_file.width(), 256);
    try helpers.expectEq(pcx_file.height(), 256);
    try helpers.expectEq(try pcx_file.pixelFormat(), .indexed8);

    try std.testing.expect(pixels == .indexed8);

    const image_size = rainbow_test.width * rainbow_test.height;
    for (0..image_size) |index| {
        try helpers.expectEq(pixels.indexed8.indices[index], rainbow_test.pixels.indexed8.indices[index]);
    }

    for (0..pixels.indexed8.palette.len) |index| {
        try helpers.expectEq(pixels.indexed8.palette[index].r, rainbow_test.pixels.indexed8.palette[index].r);
        try helpers.expectEq(pixels.indexed8.palette[index].g, rainbow_test.pixels.indexed8.palette[index].g);
        try helpers.expectEq(pixels.indexed8.palette[index].b, rainbow_test.pixels.indexed8.palette[index].b);
        try helpers.expectEq(pixels.indexed8.palette[index].a, 255);
    }
}

test "Write PCX indexed8 with less than 256 palette entries" {
    const allocator = helpers.zigimg_test_allocator;
    const width: usize = 8;
    const height: usize = 4;

    var image = zigimg.Image{
        .width = width,
        .height = height,
        .pixels = try zigimg.color.PixelStorage.init(allocator, .indexed8, width * height),
    };
    defer image.deinit(allocator);

    image.pixels.resizePalette(16);
    for (image.pixels.indexed8.palette, 0..) |*entry, i| {
        const v: u8 = @intCast(i * 17);
        entry.* = .{ .r = v, .g = 255 - v, .b = v, .a = 255 };
    }
    for (image.pixels.indexed8.indices, 0..) |*index, i| {
        index.* = @intCast(i % 16);
    }

    var write_buffer: [4096]u8 = undefined;
    var write_stream = zigimg.io.WriteStream.initMemory(&write_buffer);
    try pcx.PCX.writeImage(allocator, &write_stream, image, .{ .pcx = .{} });
    const written_len = write_stream.writer().end;

    var read_stream = zigimg.io.ReadStream.initMemory(write_buffer[0..written_len]);
    var pcx_file = pcx.PCX{};
    const pixels = try pcx_file.read(allocator, &read_stream);
    defer pixels.deinit(allocator);

    try helpers.expectEqSlice(u8, pixels.indexed8.indices, image.pixels.indexed8.indices);
    for (image.pixels.indexed8.palette, 0..) |entry, i| {
        try helpers.expectEq(pixels.indexed8.palette[i].r, entry.r);
        try helpers.expectEq(pixels.indexed8.palette[i].g, entry.g);
        try helpers.expectEq(pixels.indexed8.palette[i].b, entry.b);
    }
}

test "Write PCX rgb24 (odd width)" {
    const image_file_name = "zigimg_pcx_bpp24_odd.pcx";

    var source_file = try helpers.testOpenFile(test_io, helpers.fixtures_path ++ "pcx/test-bpp24.pcx");
    defer source_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var source_image = try zigimg.Image.fromFile(helpers.zigimg_test_allocator, test_io, source_file, read_buffer[0..]);
    defer source_image.deinit(helpers.zigimg_test_allocator);

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    try source_image.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{
        .pcx = .{},
    });

    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var pcx_file = pcx.PCX{};

    const pixels = try pcx_file.read(helpers.zigimg_test_allocator, &read_stream);
    defer pixels.deinit(helpers.zigimg_test_allocator);

    try helpers.expectEq(pcx_file.header.planes, 3);
    try helpers.expectEq(pcx_file.header.bpp, 8);

    try helpers.expectEq(pcx_file.width(), 27);
    try helpers.expectEq(pcx_file.height(), 27);
    try helpers.expectEq(try pcx_file.pixelFormat(), .rgb24);

    try std.testing.expect(pixels == .rgb24);

    try helpers.expectEq(pixels.rgb24[0].r, 0x34);
    try helpers.expectEq(pixels.rgb24[0].g, 0x53);
    try helpers.expectEq(pixels.rgb24[0].b, 0x9f);

    try helpers.expectEq(pixels.rgb24[1].r, 0x32);
    try helpers.expectEq(pixels.rgb24[1].g, 0x5b);
    try helpers.expectEq(pixels.rgb24[1].b, 0x96);

    try helpers.expectEq(pixels.rgb24[26].r, 0xa8);
    try helpers.expectEq(pixels.rgb24[26].g, 0x5a);
    try helpers.expectEq(pixels.rgb24[26].b, 0x78);

    try helpers.expectEq(pixels.rgb24[27].r, 0x2e);
    try helpers.expectEq(pixels.rgb24[27].g, 0x54);
    try helpers.expectEq(pixels.rgb24[27].b, 0x99);

    try helpers.expectEq(pixels.rgb24[26 * 27 + 26].r, 0x88);
    try helpers.expectEq(pixels.rgb24[26 * 27 + 26].g, 0xb7);
    try helpers.expectEq(pixels.rgb24[26 * 27 + 26].b, 0x55);
}

test "Write PCX rgb24 (odd width with black channels)" {
    const image_file_name = "zigimg_pcx_bpp24_odd_black.pcx";

    var source_image = try zigimg.Image.create(helpers.zigimg_test_allocator, 3, 2, .rgb24);
    defer source_image.deinit(helpers.zigimg_test_allocator);

    const colors = [_]zigimg.color.Rgb24{
        .{ .r = 0x00, .g = 0x00, .b = 0x00 },
        .{ .r = 0xff, .g = 0x00, .b = 0x10 },
        .{ .r = 0x00, .g = 0x80, .b = 0x00 },
        .{ .r = 0x01, .g = 0x02, .b = 0x03 },
        .{ .r = 0x00, .g = 0xff, .b = 0xff },
        .{ .r = 0xff, .g = 0xff, .b = 0x00 },
    };
    @memcpy(source_image.pixels.rgb24, colors[0..]);

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    try source_image.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{
        .pcx = .{},
    });

    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var pcx_file = pcx.PCX{};

    const pixels = try pcx_file.read(helpers.zigimg_test_allocator, &read_stream);
    defer pixels.deinit(helpers.zigimg_test_allocator);

    try std.testing.expect(pixels == .rgb24);
    try std.testing.expectEqualSlices(zigimg.color.Rgb24, colors[0..], pixels.rgb24);
}

test "Write PCX rgb24 (even width)" {
    var rainbow_test = try zigimg.Image.create(helpers.zigimg_test_allocator, 256, 256, .rgb24);
    defer rainbow_test.deinit(helpers.zigimg_test_allocator);

    // Generate pattern
    const image_size = rainbow_test.width * rainbow_test.height;
    for (0..image_size) |index| {
        const y = index / rainbow_test.width;
        const which_channel = y % 3;
        const intensity: u8 = @truncate(y % rainbow_test.width);

        rainbow_test.pixels.rgb24[index].r = 0;
        rainbow_test.pixels.rgb24[index].g = 0;
        rainbow_test.pixels.rgb24[index].b = 0;

        switch (which_channel) {
            0 => rainbow_test.pixels.rgb24[index].r = intensity,
            1 => rainbow_test.pixels.rgb24[index].g = intensity,
            2 => rainbow_test.pixels.rgb24[index].b = intensity,
            else => {},
        }
    }

    const image_file_name = "zigimg_pcx_rgb24_even.pcx";

    var write_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    try rainbow_test.writeToFilePath(helpers.zigimg_test_allocator, test_io, image_file_name, write_buffer[0..], .{
        .pcx = .{},
    });
    defer {
        std.Io.Dir.cwd().deleteFile(test_io, image_file_name) catch {};
    }

    const read_file = try helpers.testOpenFile(test_io, image_file_name);
    defer read_file.close(test_io);

    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var read_stream = zigimg.io.ReadStream.initFile(test_io, read_file, read_buffer[0..]);

    var pcx_file = pcx.PCX{};

    const pixels = try pcx_file.read(helpers.zigimg_test_allocator, &read_stream);
    defer pixels.deinit(helpers.zigimg_test_allocator);

    try helpers.expectEq(pcx_file.width(), 256);
    try helpers.expectEq(pcx_file.height(), 256);
    try helpers.expectEq(try pcx_file.pixelFormat(), .rgb24);

    try std.testing.expect(pixels == .rgb24);

    // Check pattern
    for (0..image_size) |index| {
        try helpers.expectEq(pixels.rgb24[index].r, rainbow_test.pixels.rgb24[index].r);
        try helpers.expectEq(pixels.rgb24[index].g, rainbow_test.pixels.rgb24[index].g);
        try helpers.expectEq(pixels.rgb24[index].b, rainbow_test.pixels.rgb24[index].b);
    }
}

fn testIndexedRoundTrip(comptime pixel_format: zigimg.PixelFormat, width: usize) !void {
    const field_name = @tagName(pixel_format);

    var image = try zigimg.Image.create(helpers.zigimg_test_allocator, width, 3, pixel_format);
    defer image.deinit(helpers.zigimg_test_allocator);

    const indices = @field(image.pixels, field_name).indices;
    for (indices, 0..) |*index, i| {
        index.* = @truncate(i * 7 / 3);
    }

    var write_buffer: [1024]u8 = undefined;
    const written = try image.writeToMemory(helpers.zigimg_test_allocator, write_buffer[0..], .{ .pcx = .{} });

    var read_stream = zigimg.io.ReadStream.initMemory(written);

    var pcx_file = pcx.PCX{};
    const pixels = try pcx_file.read(helpers.zigimg_test_allocator, &read_stream);
    defer pixels.deinit(helpers.zigimg_test_allocator);

    const bits_per_row = width * pcx_file.header.bpp;
    try std.testing.expect(@as(usize, pcx_file.header.stride) * 8 >= bits_per_row);
    try helpers.expectEq(pcx_file.header.stride % 2, 0);

    try std.testing.expectEqualSlices(@TypeOf(indices[0]), indices, @field(pixels, field_name).indices);
}

test "Write PCX indexed1 and indexed4 with any width" {
    for (1..40) |width| {
        try testIndexedRoundTrip(.indexed1, width);
        try testIndexedRoundTrip(.indexed4, width);
    }
}
