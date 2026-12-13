import Foundation
import SpriteKit
import Darwin

/// Только QA. Измеряем интервалы между вызовами update, не длительность работы GPU.
@MainActor
final class FrameProbe {
    private var start: Double?
    private var last: Double?
    private var samples = [Double]()
    private var name = ""
    private var peak = 0
    private var nodePeak = 0
    private var measurements = [String]()

    private func memoryMB() -> Int {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Int(info.resident_size / 1_048_576) : -1
    }

    private func countNodes(_ node: SKNode) -> Int {
        node.children.reduce(1) { $0 + countNodes($1) }
    }

    func frame(in scene: SKScene) {
        let now = ProcessInfo.processInfo.systemUptime
        if start == nil {
            let time = (now - AppDelegate.launchTime) * 1000
            measurements.append("readyMs=\(Int(time)) rssMB=\(memoryMB())")
            start = now
        }
        guard !name.isEmpty else { return }
        if let last { samples.append((now-last)*1000) }
        last = now
        if samples.count.isMultiple(of: 30) {
            peak = max(peak, memoryMB())
            nodePeak = max(nodePeak, countNodes(scene))
        }
    }

    func phase(_ next: String, created: Int) {
        if !samples.isEmpty {
            let sorted = samples.sorted()
            func p(_ q: Double) -> String {
                String(format: "%.2f", sorted[min(sorted.count-1,Int(Double(sorted.count)*q))])
            }
            measurements.append("\(name) frames=\(sorted.count) p50=\(p(0.5)) p95=\(p(0.95)) p99=\(p(0.99)) peakRSS=\(peak) rssMB=\(memoryMB()) peakNodes=\(nodePeak) newEffects=\(created - previousCreated)")
        }
        name = next
        previousCreated = created
        peak = 0
        nodePeak = 0
        samples = []
        last = nil
    }
    private var previousCreated = 0
    var report: String { measurements.map { "PERF " + $0 }.joined(separator: "\n") }
}
