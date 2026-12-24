// Joins numbered pictures and a sound track into a film the stores accept:
// H.264 High, 30 frames a second, stereo AAC.
//   swift tools/film.swift <folder of f########.png and f.wav> <first> <last> <out.mp4>
import AVFoundation
import ImageIO

let a = CommandLine.arguments
let folder = URL(fileURLWithPath: a[1]), first = Int(a[2])!, last = Int(a[3])!, out = URL(fileURLWithPath: a[4])
let rate: Int32 = 30
func picture(_ n: Int) -> CGImage {
    let url = folder.appendingPathComponent(String(format: "f%08d.png", n))
    return CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(url as CFURL, nil)!, 0, nil)!
}
let size = (picture(first).width, picture(first).height)
try? FileManager.default.removeItem(at: out)
let writer = try! AVAssetWriter(outputURL: out, fileType: .mp4)
writer.shouldOptimizeForNetworkUse = true
let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: size.0, AVVideoHeightKey: size.1,
    AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2, AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2, AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2],
    AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 10_000_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264High40, AVVideoExpectedSourceFrameRateKey: rate, AVVideoMaxKeyFrameIntervalKey: 30]])
let frames = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: size.0, kCVPixelBufferHeightKey as String: size.1])
let audio = AVAssetWriterInput(mediaType: .audio, outputSettings: [
    AVFormatIDKey: kAudioFormatMPEG4AAC, AVNumberOfChannelsKey: 2, AVSampleRateKey: 48000, AVEncoderBitRateKey: 256_000])
writer.add(video); writer.add(audio)

let sound = AVURLAsset(url: folder.appendingPathComponent("f.wav"))
let reader = try! AVAssetReader(asset: sound)
reader.timeRange = CMTimeRange(start: CMTime(value: CMTimeValue(first), timescale: rate), duration: CMTime(value: CMTimeValue(last - first), timescale: rate))
let semaphore = DispatchSemaphore(value: 0)
var track: AVAssetTrack!
Task { track = try! await sound.loadTracks(withMediaType: .audio).first!; semaphore.signal() }
semaphore.wait()
let samples = AVAssetReaderTrackOutput(track: track, outputSettings: [
    AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 48000, AVNumberOfChannelsKey: 2, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsNonInterleaved: false, AVLinearPCMIsBigEndianKey: false])
reader.add(samples); reader.startReading()

writer.startWriting()
writer.startSession(atSourceTime: .zero)
let done = DispatchGroup()
done.enter()
var n = first
video.requestMediaDataWhenReady(on: DispatchQueue(label: "video")) {
    while video.isReadyForMoreMediaData {
        if n >= last { video.markAsFinished(); done.leave(); return }
        autoreleasepool {
            var buffer: CVPixelBuffer!
            CVPixelBufferPoolCreatePixelBuffer(nil, frames.pixelBufferPool!, &buffer)
            CVPixelBufferLockBaseAddress(buffer, [])
            let draw = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: size.0, height: size.1, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
            draw.draw(picture(n), in: CGRect(x: 0, y: 0, width: size.0, height: size.1))
            CVPixelBufferUnlockBaseAddress(buffer, [])
            frames.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(n - first), timescale: rate))
        }
        n += 1
    }
}
done.enter()
audio.requestMediaDataWhenReady(on: DispatchQueue(label: "audio")) {
    while audio.isReadyForMoreMediaData {
        guard let next = samples.copyNextSampleBuffer() else { audio.markAsFinished(); done.leave(); return }
        // The reader keeps the times of the original. The film starts at zero.
        var timing = CMSampleTimingInfo()
        CMSampleBufferGetSampleTimingInfo(next, at: 0, timingInfoOut: &timing)
        timing.presentationTimeStamp = timing.presentationTimeStamp - reader.timeRange.start
        var moved: CMSampleBuffer!
        CMSampleBufferCreateCopyWithNewTiming(allocator: nil, sampleBuffer: next, sampleTimingEntryCount: 1, sampleTimingArray: &timing, sampleBufferOut: &moved)
        audio.append(moved)
    }
}
done.notify(queue: .main) {
    writer.finishWriting {
        guard writer.status == .completed else { print("failed: \(writer.error!)"); exit(1) }
        print(String(format: "%@: %dx%d, %.1f s", out.lastPathComponent, size.0, size.1, Double(last - first) / Double(rate)))
        exit(0)
    }
}
dispatchMain()
