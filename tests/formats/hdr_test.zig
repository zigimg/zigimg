const std = @import("std");
const zigimg = @import("zigimg");
const Image = zigimg.Image;
const color = zigimg.color;
const hdr = zigimg.formats.hdr;
const helpers = @import("../helpers.zig");

test "HDR format detection accepts RADIANCE and RGBE headers and rejects non-HDR data" {
    try helpers.expectEq(try Image.detectFormatFromMemory("#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y 1 +X 1\n\x00\x00\x00\x00"), Image.Format.hdr);
    try helpers.expectEq(try Image.detectFormatFromMemory("#?RGBE\nFORMAT=32-bit_rle_rgbe\n\n-Y 1 +X 1\n\x00\x00\x00\x00"), Image.Format.hdr);

    var short_stream = zigimg.io.ReadStream.initMemory("hi");
    try helpers.expectEq(try hdr.HDR.formatDetect(&short_stream), false);
    try helpers.expectError(Image.detectFormatFromMemory("#?NOTHDR_PADDING_BYTES_0123456789\n"), Image.Error.Unsupported);
}

test "HDR round-trip uncompressed scanlines (< 8 pixels wide) preserves HDR float values" {
    var img = try Image.create(helpers.zigimg_test_allocator, 4, 2, .float32);
    defer img.deinit(helpers.zigimg_test_allocator);

    img.pixels.float32[0] = color.Colorf32.from.rgb(0.0, 0.0, 0.0);
    img.pixels.float32[1] = color.Colorf32.from.rgb(1.0, 0.5, 0.25);
    img.pixels.float32[2] = color.Colorf32.from.rgb(4.5, 2.25, 0.125);
    img.pixels.float32[3] = color.Colorf32.from.rgb(128.0, 64.0, 32.0);
    img.pixels.float32[4] = color.Colorf32.from.rgb(0.005, 0.01, 0.02);
    img.pixels.float32[5] = color.Colorf32.from.rgb(12.5, 0.0, 0.0);
    img.pixels.float32[6] = color.Colorf32.from.rgb(0.0, 12.5, 0.0);
    img.pixels.float32[7] = color.Colorf32.from.rgb(0.0, 0.0, 12.5);

    var write_buf: [4096]u8 = undefined;
    const encoded = try img.writeToMemory(helpers.zigimg_test_allocator, &write_buf, .{ .hdr = .{ .rle = false } });

    var decoded = try Image.fromMemory(helpers.zigimg_test_allocator, encoded);
    defer decoded.deinit(helpers.zigimg_test_allocator);

    try helpers.expectEq(decoded.width, 4);
    try helpers.expectEq(decoded.height, 2);
    try helpers.expectEq(decoded.pixelFormat(), .float32);

    for (img.pixels.float32, decoded.pixels.float32) |expected, actual| {
        const tol_r = @max(expected.r * 0.02, 0.002);
        const tol_g = @max(expected.g * 0.02, 0.002);
        const tol_b = @max(expected.b * 0.02, 0.002);
        try helpers.expectApproxEqAbs(actual.r, expected.r, tol_r);
        try helpers.expectApproxEqAbs(actual.g, expected.g, tol_g);
        try helpers.expectApproxEqAbs(actual.b, expected.b, tol_b);
        try helpers.expectEq(actual.a, 1.0);
    }
}

test "HDR round-trip adaptive RLE scanlines (>= 8 pixels wide) with runs and literals" {
    const width: usize = 16;
    const height: usize = 3;
    var img = try Image.create(helpers.zigimg_test_allocator, width, height, .float32);
    defer img.deinit(helpers.zigimg_test_allocator);

    // Row 0: long constant run (triggers RLE run encoding)
    for (0..width) |x| {
        img.pixels.float32[x] = color.Colorf32.from.rgb(3.5, 1.75, 0.875);
    }
    // Row 1: alternating literals + short run
    for (0..width) |x| {
        const v: f32 = @as(f32, @floatFromInt(x + 1)) * 0.5;
        img.pixels.float32[width + x] = color.Colorf32.from.rgb(v, v * 2.0, v * 0.25);
    }
    // Row 2: pure black + bright highlight
    for (0..width) |x| {
        img.pixels.float32[2 * width + x] = if (x >= 10)
            color.Colorf32.from.rgb(512.0, 256.0, 128.0)
        else
            color.Colorf32.from.rgb(0.0, 0.0, 0.0);
    }

    var write_buf: [8192]u8 = undefined;
    const encoded = try img.writeToMemory(helpers.zigimg_test_allocator, &write_buf, .{ .hdr = .{ .rle = true } });

    var decoded = try Image.fromMemory(helpers.zigimg_test_allocator, encoded);
    defer decoded.deinit(helpers.zigimg_test_allocator);

    try helpers.expectEq(decoded.width, width);
    try helpers.expectEq(decoded.height, height);
    try helpers.expectEq(decoded.pixelFormat(), .float32);

    for (img.pixels.float32, decoded.pixels.float32) |expected, actual| {
        const tol_r = @max(expected.r * 0.02, 0.002);
        const tol_g = @max(expected.g * 0.02, 0.002);
        const tol_b = @max(expected.b * 0.02, 0.002);
        try helpers.expectApproxEqAbs(actual.r, expected.r, tol_r);
        try helpers.expectApproxEqAbs(actual.g, expected.g, tol_g);
        try helpers.expectApproxEqAbs(actual.b, expected.b, tol_b);
    }
}

