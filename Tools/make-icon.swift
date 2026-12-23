import AppKit
import Metal
// Le logo : l'écran d'un MacBook, son encoche, et le noir qui se dissout dans un verre aux couleurs diffuses.
// Usage : make-icon <dossier.iconset>
// macOS 26 découpe lui-même la forme et ajoute son reflet sur la tranche : ne pas en dessiner un, il serait doublé.
// Pas de 16 ni de 32 points : macOS les mettrait dans un carré gris. Il réduit alors celle de 64, dessinée pour être lue en petit.
func shader(small: Bool) -> String { """
#include <metal_stdlib>
using namespace metal;
constant bool SMALL = \(small);           // En tout petit : encoche plus grande, cadre plus épais.
constant float2 C = float2(512, 512);
constant float FRAME = SMALL ? 46 : 34, TOP = 100 + FRAME;
float3 lin(float3 c) { return select(pow((c + 0.055) / 1.055, 2.4), c / 12.92, c <= 0.04045); }
float3 srgb(float3 c) { c = clamp(c, 0.0, 1.0); return select(1.055 * pow(c, 1.0 / 2.4) - 0.055, c * 12.92, c <= 0.0031308); }
// Carré arrondi, à courbure continue quand e dépasse 2.
float box(float2 p, float2 b, float r, float e) { float2 q = abs(p) - b + r, m = max(q, 0.0); return min(max(q.x, q.y), 0.0) + pow(pow(m.x, e) + pow(m.y, e), 1.0 / e) - r; }
float smin(float a, float b, float k) { float h = max(k - abs(a - b), 0.0) / k; return min(a, b) - h * h * k * 0.25; }
float tile(float2 p) { return box(p - C, float2(412), 186, 2.0); }
float notch(float2 p) { return smin(SMALL ? box(p - float2(512, TOP - 60), float2(206, 232), 70, 2.4) : box(p - float2(512, TOP - 60), float2(166, 172), 54, 2.4), p.y - TOP, 40); }
float glass(float2 p) { return box(p - float2(512, 150), float2(316, SMALL ? 452 : 392), 158, 2.4); }
float3 scene(float2 p) {
    float2 u = (p - 100.0) / 824.0;
    float2 at[7] = { float2(0.0,0.0), float2(1.0,0.0), float2(0.0,0.5), float2(1.0,0.5), float2(0.0,1.0), float2(0.5,1.0), float2(1.0,1.0) };
    float3 co[7] = { float3(0.05,0.20,0.72), float3(0.45,0.12,0.60), float3(0.05,0.58,0.98), float3(1.0,0.30,0.48), float3(0.25,0.90,0.82), float3(0.98,0.93,0.62), float3(1.0,0.58,0.30) };
    float3 s = 0; float w = 0;
    for (int i = 0; i < 7; i++) { float2 d = u - at[i]; float k = exp(-dot(d, d) / 0.13); s += k * lin(co[i]); w += k; }
    return s / w;
}
float light(float2 n, float2 from, float width) { return pow(max(dot(n, normalize(from)), 0.0), width); }
float4 shade(float2 p) {
    float t = tile(p), g = glass(p);
    if (t > 1.5) return 0;
    float3 c = scene(p);
    float2 e = float2(1, 0), n = normalize(float2(glass(p + e.xy) - glass(p - e.xy), glass(p + e.yx) - glass(p - e.yx)) + 1e-6);
    // Le verre naît de l'encoche : presque pas de bord en haut.
    float born = smoothstep(170.0, 500.0, p.y);
    c *= 1.0 - 0.30 * born * exp(-max(glass(p - float2(0, 20)), 0.0) / 42.0) * step(0.0, g);
    if (g < 1.0) {
        // Près du bord, le verre va chercher la couleur plus loin, un peu plus pour le bleu que pour le rouge.
        float k = clamp(1.0 + g / 96.0, 0.0, 1.0), bend = 1.0 - sqrt(max(1.0 - k * k, 0.0));
        float3 r;
        for (int i = 0; i < 3; i++) r[i] = scene(clamp(p + n * 330.0 * bend * (0.90 + 0.10 * i), 134.0, 890.0))[i];
        // Le noir part de l'encoche et se dissout.
        r *= 1.0 - 0.96 * exp(-pow(max(notch(p), 0.0) / (SMALL ? 170.0 : 225.0), 1.6)) * mix(0.62, 1.0, smoothstep(0.0, 150.0, -g));
        r = r * 1.04 + 0.012;
        float low = smoothstep(0.2, 1.0, n.y), left = light(n, float2(-0.7, 0.7), 4), right = light(n, float2(0.75, 0.66), 6);
        r += born * (exp(-pow((g + 5.0) / 5.0, 2.0)) * (0.03 + 0.12 * low + 0.62 * left + 0.34 * right) + exp(-pow((g + 4.0) / 30.0, 2.0)) * (0.015 + 0.05 * low + 0.10 * left + 0.07 * right));
        c = mix(c, r, smoothstep(0.8, -0.8, g));
    }
    // Le cadre de l'écran et l'encoche.
    c = mix(c, float3(0.0006), smoothstep(0.8, -0.8, min(notch(p), -box(p - C, float2(412 - FRAME), SMALL ? 200 : 182, 2.3))));
    return float4(clamp(c, 0.0, 1.0), 1) * smoothstep(0.7, -0.7, t);
}
kernel void draw(device float4 *out [[buffer(0)]], constant int &size [[buffer(1)]], uint2 id [[thread_position_in_grid]]) {
    const int m = size < 200 ? 12 : 4; float4 s = 0;
    for (int y = 0; y < m; y++) for (int x = 0; x < m; x++) s += shade((float2(id) + (float2(x, y) + 0.5) / m) * 1024.0 / size);
    s /= m * m;
    // Un grain invisible, contre les bandes dans les dégradés.
    float grain = fract(sin(dot(float2(id), float2(12.9898, 78.233))) * 43758.5453) - 0.5;
    out[id.y * size + id.x] = float4(clamp((s.a > 0 ? srgb(s.rgb / s.a) : float3(0)) + grain / 255.0, 0.0, 1.0), s.a);
}
""" }

