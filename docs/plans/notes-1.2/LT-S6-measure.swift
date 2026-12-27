// Spike S6: conversion error of a .cube (RGB) table to a DNG ProfileLookTable (HSV),
// modelled from the DNG 1.6.0.0 text (ProfileLookTableData, ProfileLookTableEncoding = 1).
import Foundation
typealias V3 = SIMD3<Double>
func clamp01(_ x: Double) -> Double { min(max(x, 0), 1) }
func srgbEncode(_ x: Double) -> Double { x <= 0.0031308 ? 12.92 * x : 1.055 * pow(x, 1 / 2.4) - 0.055 }
func srgbDecode(_ x: Double) -> Double { x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
// Matrices (published constants): linear sRGB (D65) -> XYZ D65; Bradford D65->D50; XYZ D50 -> ProPhoto.
let srgbToXYZ: [[Double]] = [[0.4124564, 0.3575761, 0.1804375], [0.2126729, 0.7151522, 0.0721750], [0.0193339, 0.1191920, 0.9503041]]
let d65ToD50: [[Double]] = [[1.0478112, 0.0228866, -0.0501270], [0.0295424, 0.9904844, -0.0170491], [-0.0092345, 0.0150436, 0.7521316]]
let xyzToProPhoto: [[Double]] = [[1.3459433, -0.2556075, -0.0511118], [-0.5445989, 1.5081673, 0.0205351], [0.0000000, 0.0000000, 1.2118128]]
func mul(_ m: [[Double]], _ v: V3) -> V3 { V3(m[0][0]*v.x+m[0][1]*v.y+m[0][2]*v.z, m[1][0]*v.x+m[1][1]*v.y+m[1][2]*v.z, m[2][0]*v.x+m[2][1]*v.y+m[2][2]*v.z) }
func inv(_ m: [[Double]]) -> [[Double]] {
  let a=m[0][0],b=m[0][1],c=m[0][2],d=m[1][0],e=m[1][1],f=m[1][2],g=m[2][0],h=m[2][1],i=m[2][2]
  let A=e*i-f*h, B=f*g-d*i, C=d*h-e*g, det=a*A+b*B+c*C
  return [[A/det,(c*h-b*i)/det,(b*f-c*e)/det],[B/det,(a*i-c*g)/det,(c*d-a*f)/det],[C/det,(b*g-a*h)/det,(a*e-b*d)/det]]
}
let xyzD65ToSrgb = inv(srgbToXYZ), d50ToD65 = inv(d65ToD50), proPhotoToXYZ = inv(xyzToProPhoto)
func linSrgbToProPhoto(_ v: V3) -> V3 { mul(xyzToProPhoto, mul(d65ToD50, mul(srgbToXYZ, v))) }
func proPhotoToLinSrgb(_ v: V3) -> V3 { mul(xyzD65ToSrgb, mul(d50ToD65, mul(proPhotoToXYZ, v))) }
// HSV with hue in [0, 6), as the DNG SDK's convention (assumption: any HSV with hue in degrees is equivalent).
func toHSV(_ p: V3) -> V3 {
  let mx = max(p.x, p.y, p.z), mn = min(p.x, p.y, p.z), d = mx - mn
  var h = 0.0
  if d > 0 { if mx == p.x { h = (p.y - p.z) / d; if h < 0 { h += 6 } } else if mx == p.y { h = 2 + (p.z - p.x) / d } else { h = 4 + (p.x - p.y) / d } }
  return V3(h, mx > 0 ? d / mx : 0, mx)
}
func fromHSV(_ q: V3) -> V3 {
  var h = q.x.truncatingRemainder(dividingBy: 6); if h < 0 { h += 6 }
  let s = q.y, v = q.z, i = floor(h), f = h - i
  let p = v * (1 - s), qq = v * (1 - s * f), t = v * (1 - s * (1 - f))
  switch Int(i) { case 0: return V3(v,t,p); case 1: return V3(qq,v,p); case 2: return V3(p,v,t); case 3: return V3(p,qq,v); case 4: return V3(t,p,v); default: return V3(v,p,qq) }
}
// Lab D50 and CIEDE2000 (Sharma, Wu and Dalal, 2005).
func lab(_ xyzD50: V3) -> V3 {
  let w = V3(0.96422, 1.0, 0.82521)
  func f(_ t: Double) -> Double { t > 216.0/24389 ? cbrt(t) : (24389.0/27 * t + 16) / 116 }
  let fx = f(xyzD50.x / w.x), fy = f(xyzD50.y / w.y), fz = f(xyzD50.z / w.z)
  return V3(116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz))
}
func de2000(_ l1: V3, _ l2: V3) -> Double {
  let C1 = hypot(l1.y, l1.z), C2 = hypot(l2.y, l2.z), Cb = (C1 + C2) / 2
  let G = 0.5 * (1 - sqrt(pow(Cb, 7) / (pow(Cb, 7) + pow(25, 7))))
  let a1 = (1 + G) * l1.y, a2 = (1 + G) * l2.y
  let C1p = hypot(a1, l1.z), C2p = hypot(a2, l2.z)
  func hp(_ b: Double, _ a: Double) -> Double { if a == 0 && b == 0 { return 0 }; var h = atan2(b, a) * 180 / .pi; if h < 0 { h += 360 }; return h }
  let h1 = hp(l1.z, a1), h2 = hp(l2.z, a2)
  let dL = l2.x - l1.x, dC = C2p - C1p
  var dh = 0.0
  if C1p * C2p != 0 { dh = h2 - h1; if dh > 180 { dh -= 360 } else if dh < -180 { dh += 360 } }
  let dH = 2 * sqrt(C1p * C2p) * sin(dh / 2 * .pi / 180)
  let Lb = (l1.x + l2.x) / 2, Cbp = (C1p + C2p) / 2
  var hb = h1 + h2
  if C1p * C2p != 0 { if abs(h1 - h2) <= 180 { hb /= 2 } else if h1 + h2 < 360 { hb = (hb + 360) / 2 } else { hb = (hb - 360) / 2 } }
  let T = 1 - 0.17*cos((hb-30) * .pi/180) + 0.24*cos(2*hb * .pi/180) + 0.32*cos((3*hb+6) * .pi/180) - 0.20*cos((4*hb-63) * .pi/180)
  let dTheta = 30 * exp(-pow((hb - 275) / 25, 2))
  let Rc = 2 * sqrt(pow(Cbp, 7) / (pow(Cbp, 7) + pow(25, 7)))
  let Sl = 1 + 0.015 * pow(Lb - 50, 2) / sqrt(20 + pow(Lb - 50, 2)), Sc = 1 + 0.045 * Cbp, Sh = 1 + 0.015 * Cbp * T
  let Rt = -sin(2 * dTheta * .pi / 180) * Rc
  return sqrt(pow(dL/Sl, 2) + pow(dC/Sc, 2) + pow(dH/Sh, 2) + Rt * (dC/Sc) * (dH/Sh))
}
// Self-check against Sharma et al.'s published pair 1: (50, 2.6772, -79.7751) vs (50, 0, -82.7485) = 2.0425.
let check = de2000(V3(50, 2.6772, -79.7751), V3(50, 0, -82.7485))
precondition(abs(check - 2.0425) < 1e-4, "ΔE 2000 self-check failed: \(check)")
// A .cube table: N^3 entries, red fastest, applied to sRGB-encoded values, trilinear.
struct Cube { let n: Int; var e: [V3]
  init(n: Int, _ f: (V3) -> V3) { self.n = n; e = []; for b in 0..<n { for g in 0..<n { for r in 0..<n { e.append(f(V3(Double(r), Double(g), Double(b)) / Double(n - 1))) } } } }
  func at(_ c: V3) -> V3 {
    let p = V3(clamp01(c.x), clamp01(c.y), clamp01(c.z)) * Double(n - 1)
    let i0 = V3(min(floor(p.x), Double(n-2)), min(floor(p.y), Double(n-2)), min(floor(p.z), Double(n-2)))
    let f = p - i0; let r = Int(i0.x), g = Int(i0.y), b = Int(i0.z)
    func E(_ dr: Int, _ dg: Int, _ db: Int) -> V3 { e[(r+dr) + n*(g+dg) + n*n*(b+db)] }
    let c00 = E(0,0,0)*(1-f.x) + E(1,0,0)*f.x, c10 = E(0,1,0)*(1-f.x) + E(1,1,0)*f.x
    let c01 = E(0,0,1)*(1-f.x) + E(1,0,1)*f.x, c11 = E(0,1,1)*(1-f.x) + E(1,1,1)*f.x
    return (c00*(1-f.y) + c10*f.y)*(1-f.z) + (c01*(1-f.y) + c11*f.y)*f.z
  }
}
func luma(_ c: V3) -> Double { 0.2126*c.x + 0.7152*c.y + 0.0722*c.z }
func smooth(_ x: Double) -> Double { x*x*(3-2*x) }
let tables: [(String, Cube)] = [
  ("identity", Cube(n: 33) { $0 }),
  ("warm (R ×1.06, B ×0.90)", Cube(n: 33) { V3(min($0.x*1.06, 1), $0.y, $0.z*0.90) }),
  ("contrast S-curve, per channel", Cube(n: 33) { V3(smooth($0.x), smooth($0.y), smooth($0.z)) }),
  ("half saturation", Cube(n: 33) { c in let y = luma(c); return c*0.5 + V3(y,y,y)*0.5 }),
  ("black and white", Cube(n: 33) { c in let y = luma(c); return V3(y,y,y) }),
  ("teal shadows, orange highlights", Cube(n: 33) { c in let y = luma(c); let t = V3(-0.06, 0.02, 0.06)*(1-y) + V3(0.06, 0.01, -0.07)*y; return V3(clamp01(c.x+t.x), clamp01(c.y+t.y), clamp01(c.z+t.z)) }),
  ("channel mix (film-like)", Cube(n: 33) { c in V3(clamp01(0.85*c.x+0.15*c.y), clamp01(0.1*c.x+0.8*c.y+0.1*c.z), clamp01(0.05*c.x+0.15*c.y+0.8*c.z)) }),
  ("brightness to red", Cube(n: 33) { c in V3(luma(c), 0, 0) }),
]
// Fit an HSV look table (ProfileLookTableEncoding 1: V indexed in sRGB encoding) by sampling the cube at each grid node.
struct Look { let hd: Int, sd: Int, vd: Int; var e: [V3] }
func fit(_ cube: Cube, hd: Int, sd: Int, vd: Int) -> Look {
  var e: [V3] = []
  for vi in 0..<vd { for hi in 0..<hd { for si in 0..<sd {
    let h = Double(hi) * 6 / Double(hd), s = Double(si) / Double(sd - 1), vEnc = vd == 1 ? 1 : Double(vi) / Double(vd - 1)
    let v = srgbDecode(vEnc)
    if s == 0 || v == 0 { e.append(V3(0, 1, s == 0 ? 1 : 1)); continue }
    let pp = fromHSV(V3(h, s, v))
    let ls = proPhotoToLinSrgb(pp)
    let enc = V3(srgbEncode(clamp01(ls.x)), srgbEncode(clamp01(ls.y)), srgbEncode(clamp01(ls.z)))
    let out = cube.at(enc)
    let outPP = linSrgbToProPhoto(V3(srgbDecode(clamp01(out.x)), srgbDecode(clamp01(out.y)), srgbDecode(clamp01(out.z))))
    let inHSV = toHSV(pp), outHSV = toHSV(outPP)
    var dh = outHSV.x - inHSV.x; if dh > 3 { dh -= 6 } else if dh < -3 { dh += 6 }
    if outHSV.y == 0 { dh = 0 }
    let sScale = inHSV.y > 0 ? outHSV.y / inHSV.y : 1
    var vScale = inHSV.z > 0 ? srgbEncode(min(outHSV.z, 1)) / srgbEncode(inHSV.z) : 1
    vScale = srgbDecode(min(srgbEncode(inHSV.z) * vScale, 1)) / inHSV.z
    e.append(V3(dh * 60, sScale, s == 0 ? 1 : vScale))
  } } }
  // "All zero input saturation entries are required to have a value scale factor of 1.0."
  return Look(hd: hd, sd: sd, vd: vd, e: e)
}
func apply(_ look: Look, _ pp: V3) -> V3 {
  let hsv = toHSV(pp)
  let vEnc = srgbEncode(min(hsv.z, 1))
  let hF = hsv.x / 6 * Double(look.hd), sF = hsv.y * Double(look.sd - 1), vF = look.vd == 1 ? 0 : vEnc * Double(look.vd - 1)
  let h0 = Int(floor(hF)) % look.hd, h1 = (h0 + 1) % look.hd, fh = hF - floor(hF)
  let s0 = min(Int(sF), look.sd - 2), fs = sF - Double(s0)
  let v0 = look.vd == 1 ? 0 : min(Int(vF), look.vd - 2), fv = look.vd == 1 ? 0 : vF - Double(v0)
  func E(_ v: Int, _ h: Int, _ s: Int) -> V3 { look.e[(v * look.hd + h) * look.sd + s] }
  func plane(_ v: Int) -> V3 {
    let a = E(v,h0,s0)*(1-fs) + E(v,h0,s0+1)*fs, b = E(v,h1,s0)*(1-fs) + E(v,h1,s0+1)*fs
    return a*(1-fh) + b*fh
  }
  let m = look.vd == 1 ? plane(0) : plane(v0)*(1-fv) + plane(v0+1)*fv
  let outVEnc = min(vEnc * (srgbEncode(min(hsv.z * m.z, 1)) / max(vEnc, 1e-12)), 1)
  return fromHSV(V3(hsv.x + m.x / 60, min(hsv.y * m.y, 1), srgbDecode(outVEnc)))
}
// Random in-gamut sRGB samples, seeded (SplitMix64).
var state: UInt64 = 0x5EED_0006
func next() -> Double { state &+= 0x9E3779B97F4A7C15; var z = state; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; z ^= z >> 31; return Double(z >> 11) / Double(1 << 53) }
let samples = (0..<20000).map { _ in V3(next(), next(), next()) }
func labOfLinSrgb(_ c: V3) -> V3 { lab(mul(d65ToD50, mul(srgbToXYZ, c))) }
let grids = [(36, 8, 16), (90, 30, 32)]
print("table | grid H×S×V | mean ΔE2000 | 95th pct | max")
for (name, cube) in tables { for (hd, sd, vd) in grids {
  let look = fit(cube, hd: hd, sd: sd, vd: vd)
  var errs: [Double] = []
  for c in samples {
    let out = cube.at(c)
    let want = labOfLinSrgb(V3(srgbDecode(clamp01(out.x)), srgbDecode(clamp01(out.y)), srgbDecode(clamp01(out.z))))
    let pp = linSrgbToProPhoto(V3(srgbDecode(c.x), srgbDecode(c.y), srgbDecode(c.z)))
    let got = proPhotoToLinSrgb(apply(look, pp))
    let gotLab = labOfLinSrgb(V3(clamp01(got.x), clamp01(got.y), clamp01(got.z)))
    errs.append(de2000(want, gotLab))
  }
  errs.sort()
  let mean = errs.reduce(0, +) / Double(errs.count)
  print(String(format: "%@ | %d×%d×%d | %.2f | %.2f | %.2f", name, hd, sd, vd, mean, errs[Int(Double(errs.count) * 0.95)], errs.last!))
} }
