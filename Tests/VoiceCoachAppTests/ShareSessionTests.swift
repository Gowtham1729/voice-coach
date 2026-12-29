// Needs only `ios/SharedClips`, so it can also run on a Mac without a simulator.
#if canImport(Ichido)
  import AVFoundation
  import Foundation
  import Testing
  import UniformTypeIdentifiers

  @testable import Ichido

  /// From the share sheet to the inbox, with real files.
  @Suite("Sharing to Ichido", .serialized)
  @MainActor
  struct ShareSessionTests {
    private func withInbox(_ action: (SharedInbox, URL) async throws -> Void) async throws {
      let folder = FileManager.default.temporaryDirectory.appendingPathComponent("share-\(UUID())")
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      defer { try? FileManager.default.removeItem(at: folder) }
      var inbox = SharedInbox(root: folder.appendingPathComponent("group/SharedClips"))
      inbox.freeSpace = { _ in .max / 2 }
      try await action(inbox, folder)
    }

    private func share(_ items: [NSExtensionItem], to inbox: SharedInbox?) async -> ShareSession {
      let session = ShareSession(items: items, inbox: inbox)
      await session.start()?.value
      return session
    }

    @Test("A sound or video file arrives whole, with its name, and the original stays")
    func files() async throws {
      try await withInbox { inbox, folder in
        for file in [
          try SharedMedia.sound(in: folder, name: "Train.m4a"),
          try SharedMedia.sound(in: folder, name: "Bus.wav"),
          try await SharedMedia.video(in: folder, name: "Station.mov", hasSound: true),
        ] {
          let original = try Data(contentsOf: file)
          let session = await share([.of(file)], to: inbox)
          #expect(session.phase == .saved)
          let shared = try #require(inbox.files().last)
          #expect(shared.url.lastPathComponent == file.lastPathComponent)
          #expect(try Data(contentsOf: shared.url) == original)
          #expect(try Data(contentsOf: file) == original)
          inbox.remove(shared.id)
        }
        #expect(inbox.everything.isEmpty)
        let excluded = try inbox.root.resourceValues(forKeys: [.isExcludedFromBackupKey])
        #expect(excluded.isExcludedFromBackup == true)
      }
    }

    @Test("A file without any other name keeps the one it arrives with")
    func namedByFile() async throws {
      try await withInbox { inbox, folder in
        let file = SlowFile(try SharedMedia.sound(in: folder, name: "IMG_0001.m4a"))
        let session = ShareSession(items: [.of(file.provider)], inbox: inbox)
        let task = session.start()
        try await file.wasAskedFor()
        file.deliver()
        await task?.value
        #expect(inbox.files().map(\.url.lastPathComponent) == ["IMG_0001.m4a"])
      }
    }

    @Test("Links, text, pictures and several files at once are turned down")
    func unsupported() async throws {
      try await withInbox { inbox, folder in
        let sound = try SharedMedia.sound(in: folder, name: "One.m4a")
        let link = NSItemProvider(object: URL(string: "https://example.com/watch.mp4")! as NSURL)
        let both = NSExtensionItem()
        both.attachments = [sound, sound].compactMap { NSItemProvider(contentsOf: $0) }
        for items in [
          [], [.of(link)], [.of(NSItemProvider(object: "one.mp4" as NSString))],
          [.of(NSItemProvider(item: Data([1]) as NSData, typeIdentifier: UTType.png.identifier))],
          [both], [.of(sound), .of(sound)],
        ] {
          #expect(await share(items, to: inbox).phase == .failed(.unsupported))
        }
        #expect(inbox.everything.isEmpty)
      }
    }

    @Test("Damaged files and videos without sound are named as such and leave nothing")
    func unusable() async throws {
      try await withInbox { inbox, folder in
        let damaged = folder.appendingPathComponent("Damaged.mp4")
        try Data(repeating: 7, count: 5000).write(to: damaged)
        let empty = folder.appendingPathComponent("Empty.m4a")
        try Data().write(to: empty)
        let silentFilm = try await SharedMedia.video(in: folder, name: "Film.mov", hasSound: false)
        #expect(await share([.of(damaged)], to: inbox).phase == .failed(.unreadable))
        #expect(await share([.of(empty)], to: inbox).phase == .failed(.unreadable))
        #expect(await share([.of(silentFilm)], to: inbox).phase == .failed(.noAudio))
        #expect(await share([.of(silentFilm)], to: nil).phase == .failed(.unavailable))
        #expect(inbox.everything.isEmpty)
      }
    }

    @Test("A file that arrives after Cancel never reaches the app")
    func cancel() async throws {
      try await withInbox { inbox, folder in
        let slow = SlowFile(try SharedMedia.sound(in: folder, name: "Slow.m4a"))
        let session = ShareSession(items: [.of(slow.provider)], inbox: inbox)
        let task = session.start()
        #expect(session.start() == nil)
        try await slow.wasAskedFor()
        #expect(session.phase == .copying)
        session.cancel()
        slow.deliver()
        await task?.value
        #expect(session.phase == .copying && inbox.everything.isEmpty)
      }
    }

    @Test("Trying again after a failed delivery saves the file once")
    func retry() async throws {
      try await withInbox { inbox, folder in
        let file = SlowFile(try SharedMedia.sound(in: folder, name: "Cloud.m4a"))
        let session = ShareSession(items: [.of(file.provider)], inbox: inbox)
        var task = session.start()
        try await file.wasAskedFor()
        file.fail()
        await task?.value
        #expect(session.phase == .failed(.notDelivered) && inbox.everything.isEmpty)
        task = session.start()
        try await file.wasAskedFor()
        file.deliver()
        await task?.value
        #expect(session.phase == .saved && inbox.files().count == 1)
        #expect(session.start() == nil)
        session.cancel()
        #expect(session.phase == .saved && inbox.files().count == 1)
      }
    }

    @Test("A full iPhone or inbox says so and keeps what is waiting")
    func limits() async throws {
      try await withInbox { inbox, folder in
        let sound = try SharedMedia.sound(in: folder, name: "One.m4a")
        var tight = inbox
        tight.freeSpace = { _ in SharedInbox.reserve }
        #expect(await share([.of(sound)], to: tight).phase == .failed(.noSpace))
        for _ in 0..<SharedInbox.limit {
          #expect(await share([.of(sound)], to: inbox).phase == .saved)
        }
        #expect(await share([.of(sound)], to: inbox).phase == .failed(.inboxFull))
        #expect(inbox.everything.count == SharedInbox.limit)
      }
    }

    @Test("The app sees only finished copies, publishing twice adds one, and old ones go")
    func inbox() async throws {
      try await withInbox { inbox, folder in
        let sound = try SharedMedia.sound(in: folder, name: "One.m4a")
        let id = UUID()
        for _ in 0..<2 {
          _ = try inbox.stage(sound, as: id, name: "One", fileExtension: "m4a")
          #expect(inbox.files().count <= 1)
          try inbox.publish(id)
        }
        #expect(inbox.files().map(\.id) == [id] && inbox.everything.count == 1)
        _ = try inbox.stage(sound, as: UUID(), name: "Cut off", fileExtension: "m4a")
        #expect(inbox.files().count == 1)
        let day: TimeInterval = 24 * 3600
        inbox.removeOld(now: Date() + day / 2)
        #expect(inbox.everything.count == 2)
        inbox.removeOld(now: Date() + 2 * day)
        #expect(inbox.everything.count == 1 && inbox.files().count == 1)
        inbox.removeOld(now: Date() + 8 * day)
        #expect(inbox.everything.isEmpty)

        let link = folder.appendingPathComponent("Link.m4a")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: sound)
        #expect(throws: ShareProblem.unreadable) {
          _ = try inbox.stage(link, as: UUID(), name: "Link", fileExtension: "m4a")
        }
      }
    }

    @Test(
      "A name never leaves the folder",
      arguments: [
        ("../../Library/x", "Library x"), ("..", "Shared clip"), ("", "Shared clip"),
        ("a\nb", "a b"), ("Cours de français", "Cours de français"),
      ])
    func names(name: String, expected: String) {
      let safe = SharedInbox.safeName(name)
      #expect(!safe.contains("/") && safe.split(separator: " ") == expected.split(separator: " "))
      #expect(SharedInbox.safeName(String(repeating: "é", count: 300)).utf8.count < 200)
    }

    @Test("Ichido is offered for one sound or video file and for nothing else")
    func activation() throws {
      let plist = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().appendingPathComponent("../../ios/Share-Info.plist")
      let info = try #require(NSDictionary(contentsOf: plist))
      let rule = try #require(
        info.value(forKeyPath: "NSExtension.NSExtensionAttributes.NSExtensionActivationRule")
          as? String)
      let predicate = NSPredicate(format: rule)
      func isOffered(_ items: [[[String]]]) -> Bool {
        predicate.evaluate(with: [
          "extensionItems": items.map { files in
            ["attachments": files.map { ["registeredTypeIdentifiers": $0] }]
          }
        ])
      }
      #expect(isOffered([[["com.apple.m4a-audio", "public.file-url"]]]))
      #expect(isOffered([[["com.microsoft.waveform-audio"]]]))
      #expect(isOffered([[["public.mpeg-4"]]]))
      #expect(isOffered([[["com.apple.quicktime-movie"]]]))
      #expect(!isOffered([[["public.url"]]]))
      #expect(!isOffered([[["public.plain-text"]]]))
      #expect(!isOffered([[["public.jpeg"]]]))
      #expect(!isOffered([[["public.mpeg-4"], ["public.mpeg-4"]]]))
      #expect(!isOffered([[["public.mpeg-4"]], [["public.mpeg-4"]]]))
      #expect(!isOffered([[["public.mpeg-4"], ["public.jpeg"]]]))
      #expect(!isOffered([]))
    }
  }

  // MARK: - Fixtures

  extension NSExtensionItem {
    static func of(_ provider: NSItemProvider) -> NSExtensionItem {
      let item = NSExtensionItem()
      item.attachments = [provider]
      return item
    }
    static func of(_ file: URL) -> NSExtensionItem { of(NSItemProvider(contentsOf: file)!) }
  }

  extension SharedInbox {
    /// Hidden copies too.
    var everything: [String] {
      (try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? []
    }
  }

  /// A file that arrives when the test says so, like one that iCloud has to download.
  private final class SlowFile: @unchecked Sendable {
    typealias Handler = @Sendable (URL?, Bool, (any Error)?) -> Void
    let provider = NSItemProvider()
    private let file: URL
    private let lock = NSLock()
    private var handler: Handler?

    init(_ file: URL) {
      self.file = file
      provider.registerFileRepresentation(
        forTypeIdentifier: UTType.mpeg4Audio.identifier, visibility: .all
      ) { [weak self] handler in
        self?.lock.withLock { self?.handler = handler }
        return nil
      }
    }

    func wasAskedFor() async throws {
      for _ in 0..<1000 where lock.withLock({ handler == nil }) {
        try await Task.sleep(for: .milliseconds(5))
      }
      try #require(lock.withLock { handler != nil })
    }
    func deliver() { answer(file, nil) }
    func fail() { answer(nil, CocoaError(.fileReadUnknown)) }

    private func answer(_ url: URL?, _ error: (any Error)?) {
      let handler = lock.withLock {
        defer { self.handler = nil }
        return self.handler
      }
      handler?(url, false, error)
    }
  }

  /// Made-up media, encoded for real.
  enum SharedMedia {
    static func sound(
      in folder: URL, name: String, seconds: Double = 2, amplitude: Float = 0.3
    ) throws -> URL {
      let url = folder.appendingPathComponent(name)
      let isCompressed = url.pathExtension == "m4a"
      let file = try AVAudioFile(
        forWriting: url,
        settings: [
          AVFormatIDKey: isCompressed ? kAudioFormatMPEG4AAC : kAudioFormatLinearPCM,
          AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1,
        ])
      try file.write(from: tone(seconds: seconds, amplitude: amplitude, in: file.processingFormat))
      return url
    }

    static func video(in folder: URL, name: String, hasSound: Bool) async throws -> URL {
      let url = folder.appendingPathComponent(name)
      let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
      let picture = AVAssetWriterInput(
        mediaType: .video,
        outputSettings: [
          AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 64, AVVideoHeightKey: 64,
        ])
      let frames = AVAssetWriterInputPixelBufferAdaptor(
        assetWriterInput: picture,
        sourcePixelBufferAttributes: [
          kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
          kCVPixelBufferWidthKey as String: 64, kCVPixelBufferHeightKey as String: 64,
        ])
      writer.add(picture)
      let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
      let sound = AVAssetWriterInput(
        mediaType: .audio,
        outputSettings: [
          AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1,
        ])
      if hasSound { writer.add(sound) }
      try #require(writer.startWriting())
      writer.startSession(atSourceTime: .zero)
      for second in 0..<3 {
        while !picture.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(5)) }
        var buffer: CVPixelBuffer?
        CVPixelBufferCreate(nil, 64, 64, kCVPixelFormatType_32BGRA, nil, &buffer)
        frames.append(
          try #require(buffer), withPresentationTime: CMTime(value: Int64(second), timescale: 1))
      }
      picture.markAsFinished()
      if hasSound {
        while !sound.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(5)) }
        sound.append(try sample(of: tone(seconds: 2, amplitude: 0.3, in: format)))
        sound.markAsFinished()
      }
      await writer.finishWriting()
      try #require(writer.status == .completed)
      return url
    }

    private static func tone(
      seconds: Double, amplitude: Float, in format: AVAudioFormat
    ) throws -> AVAudioPCMBuffer {
      let count = AVAudioFrameCount(seconds * format.sampleRate)
      let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count))
      buffer.frameLength = count
      for index in 0..<Int(count) {
        buffer.floatChannelData![0][index] =
          amplitude * Float(sin(2 * .pi * 180 * Double(index) / format.sampleRate))
      }
      return buffer
    }

    private static func sample(of buffer: AVAudioPCMBuffer) throws -> CMSampleBuffer {
      var sample: CMSampleBuffer?
      var timing = CMSampleTimingInfo(
        duration: CMTime(value: 1, timescale: 44_100), presentationTimeStamp: .zero,
        decodeTimeStamp: .invalid)
      CMSampleBufferCreate(
        allocator: nil, dataBuffer: nil, dataReady: false, makeDataReadyCallback: nil,
        refcon: nil, formatDescription: buffer.format.formatDescription,
        sampleCount: CMItemCount(buffer.frameLength), sampleTimingEntryCount: 1,
        sampleTimingArray: &timing, sampleSizeEntryCount: 0, sampleSizeArray: nil,
        sampleBufferOut: &sample)
      let result = try #require(sample)
      let status = CMSampleBufferSetDataBufferFromAudioBufferList(
        result, blockBufferAllocator: nil, blockBufferMemoryAllocator: nil, flags: 0,
        bufferList: buffer.audioBufferList)
      try #require(status == noErr)
      return result
    }
  }
#endif