guard CommandLine.arguments.count > 1, let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { print("usage : make-icon <dossier.iconset>"); exit(1) }
let folder = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
let states = try [false, true].map { small in try device.makeComputePipelineState(function: device.makeLibrary(source: shader(small: small), options: nil).makeFunction(name: "draw")!) }

func png(_ n: Int) -> Data {
    let buffer = device.makeBuffer(length: n * n * 16)!, commands = queue.makeCommandBuffer()!, encoder = commands.makeComputeCommandEncoder()!
    var size = Int32(n)
    encoder.setComputePipelineState(states[n <= 64 ? 1 : 0])
    encoder.setBuffer(buffer, offset: 0, index: 0); encoder.setBytes(&size, length: 4, index: 1)
    encoder.dispatchThreads(MTLSize(width: n, height: n, depth: 1), threadsPerThreadgroup: MTLSize(width: 16, height: 16, depth: 1))
    encoder.endEncoding(); commands.commit(); commands.waitUntilCompleted()
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bitmapFormat: .alphaNonpremultiplied, bytesPerRow: n * 4, bitsPerPixel: 32)!
    let from = buffer.contents().bindMemory(to: Float.self, capacity: n * n * 4), to = rep.bitmapData!
    for i in 0..<(n * n * 4) { to[i] = UInt8((from[i] * 255).rounded()) }
    return rep.retagging(with: .sRGB)!.representation(using: .png, properties: [:])!
}
try png(64).write(to: folder.appendingPathComponent("icon_32x32@2x.png"))
for s in [128, 256, 512] {
    try png(s).write(to: folder.appendingPathComponent("icon_\(s)x\(s).png"))
    try png(s * 2).write(to: folder.appendingPathComponent("icon_\(s)x\(s)@2x.png"))
}
