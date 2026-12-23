// Native macOS artwork generator. Run with the output PNG path as the only argument.
import AppKit

typealias RGB = SIMD3<Double>
let white = RGB(repeating: 1)
let aqua = RGB(0.02, 1, 0.92)
let steel = RGB(0.68, 0.82, 0.96)
let night = RGB(0.008, 0.026, 0.052)
let tau = Double.pi * 2

func clamp(_ x: Double) -> Double { max(0, min(1, x)) }
func glow(_ d: Double, _ width: Double) -> Double { exp(-abs(d) / width) }

// Lathed metal under cool strip lights.
func metal(_ angle: Double, _ depth: Double) -> RGB {
    let key = pow(abs(cos(angle + 0.32)), 12)
    let rim = pow(abs(sin(angle + 0.54)), 24)
    let light = 0.14 + key * 0.65 + rim * 0.38 + 0.08 * cos(angle * 6)
    let bevel = 0.58 + 0.42 * cos(depth * 4.2 - 0.8)
    return steel * (light * bevel + 0.04 * cos(depth * 47)) + night
}

// The short hand and long hand share one pivot, tracing a tick in screen coordinates.
func hand(_ dx: Double, _ dy: Double, _ vx: Double, _ vy: Double) -> RGB? {
    let length = hypot(vx, vy)
    let distance = (dx * vx + dy * vy) / length
    let side = (dx * vy - dy * vx) / length
    let width = 57 - 22 * distance / length
    let edge = min(width - abs(side), length - distance - abs(side) * 0.65)
    guard distance >= 0, edge > 0 else { return nil }
    if edge < 3 { return night }
    if edge < 6 { return steel * (side > 0 ? 1.05 : 0.65) }
    if edge < 13 { return steel * (side > 0 ? 0.42 : 0.24) }
    if edge < 16 { return aqua }
    let facet = side > 0 ? RGB(1, 1, 1) : RGB(0.76, 0.97, 1)
    return facet + white * (0.14 * distance / length) - RGB(0.18, 0.03, 0) * glow(distance, 95)
}

func pixel(_ x: Double, _ y: Double) -> RGB {
    let r = hypot(x, y)
    let angle = atan2(x, -y)
    if r >= 464 { return night + steel * (0.045 * glow(r - 464, 20)) }
    if r >= 461 { return steel * (0.7 + 0.19 * cos(angle)) }
    if r >= 444 { return metal(angle, (464 - r) / 20) }
    if r >= 441 { return steel * 0.32 }
    let radial = r - 397
    var color = night + RGB(0.01, 0.065, 0.08) * clamp(0.55 - y / 700 - x / 1300)
    if r > 350 {
        color = night + steel * (0.09 * glow(radial, 36))
    } else {
        color += RGB(0, 0.08, 0.1) * glow(r - 345, 42)
        if r > 347 { color = metal(angle, 0.15) * 0.52 }
    }

    // Clockwise sweep. Narrow trailing filaments converge into a bright arrowhead.
    let phase = (angle + tau - 1.37).truncatingRemainder(dividingBy: tau)
    let span = tau - 0.97
    let t = clamp(phase / span)
    let lead = (span - phase) * 397
    let width = 3 + 30 * pow(t, 1.45)
    let intensity = 0.18 + 0.82 * sqrt(t)
    let neon = RGB(0, 0.54 + 0.46 * t, 0.92) * intensity
    let head = glow(hypot(lead, radial), 54)
    let fade = clamp(phase * 2.5)
    let arrowEdge = min(lead * 0.51 - abs(radial), 78 - lead + abs(radial) * 0.41)
    if phase < span {
        color += neon * (0.46 * glow(radial, 53) * fade * clamp(lead / 55))
        let edge = min(width - abs(radial), lead - 86 - abs(radial) * 0.41)
        if edge > 0 {
            let tube = glow(radial, width * 0.52)
            let shine = 0.52 * tube * t + 0.22 * glow(edge, 3)
            color += neon * ((0.68 + 0.32 * tube) * fade)
            color += white * (shine * fade)
        }
        if arrowEdge > 0 {
            color = aqua + white * (0.83 + 0.17 * glow(arrowEdge, 3))
        }
        for sign in [-1.0, 1.0] {
            let line = abs(radial - sign * (width + 10))
            if line < 2 && lead > 125 {
                color += aqua * (0.6 * sin(t * Double.pi) * clamp((lead - 125) / 80))
            }
        }
    }
    color += aqua * (0.8 * head)

    let axis = min(abs(x), abs(y))
    if r > 283 && r < 333 && axis < 10 {
        return axis > 7 || r < 286 ? steel * 0.75 : metal(angle, (333 - r) / 70) + steel * 0.2
    }

    let dx = x + 47, dy = y - 87
    let hub = hypot(dx, dy)
    if hub < 69 {
        if hub > 65 { return night }
        if hub > 49 { return metal(atan2(dx, -dy), (65 - hub) / 16) }
        if hub > 45 { return aqua * 0.8 }
        if hub > 31 { return night + aqua * (0.32 * glow(hub - 31, 7)) }
        return aqua + white * (0.9 * glow(hub, 32))
    }
    if let blade = hand(dx, dy, -176, -162) ?? hand(dx, dy, 285, -310) {
        return blade
    }
    return color
}

let size = 1024
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
    bitsPerSample: 8, samplesPerPixel: 3, hasAlpha: false, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
for row in 0..<size {
    let output = bitmap.bitmapData! + row * bitmap.bytesPerRow
    for col in 0..<size {
        var sum = RGB.zero
        for i in 0..<3 {
            for j in 0..<3 {
                let x = Double(col - size / 2) + (Double(i) + 0.5) / 3
                let y = Double(row - size / 2) + (Double(j) + 0.5) / 3
                let c = pixel(x, y)
                sum += RGB(clamp(c.x), clamp(c.y), clamp(c.z))
            }
        }
        for channel in 0..<3 {
            output[col * 3 + channel] = UInt8((sum[channel] * (255 / 9.0)).rounded())
        }
    }
}
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(filePath: CommandLine.arguments[1]))
