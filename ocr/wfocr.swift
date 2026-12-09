// wfocr — tiny OCR helper for Camera Management (macOS Vision, fully offline).
// Protocol: one base64-encoded image (PNG/JPEG) per line on stdin;
// one JSON array of recognised text candidates per line on stdout.
//
// Uses the FAST recognition level only: the "accurate" level runs on the Neural Engine and was
// seen to hang forever (macOS 27.2.1). Fast mode misreads small text, so each image is also
// read enlarged 2x and 3x in grayscale; the app accepts a number only if it passes the IMEI
// check digit, so wrong candidates are harmless.
import Foundation
import Vision
import CoreGraphics
import ImageIO

func scaled(_ img: CGImage, by k: Int) -> CGImage? {
    let w = img.width * k, h = img.height * k
    if w > 6000 || h > 6000 { return nil }
    guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                              space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
    ctx.interpolationQuality = .high
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
    return ctx.makeImage()
}

func read(_ img: CGImage) -> [String] {
    let req = VNRecognizeTextRequest()
    req.recognitionLevel = .fast
    req.usesLanguageCorrection = false
    do { try VNImageRequestHandler(cgImage: img, options: [:]).perform([req]) } catch { return [] }
    var out: [String] = []
    for obs in req.results ?? [] { for cand in obs.topCandidates(3) { out.append(cand.string) } }
    return out
}

func recognise(_ data: Data) -> [String] {
    guard let src = CGImageSourceCreateWithData(data as CFData, nil),
          let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return [] }
    var out = read(img)
    for k in [2, 3] { if let big = scaled(img, by: k) { out += read(big) } }
    return out
}

setvbuf(stdout, nil, _IOLBF, 0)
while let line = readLine(strippingNewline: true) {
    var result: [String] = []
    if let data = Data(base64Encoded: line) { result = recognise(data) }
    let json = (try? JSONSerialization.data(withJSONObject: result)) ?? Data("[]".utf8)
    FileHandle.standardOutput.write(json)
    FileHandle.standardOutput.write(Data("\n".utf8))
}
