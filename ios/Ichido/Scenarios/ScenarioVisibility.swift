#if ICHIDO_SCENARIOS
  import Foundation
  import StoreKit

  enum AppDistributionEnvironment: Equatable, Sendable {
    case simulator
    case xcode
    case sandbox
    case production
    case unknown
  }

  /// Runtime gate that keeps test scenarios out of App Store builds even if `ICHIDO_SCENARIOS` is
  /// left enabled. Fails closed whenever the distribution environment is production or unknown.
  enum ScenarioVisibility {
    static var isSimulator: Bool {
      #if targetEnvironment(simulator)
        true
      #else
        false
      #endif
    }

    static func isAllowed(_ environment: AppDistributionEnvironment) -> Bool {
      switch environment {
      case .simulator, .xcode, .sandbox:
        true
      case .production, .unknown:
        false
      }
    }

    static func detectLiveEnvironment() async -> AppDistributionEnvironment {
      if isSimulator { return .simulator }
      do {
        let verification = try await AppTransaction.shared
        guard case .verified(let transaction) = verification else {
          return .unknown
        }
        switch transaction.environment {
        case .sandbox: return .sandbox
        case .xcode: return .xcode
        case .production: return .production
        default: return .unknown
        }
      } catch {
        return .unknown
      }
    }
  }
#endif
