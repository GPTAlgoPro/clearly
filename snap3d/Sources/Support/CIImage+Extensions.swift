import CoreImage
import UIKit
import ImageIO

extension CIImage {
    func resized(to size: CGSize) -> CIImage {
        let sx = size.width / extent.width
        let sy = size.height / extent.height
        var output = transformed(by: CGAffineTransform(scaleX: sx, y: sy))
        output = output.transformed(
            by: CGAffineTransform(translationX: -output.extent.origin.x, y: -output.extent.origin.y)
        )
        return output
    }

    func applyingUIImageOrientation(_ orientation: UIImage.Orientation) -> CIImage {
        let cgOrientation: CGImagePropertyOrientation
        switch orientation {
        case .up: cgOrientation = .up
        case .down: cgOrientation = .down
        case .left: cgOrientation = .left
        case .right: cgOrientation = .right
        case .upMirrored: cgOrientation = .upMirrored
        case .downMirrored: cgOrientation = .downMirrored
        case .leftMirrored: cgOrientation = .leftMirrored
        case .rightMirrored: cgOrientation = .rightMirrored
        @unknown default: cgOrientation = .up
        }
        return oriented(for: cgOrientation)
    }
}

extension CIContext {
    func makePixelBuffer(_ image: CIImage, pixelFormat: OSType = kCVPixelFormatType_32BGRA) -> CVPixelBuffer? {
        var buffer: CVPixelBuffer?
        let width = max(Int(image.extent.width.rounded()), 1)
        let height = max(Int(image.extent.height.rounded()), 1)
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            pixelFormat,
            [
                kCVPixelBufferCGImageCompatibilityKey: kCFBooleanTrue!,
                kCVPixelBufferCGBitmapContextCompatibilityKey: kCFBooleanTrue!
            ] as CFDictionary,
            &buffer
        )
        guard status == kCVReturnSuccess, let buffer else { return nil }
        render(image, to: buffer)
        return buffer
    }

    func makeCGImage(_ image: CIImage) -> CGImage? {
        createCGImage(image, from: image.extent)
    }
}

enum PixelBufferReader {
    static func floatDepthMap(from pixelBuffer: CVPixelBuffer) -> (width: Int, height: Int, values: [Float]) {
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let format = CVPixelBufferGetPixelFormatType(pixelBuffer)
        var values = [Float](repeating: 0, count: width * height)

        if format == kCVPixelFormatType_OneComponent32Float || format == kCVPixelFormatType_DepthFloat32 {
            let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
            guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else { return (width, height, values) }
            for y in 0..<height {
                let row = base.advanced(by: y * bytesPerRow).assumingMemoryBound(to: Float.self)
                for x in 0..<width {
                    values[y * width + x] = row[x]
                }
            }
        } else if format == kCVPixelFormatType_OneComponent16Half {
            let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
            guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else { return (width, height, values) }
            for y in 0..<height {
                let row = base.advanced(by: y * bytesPerRow).assumingMemoryBound(to: UInt16.self)
                for x in 0..<width {
                    values[y * width + x] = Float(Float16(bitPattern: row[x]))
                }
            }
        } else {
            let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
            guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else { return (width, height, values) }
            for y in 0..<height {
                let row = base.advanced(by: y * bytesPerRow).assumingMemoryBound(to: UInt8.self)
                for x in 0..<width {
                    values[y * width + x] = Float(row[x * 4]) / 255.0
                }
            }
        }
        return (width, height, values)
    }
}