test "HDR decoder handles old-style RLE, EXPOSURE metadata, and +Y -X orientation" {
    const header_str = "#?RGBE\nEXPOSURE=2.0\nFORMAT=32-bit_rle_rgbe\n\n+Y 2 -X 3\n";
    // Row 0 (becomes y=1 due to +Y): pixel (1,0,0) repeated 3x via old-style RLE [1,1,1,2]
    // Row 1 (becomes y=0 due to +Y): [red, green, blue] reversed horizontally due to -X
    const px_red = hdr.HDR.colorf32ToRgbe(color.Colorf32.from.rgb(2.0, 0.0, 0.0));
    const px_green = hdr.HDR.colorf32ToRgbe(color.Colorf32.from.rgb(0.0, 4.0, 0.0));
    const px_blue = hdr.HDR.colorf32ToRgbe(color.Colorf32.from.rgb(0.0, 0.0, 8.0));

    var raw: [header_str.len + 20]u8 = undefined;
    @memcpy(raw[0..header_str.len], header_str);
    var pos: usize = header_str.len;

    // Row 0: px_red followed by old-style repeat 2 -> 3 pixels total
    @memcpy(raw[pos .. pos + 4], &px_red);
    pos += 4;
    raw[pos] = 1;
    raw[pos + 1] = 1;
    raw[pos + 2] = 1;
    raw[pos + 3] = 2;
    pos += 4;

    // Row 1: px_red, px_green, px_blue
    @memcpy(raw[pos .. pos + 4], &px_red);
    pos += 4;
    @memcpy(raw[pos .. pos + 4], &px_green);
    pos += 4;
    @memcpy(raw[pos .. pos + 4], &px_blue);
    pos += 4;

    var read_stream = zigimg.io.ReadStream.initMemory(raw[0..pos]);
    var hdr_decoder: hdr.HDR = .{};
    const pixels = try hdr_decoder.read(helpers.zigimg_test_allocator, &read_stream);
    defer pixels.deinit(helpers.zigimg_test_allocator);

    try helpers.expectApproxEqAbs(hdr_decoder.header.exposure, 2.0, 0.001);
    try helpers.expectEq(hdr_decoder.header.width, 3);
    try helpers.expectEq(hdr_decoder.header.height, 2);

    // y=0 comes from row 1 reversed (-X): [blue, green, red]
    try helpers.expectApproxEqAbs(pixels.float32[0].b, 8.0, 0.1);
    try helpers.expectApproxEqAbs(pixels.float32[1].g, 4.0, 0.1);
    try helpers.expectApproxEqAbs(pixels.float32[2].r, 2.0, 0.1);
    // y=1 comes from row 0 (3x red)
    for (3..6) |idx| {
        try helpers.expectApproxEqAbs(pixels.float32[idx].r, 2.0, 0.1);
    }
}

test "HDR decoder rejects unsupported XYZE format and malformed headers" {
    const xyze = "#?RADIANCE\nFORMAT=32-bit_rle_xyze\n\n-Y 1 +X 1\n\x00\x00\x00\x00";
    try helpers.expectError(Image.fromMemory(helpers.zigimg_test_allocator, xyze), Image.ReadError.Unsupported);

    const missing_fmt = "#?RADIANCE\n\n-Y 1 +X 1\n\x00\x00\x00\x00";
    try helpers.expectError(Image.fromMemory(helpers.zigimg_test_allocator, missing_fmt), Image.ReadError.InvalidData);

    const zero_dim = "#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y 0 +X 4\n";
    try helpers.expectError(Image.fromMemory(helpers.zigimg_test_allocator, zero_dim), Image.ReadError.InvalidData);
}
