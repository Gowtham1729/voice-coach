/// What to call the device in text people read.
public enum HostDevice {
  #if os(iOS)
    public static let name = "iPhone"
  #else
    public static let name = "Mac"
  #endif
}
