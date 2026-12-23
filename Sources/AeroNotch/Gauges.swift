import AppKit
import IOKit.ps
import NotchCore

/// Les batteries et la mémoire. Rien n'est mesuré tant que personne ne regarde.
@MainActor
final class Gauges: ObservableObject {
    @Published var cells: [Cell] = []
    @Published var memory: Memory?
    @Published var heavy: [Load] = []
    /// Pour les essais : des appareils inventés.
    var fake: [Cell]?

    /// Le strict nécessaire pour le menu : immédiat.
    func glance() { cells = fake ?? Cell.merge(Self.powered(), cells.filter { $0.symbol != "laptopcomputer" }); memory = Self.memory() }
    func readCells() async {
        let found = await Task.detached(priority: .userInitiated) { Cell.merge(Self.powered(), Cell.read(bluetooth: Self.bluetooth())) }.value
        if !Task.isCancelled { cells = fake ?? found }
    }
    func readMemory() async {
        memory = Self.memory()
        let top = await Task.detached(priority: .userInitiated) { Array(Vitals.loads(during: 0).sorted { $0.memory > $1.memory }.prefix(3)) }.value
        if !Task.isCancelled { heavy = top }
    }

    /// Le Mac et ses accessoires, AirPods compris : la fonction (privée) d'où viennent les chiffres du centre de contrôle.
    nonisolated static func powered() -> [Cell] {
        typealias Copy = @convention(c) (Int32) -> Unmanaged<CFTypeRef>?
        guard let library = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY), let found = dlsym(library, "IOPSCopyPowerSourcesByType"),
              let blob = unsafeBitCast(found, to: Copy.self)(0)?.takeRetainedValue(), let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else { return [] }
        return Cell.read(list.compactMap { IOPSGetPowerSourceDescription(blob, $0)?.takeUnretainedValue() as? [String: Any] })
    }
    nonisolated private static func bluetooth() -> Data {
        let process = Process(), pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
        process.arguments = ["-json", "SPBluetoothDataType"]
        process.standardOutput = pipe; process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return Data() }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return data
    }
    nonisolated static func memory() -> Memory? {
        var s = vm_statistics64(), count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        let result = withUnsafeMutablePointer(to: &s) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics64(host, HOST_VM_INFO64, $0, &count) } }
        guard result == KERN_SUCCESS else { return nil }
        let apps = UInt64(s.internal_page_count) - min(UInt64(s.internal_page_count), UInt64(s.purgeable_count))
        var level: Int32 = 1, size = MemoryLayout<Int32>.size
        sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0)
        return Memory(used: (apps + UInt64(s.wire_count) + UInt64(s.compressor_page_count)) * UInt64(sysconf(_SC_PAGESIZE)), total: ProcessInfo.processInfo.physicalMemory, pressure: Int(level))
    }
}
