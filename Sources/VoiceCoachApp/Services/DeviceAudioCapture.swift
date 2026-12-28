#if os(iOS)
  import AVFoundation

  /// Recording other apps' sound needs iOS 27 on a real iPhone. The simulator and older
  /// SDKs have no ScreenCaptureKit.
  enum DeviceAudio {
    @MainActor
    static var isAvailable: Bool {
      #if DEBUG && targetEnvironment(simulator)
        // The simulator rig plays the part of another app.
        if ProcessInfo.processInfo.environment["ICHIDO_RIG_APP_AUDIO"] != nil { return true }
      #endif
      #if canImport(ScreenCaptureKit)
        if #available(iOS 27, *) { return SCContentSharingPicker.shared.isAvailable }
      #endif
      return false
    }

    static func makeCapture() -> any SystemAudioCapturing {
      #if canImport(ScreenCaptureKit)
        if #available(iOS 27, *) { return DeviceAudioCapture() }
      #endif
      return NoSystemAudioCapture()
    }
  }

  #if canImport(ScreenCaptureKit)
    import ScreenCaptureKit

    /// Records what other apps play. Apple's picker shares the whole screen, but only the sound
    /// is requested here: no screen or microphone output is attached to the stream.
    @available(iOS 27, *)
    final class DeviceAudioCapture: NSObject, SystemAudioCapturing, @unchecked Sendable {
      typealias Completion = @MainActor @Sendable (Result<Void, Error>) -> Void

      var onCaptureInterrupted: (() -> Void)?
      @MainActor var onCaptureProgress: (@MainActor () -> Void)?

      private let audioQueue = DispatchQueue(label: "ichido.device-audio", qos: .userInitiated)
      /// Written on the main actor. The audio queue reads it only while a stream is running.
      private var writer: SoundOnlyWriter?
      @MainActor private var stream: SCStream?
      @MainActor private var pendingStart: Completion?

      var heardAudio: Bool { writer?.heardAudio ?? false }
      var capturedDuration: TimeInterval? { writer?.duration ?? 0 }
      func peakLevel() -> Float { writer?.level ?? -80 }

      @MainActor
      func requestStart(url: URL, completion: @escaping Completion) {
        finishStart(.failure(SystemAudioCaptureError.cancelled))
        stop()
        writer = SoundOnlyWriter(url: url) { [weak self] in
          Task { @MainActor in
            guard let self, self.writer?.url == url else { return }
            self.onCaptureProgress?()
          }
        }
        pendingStart = completion
        let picker = SCContentSharingPicker.shared
        picker.defaultConfiguration = SCContentSharingPickerConfiguration()
        picker.add(self)
        picker.isActive = true
        picker.present()
      }

      func stop() {
        writer?.close()
        MainActor.assumeIsolated {
          SCContentSharingPicker.shared.isActive = false
          guard let stream else { return }
          self.stream = nil
          Task { try? await stream.stopCapture() }
        }
      }

      @MainActor
      private func start(_ filter: SCContentFilter) async {
        guard pendingStart != nil, stream == nil else { return }
        let configuration = SCStreamConfiguration()
        configuration.capturesAudio = true
        configuration.excludesCurrentProcessAudio = true
        configuration.sampleRate = 48_000
        configuration.channelCount = 1
        let stream = SCStream(filter: filter, configuration: configuration, delegate: self)
        self.stream = stream
        do {
          try stream.addStreamOutput(self, type: .audio, sampleHandlerQueue: audioQueue)
          try await stream.startCapture()
          finishStart(.success(()))
        } catch {
          stop()
          finishStart(.failure(SystemAudioCaptureError.setupFailed))
        }
      }

      @MainActor
      private func finishStart(_ result: Result<Void, Error>) {
        guard let completion = pendingStart else { return }
        pendingStart = nil
        SCContentSharingPicker.shared.remove(self)
        completion(result)
      }
    }

    @available(iOS 27, *)
    extension DeviceAudioCapture: SCContentSharingPickerObserver {
      func contentSharingPicker(
        _ picker: SCContentSharingPicker, didUpdateWith filter: SCContentFilter,
        for stream: SCStream?
      ) {
        nonisolated(unsafe) let filter = filter
        Task { @MainActor in await self.start(filter) }
      }

      func contentSharingPicker(_ picker: SCContentSharingPicker, didCancelFor stream: SCStream?) {
        Task { @MainActor in self.finishStart(.failure(SystemAudioCaptureError.cancelled)) }
      }

      func contentSharingPickerStartDidFailWithError(_ error: any Error) {
        Task { @MainActor in self.finishStart(.failure(SystemAudioCaptureError.setupFailed)) }
      }
    }

    @available(iOS 27, *)
    extension DeviceAudioCapture: SCStreamOutput, SCStreamDelegate {
      func stream(
        _ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer,
        of type: SCStreamOutputType
      ) {
        guard type == .audio, let writer, let description = sampleBuffer.formatDescription else {
          return
        }
        let format = AVAudioFormat(cmAudioFormatDescription: description)
        do {
          try sampleBuffer.withAudioBufferList { list, _ in
            guard
              let buffer = AVAudioPCMBuffer(
                pcmFormat: format, bufferListNoCopy: list.unsafePointer)
            else { return }
            try writer.append(buffer)
          }
        } catch {
          interrupted(stream)
        }
      }

      /// Also called when the person stops sharing from the status bar or Control Center.
      func stream(_ stream: SCStream, didStopWithError error: any Error) {
        interrupted(stream) { self.stream = nil }
      }

      /// A late report from an earlier stream must not end the one that runs now.
      private func interrupted(
        _ stream: SCStream, then: @escaping @MainActor @Sendable () -> Void = {}
      ) {
        let id = ObjectIdentifier(stream)
        Task { @MainActor in
          guard let current = self.stream, ObjectIdentifier(current) == id else { return }
          then()
          self.onCaptureInterrupted?()
        }
      }
    }
  #endif
#endif
