import Foundation
import AVFoundation

struct HIJLANError: LocalizedError {
    let message: String
    var errorDescription: String? {message}
    init(_ message:String) {self.message = message}
}
enum MediaInspector {
    static func read(_ url:URL) throws -> [String:Any] {
        let asset = AVURLAsset(url:url)
        guard asset.isReadable, let video = asset.tracks(withMediaType:.video).first,
              asset.tracks(withMediaType:.video).count == 1,
              asset.tracks(withMediaType:.timecode).isEmpty,
              abs(video.timeRange.start.seconds) < 0.0001, video.preferredTransform.isIdentity else {
            throw HIJLANError("Use single, unrotated video with zero start and no embedded timecode: "+url.lastPathComponent)
        }
        let rates = [(24,1),(25,1),(30,1),(50,1),(60,1),(24000,1001),(30000,1001),(60000,1001)]
        guard let (n,d) = rates.first(where:{abs(Double(video.nominalFrameRate)-Double($0.0)/Double($0.1))<0.005}) else {
            throw HIJLANError("Unsupported nominal frame rate: "+url.lastPathComponent)
        }
        let audio = asset.tracks(withMediaType:.audio)
        var channels = 0
        if let first = audio.first, let descriptor = first.formatDescriptions.first {
            let format = descriptor as! CMAudioFormatDescription
            channels = Int(CMAudioFormatDescriptionGetStreamBasicDescription(format)?.pointee.mChannelsPerFrame ?? 0)
        }
        let frames = video.timeRange.duration.seconds*Double(n)/Double(d)
        guard frames.isFinite, frames>0, frames<1e9, audio.count<=1, channels<=2, (audio.isEmpty || channels>0) else {
            throw HIJLANError("Unsupported duration or multichannel audio: "+url.lastPathComponent)
        }
        return ["url":url.absoluteString,"name":url.lastPathComponent,"n":n,"d":d,"frames":Int(frames.rounded()),"w":Int(video.naturalSize.width),"h":Int(video.naturalSize.height),"audio":channels]
    }
}
