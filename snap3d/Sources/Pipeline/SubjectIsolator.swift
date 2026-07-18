import Foundation
import UIKit
import Vision
import CoreImage

struct IsolatedSubject {
    /// Gray-backed, centered square image — best for depth / feed-forward models.
    let modelInput: CIImage
    /// Same framing, original colors — used as mesh texture.
    let colorForTexture: CIImage
    /// Soft mask in modelInput space (1 = subject).
    let mask: CIImage
    let previewUIImage: UIImage
}

/// On-device subject lift using Vision (same family of API as Photos “抬起主体”).
/// Preprocess ideas adapted from the TripoSR-iOS notes on HF:
/// https://huggingface.co/jc-builds/triposr-ios
enum SubjectIsolator {
    static let grayBackdrop = CIColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1)

    static func isolate(_ image: CIImage, context: CIContext) async throws -> IsolatedSubject {
        let handler = VNImageRequestHandler(ciImage: image, options: [:])
        let request = VNGenerateForegroundInstanceMaskRequest()
        try handler.perform([request])

        guard let result = request.results?.first else {
            // Fallback: treat full frame as subject (still fully on-device).
            return try fullFrameFallback(image, context: context)
        }

        let maskPixelBuffer = try result.generateScaledMaskForImage(
            forInstances: result.allInstances,
            from: handler
        )
        let maskImage = CIImage(cvPixelBuffer: maskPixelBuffer)

        let subjectOnly = image.applyingFilter(
            "CIBlendWithMask",
            parameters: [
                kCIInputBackgroundImageKey: CIImage(color: CIColor(red: 0, green: 0, blue: 0, alpha: 0))
                    .cropped(to: image.extent),
                kCIInputMaskImageKey: maskImage
            ]
        )

        let bbox = try foregroundBounds(of: maskImage, context: context)
        let framed = smartFrame(subject: subjectOnly, mask: maskImage, bounds: bbox, canvas: image.extent.size)

        let grayBG = CIImage(color: grayBackdrop).cropped(to: framed.color.extent)
        let modelInput = framed.color.composited(over: grayBG)
        let colorForTexture = framed.color.composited(over: grayBG)

        guard let cg = context.makeCGImage(colorForTexture) else {
            throw PipelineError.invalidImage
        }
        let preview = UIImage(cgImage: cg)

        return IsolatedSubject(
            modelInput: modelInput,
            colorForTexture: colorForTexture,
            mask: framed.mask,
            previewUIImage: preview
        )
    }

    private static func fullFrameFallback(_ image: CIImage, context: CIContext) throws -> IsolatedSubject {
        let side = max(image.extent.width, image.extent.height)
        let canvas = CGRect(x: 0, y: 0, width: side, height: side)
        let centered = image.transformed(
            by: CGAffineTransform(
                translationX: (side - image.extent.width) / 2 - image.extent.origin.x,
                y: (side - image.extent.height) / 2 - image.extent.origin.y
            )
        )
        let grayBG = CIImage(color: grayBackdrop).cropped(to: canvas)
        let composed = centered.composited(over: grayBG)
        let mask = CIImage(color: CIColor(red: 1, green: 1, blue: 1, alpha: 1)).cropped(to: canvas)
        guard let cg = context.makeCGImage(composed) else { throw PipelineError.invalidImage }
        return IsolatedSubject(
            modelInput: composed,
            colorForTexture: composed,
            mask: mask,
            previewUIImage: UIImage(cgImage: cg)
        )
    }

    private static func foregroundBounds(of mask: CIImage, context: CIContext) throws -> CGRect {
        guard let pb = context.makePixelBuffer(mask.resized(to: CGSize(width: 128, height: 128)), pixelFormat: kCVPixelFormatType_OneComponent8)
            ?? context.makePixelBuffer(mask) else {
            throw PipelineError.subjectNotFound
        }

        CVPixelBufferLockBaseAddress(pb, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }

        let w = CVPixelBufferGetWidth(pb)
        let h = CVPixelBufferGetHeight(pb)
        guard let base = CVPixelBufferGetBaseAddress(pb) else { throw PipelineError.subjectNotFound }
        let bpp = CVPixelBufferGetBytesPerRow(pb)

        var minX = w, minY = h, maxX = 0, maxY = 0
        var found = false
        for y in 0..<h {
            let row = base.advanced(by: y * bpp).assumingMemoryBound(to: UInt8.self)
            for x in 0..<w {
                let v = row[x] // for single-channel; for BGRA use row[x*4]
                let alpha: UInt8 = (CVPixelBufferGetPixelFormatType(pb) == kCVPixelFormatType_OneComponent8) ? v : row[x * 4]
                if alpha > 20 {
                    found = true
                    minX = min(minX, x); maxX = max(maxX, x)
                    minY = min(minY, y); maxY = max(maxY, y)
                }
            }
        }
        guard found else { throw PipelineError.subjectNotFound }

        let sx = mask.extent.width / CGFloat(w)
        let sy = mask.extent.height / CGFloat(h)
        return CGRect(
            x: mask.extent.origin.x + CGFloat(minX) * sx,
            y: mask.extent.origin.y + CGFloat(minY) * sy,
            width: CGFloat(maxX - minX + 1) * sx,
            height: CGFloat(maxY - minY + 1) * sy
        )
    }

    /// Center subject to fill ~88% of a square canvas (TripoSR-iOS heuristic).
    private static func smartFrame(
        subject: CIImage,
        mask: CIImage,
        bounds: CGRect,
        canvas _: CGSize
    ) -> (color: CIImage, mask: CIImage) {
        let pad = max(bounds.width, bounds.height) * 0.06
        let padded = bounds.insetBy(dx: -pad, dy: -pad)
        let side = max(padded.width, padded.height)
        let square = CGRect(
            x: padded.midX - side / 2,
            y: padded.midY - side / 2,
            width: side,
            height: side
        )

        let target: CGFloat = 512
        let scale = target / side
        let translate = CGAffineTransform(translationX: -square.origin.x, y: -square.origin.y)
            .scaledBy(x: scale, y: scale)

        let color = subject.transformed(by: translate).cropped(to: CGRect(x: 0, y: 0, width: target, height: target))
        let outMask = mask.transformed(by: translate).cropped(to: CGRect(x: 0, y: 0, width: target, height: target))
        return (color, outMask)
    }
}
