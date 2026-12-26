import Foundation
import AVFoundation
import CoreMedia

/// Audio-level analysis produces suggested ranges, never changes source files.
final class AudioScanJob {
    private let condition = NSCondition()
    private var stopped = false
    private var paused = false
    var isStopped: Bool {condition.lock(); defer{condition.unlock()}; return stopped}
    func pause(){condition.lock();paused = true;condition.unlock()}
    func resume(){condition.lock();paused = false;condition.broadcast();condition.unlock()}
    func stop(){condition.lock();stopped = true;paused = false;condition.broadcast();condition.unlock()}
    private func checkpoint() throws {
        condition.lock();defer{condition.unlock()}
        while paused && !stopped {condition.wait()}
        if stopped {throw HIJLANError("Analysis stopped. Existing draft preserved.")}
    }
    func run(files:[[String:Any]],threshold:Double,gap:Double,progress:(Double,String)->Void) throws -> [[String:Int]] {
        var output = [[String:Int]]()
        for (index,f) in files.enumerated() {
            try checkpoint()
            guard let raw = f["url"] as? String,let url = URL(string:raw),url.isFileURL,
                  let n = f["n"] as? Int,let d = f["d"] as? Int,let frames = f["frames"] as? Int,
                  n>0,d>0,frames>0 else {throw HIJLANError("Invalid media metadata.")}
            let fps = Double(n)/Double(d)
            let asset = AVURLAsset(url:url)
            // No-audio sources are retained; absence of audio is not silence.
            guard let track = asset.tracks(withMediaType:.audio).first else {
                output.append(["i":index,"start":0,"end":frames])
                progress(Double(index+1)/Double(files.count),"No audio: retained "+url.lastPathComponent);continue
            }
            let reader = try AVAssetReader(asset:asset)
            let settings:[String:Any] = [AVFormatIDKey:kAudioFormatLinearPCM,AVLinearPCMBitDepthKey:16,AVLinearPCMIsFloatKey:false,AVLinearPCMIsBigEndianKey:false,AVLinearPCMIsNonInterleaved:false]
            let trackOutput = AVAssetReaderTrackOutput(track:track,outputSettings:settings)
            trackOutput.alwaysCopiesSampleData = false
            guard reader.canAdd(trackOutput) else {throw HIJLANError("Cannot decode audio: "+url.lastPathComponent)}
            reader.add(trackOutput)
            guard reader.startReading() else {throw reader.error ?? HIJLANError("Audio reader failed.")}
            defer {if reader.status == .reading {reader.cancelReading()}}
            var regions = [(Double,Double)]()
            var first:Double?;var last:Double = 0;var lastProgress = -1.0
            let limit = Double(frames)/fps
            while let sample = trackOutput.copyNextSampleBuffer() {
                try checkpoint()
                let start = CMSampleBufferGetPresentationTimeStamp(sample).seconds
                let dt = CMSampleBufferGetDuration(sample).seconds
                let end = start + (dt.isFinite && dt > 0 ? dt : 0.02)
                guard start.isFinite,end.isFinite,start>=0,end>=start else{continue}
                if let block = CMSampleBufferGetDataBuffer(sample) {
                    let bytes = CMBlockBufferGetDataLength(block)
                    if bytes >= 2 {
                        var pcm = [Int16](repeating:0,count:bytes/2)
                        let result = pcm.withUnsafeMutableBytes { buffer in
                            CMBlockBufferCopyDataBytes(block,atOffset:0,dataLength:buffer.count,destination:buffer.baseAddress!)
                        }
                        if result == kCMBlockBufferNoErr {
                            let power = pcm.reduce(0.0){sum,value in let v = Double(value)/32768;return sum+v*v}/Double(pcm.count)
                            let db = 10*log10(max(power,1e-12))
                            if db >= threshold {
                                if let prior = first, start-last >= gap { regions.append((prior,last));first = start }
                                if first == nil {first = start}
                                last = end
                            }
                        }
                    }
                }
                let fraction = min(1,max(0,end/max(limit,0.001)))
                if fraction-lastProgress>=0.02 {lastProgress=fraction;progress((Double(index)+fraction)/Double(files.count),"Scanning "+url.lastPathComponent)}
            }
            try checkpoint()
            if reader.status == .failed {throw reader.error ?? HIJLANError("Audio decode failed.")}
            if let start = first {regions.append((start,last))}
            // 80ms padding is conservative; merge adjacent regions after rounding.
            var merged = [(Int,Int)]()
            for (a,b) in regions {
                let lo = max(0,Int(floor((a-0.08)*fps))),hi = min(frames,Int(ceil((b+0.08)*fps)))
                if hi<=lo {continue}
                if let old = merged.last,lo<=old.1 {merged[merged.count-1] = (old.0,max(old.1,hi))}
                else {merged.append((lo,hi))}
            }
            output += merged.map{["i":index,"start":$0.0,"end":$0.1]}
            progress(Double(index+1)/Double(files.count),"Analyzed "+url.lastPathComponent)
        }
        return output
    }
}
