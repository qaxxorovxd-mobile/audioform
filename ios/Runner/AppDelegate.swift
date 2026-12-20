import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AudioformDecoder") {
      AudioformDecoder.register(messenger: registrar.messenger())
    }
  }
}

/// Decodes any audio / video file to raw 16 kHz mono Float32 little-endian PCM.
final class AudioformDecoder {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "audioform/decoder", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "decode",
            let args = call.arguments as? [String: Any],
            let input = args["input"] as? String,
            let output = args["output"] as? String
      else {
        result(FlutterMethodNotImplemented)
        return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        do {
          let n = try decode(input: input, output: output)
          DispatchQueue.main.async { result(n) }
        } catch {
          DispatchQueue.main.async {
            result(FlutterError(code: "decode", message: error.localizedDescription, details: nil))
          }
        }
      }
    }
  }

  enum DecodeError: Error { case noAudio, readerFailed }

  static func decode(input: String, output: String) throws -> Int {
    let asset = AVURLAsset(url: URL(fileURLWithPath: input))
    let tracks = asset.tracks(withMediaType: .audio)
    guard !tracks.isEmpty else { throw DecodeError.noAudio }
    let reader = try AVAssetReader(asset: asset)
    let settings: [String: Any] = [
      AVFormatIDKey: kAudioFormatLinearPCM,
      AVSampleRateKey: 16000,
      AVNumberOfChannelsKey: 1,
      AVLinearPCMBitDepthKey: 32,
      AVLinearPCMIsFloatKey: true,
      AVLinearPCMIsBigEndianKey: false,
      AVLinearPCMIsNonInterleaved: false,
    ]
    let out = AVAssetReaderAudioMixOutput(audioTracks: tracks, audioSettings: settings)
    out.alwaysCopiesSampleData = false
    guard reader.canAdd(out) else { throw DecodeError.readerFailed }
    reader.add(out)
    guard reader.startReading() else { throw reader.error ?? DecodeError.readerFailed }

    FileManager.default.createFile(atPath: output, contents: nil)
    guard let handle = FileHandle(forWritingAtPath: output) else { throw DecodeError.readerFailed }
    defer { try? handle.close() }

    var samples = 0
    while let buffer = out.copyNextSampleBuffer() {
      if let block = CMSampleBufferGetDataBuffer(buffer) {
        let length = CMBlockBufferGetDataLength(block)
        var data = Data(count: length)
        data.withUnsafeMutableBytes { ptr in
          _ = CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: length, destination: ptr.baseAddress!)
        }
        handle.write(data)
        samples += length / 4
      }
      CMSampleBufferInvalidate(buffer)
    }
    if reader.status == .failed { throw reader.error ?? DecodeError.readerFailed }
    return samples
  }
}
