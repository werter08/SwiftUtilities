import Foundation
import Network

/// Utility for pinging servers to measure latency
@MainActor
class PingUtility: ObservableObject {
    
    static let shared = PingUtility()
    
    private var pingTasks: [String: Task<PingUtility.PingResult, Never>] = [:]
    @Published var pingResults: [String: PingResult] = [:]
    
    struct PingResult {
        let latency: TimeInterval? // milliseconds
        let isSuccess: Bool
        let timestamp: Date
    }
    
    private init() {}
    
    /// Ping a server and return latency in milliseconds
    func ping(host: String, port: Int, configId: String? = nil, timeout: TimeInterval = 3.0) async -> PingResult {
        let key = configId ?? "\(host):\(port)"
        
        // Cancel any existing ping for this host
        pingTasks[key]?.cancel()
        
        let task = Task {
            let result = await performPing(host: host, port: port, timeout: timeout)
            await MainActor.run {
                pingResults[key] = result
            }
            pingTasks.removeValue(forKey: key)
            return result
        }
        
        pingTasks[key] = task
        return await task.value
    }
    
    /// Get cached ping result if available
    func getCachedResult(host: String, port: Int) -> PingResult? {
        let key = "\(host):\(port)"
        return pingResults[key]
    }
    
    /// Get cached ping result by configuration ID
    func getCachedResult(configId: String) -> PingResult? {
        return pingResults[configId]
    }
    
    /// Set ping result (for sharing between views)
    func setResult(configId: String, result: PingResult) {
        pingResults[configId] = result
    }
    
    /// Cancel all ongoing pings
    func cancelAll() {
        for task in pingTasks.values {
            task.cancel()
        }
        pingTasks.removeAll()
    }
    
    private func performPing(host: String, port: Int, timeout: TimeInterval) async -> PingResult {
        let startTime = Date()
        
        // Use NWConnection for TCP connection test (simpler than ICMP ping)
        let connection = NWConnection(
            host: NWEndpoint.Host(host),
            port: NWEndpoint.Port(integerLiteral: UInt16(port)),
            using: .tcp
        )
        
        return await withCheckedContinuation { continuation in
            var hasCompleted = false
            
            connection.stateUpdateHandler = { state in
                guard !hasCompleted else { return }
                
                switch state {
                case .ready:
                    let latency = Date().timeIntervalSince(startTime) * 1000
                    hasCompleted = true
                    connection.cancel()
                    continuation.resume(returning: PingResult(
                        latency: latency,
                        isSuccess: true,
                        timestamp: Date()
                    ))
                    
                case .failed(let error):
                    hasCompleted = true
                    connection.cancel()
                    continuation.resume(returning: PingResult(
                        latency: nil,
                        isSuccess: false,
                        timestamp: Date()
                    ))
                    
                case .cancelled:
                    if !hasCompleted {
                        hasCompleted = true
                        continuation.resume(returning: PingResult(
                            latency: nil,
                            isSuccess: false,
                            timestamp: Date()
                        ))
                    }
                    
                default:
                    break
                }
            }
            
            connection.start(queue: DispatchQueue.global())
            
            // Timeout handler
            Task {
                try? await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                if !hasCompleted {
                    hasCompleted = true
                    connection.cancel()
                    continuation.resume(returning: PingResult(
                        latency: nil,
                        isSuccess: false,
                        timestamp: Date()
                    ))
                }
            }
        }
    }
    
    /// Convert latency to signal strength (1-4 bars)
    static func latencyToSignalStrength(_ latency: TimeInterval?) -> Int {
        guard let latency = latency else { return 0 }
        
        // Lower latency = better signal
        if latency < 150 {
            return 4 // Excellent
        } else if latency < 250 {
            return 3 // Good
        } else if latency < 400{
            return 2 // Fair
        } else if latency < 600 {
            return 1 // Poor
        } else {
            return 0 // Very poor / timeout
        }
    }
}


/*
 Usage:
 for entry in entries {
     let result = await pingUtility.ping(host: entry.pingHost, port: entry.effectivePort, timeout: 2.5)
     ...
 }
 */
